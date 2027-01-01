// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';
import 'xmltv.dart';
import 'xtream.dart';

int _systemClock() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

/// Adresses du guide d'une source.
List<String> guideUrls(Source source, Playlist playlist) {
  if (playlist.epgUrls.isNotEmpty) return playlist.epgUrls.take(10).toList();
  // Une playlist fournie par un serveur Xtream a son guide à côté.
  final uri = Uri.tryParse(source.url.trim());
  if (source.type != SourceType.url ||
      uri == null ||
      !uri.path.endsWith('/get.php')) {
    return const [];
  }
  final query = uri.queryParameters;
  return [
    uri.replace(
      path: uri.path.replaceFirst(RegExp(r'get\.php$'), 'xmltv.php'),
      queryParameters: {
        'username': query['username'] ?? '',
        'password': query['password'] ?? '',
      },
    ).toString(),
  ];
}

/// Guide des programmes de la source IPTV ouverte.
///
/// Il est gardé sur l'appareil et retéléchargé deux fois par jour.
class Guide extends ChangeNotifier {
  Guide(this.directory, this._client, {int Function()? clock})
      : _now = clock ?? _systemClock;

  static const _maxAge = 12 * 3600;

  final Directory directory;
  final http.Client _client;
  final int Function() _now;

  Source? _source;
  Playlist? _playlist;
  GuideData? _data;
  bool loading = false;
  String? error;
  int _request = 0;
  int _lastTry = 0;
  Timer? _timer;

  /// Recherche déjà faite pour chaque chaîne.
  final _found = HashMap<Channel, List<Programme>>.identity();

  /// Chaînes demandées une à une au serveur Xtream.
  final _asked = <String>{};
  final _queue = Queue<Channel>();
  int _running = 0;

  /// En secondes depuis 1970.
  int get now => _now();

  File _cache(String id) => File('${directory.path}/guide_$id.json');

  /// Affiche le guide en réserve, puis le renouvelle s'il est ancien.
  Future<void> open(
    Source source,
    Playlist playlist, {
    bool force = false,
  }) async {
    final request = ++_request;
    if (source.id != _source?.id) _replace(null);
    _source = source;
    _playlist = playlist;
    _found.clear();
    _asked.clear();
    _queue.clear();
    loading = false;
    error = null;
    _timer ??= Timer.periodic(const Duration(minutes: 1), (_) => _tick());
    if (!force) {
      try {
        if (await _cache(source.id).exists()) {
          final data = await compute(readGuide, _cache(source.id).path);
          if (request != _request) return;
          _replace(data);
          if (now - data.loaded < _maxAge) return;
        }
      } catch (_) {
        // Réserve illisible : on la remplace.
      }
      if (request != _request) return;
    }
    await refresh();
  }

  void close() {
    _request++;
    _timer?.cancel();
    _timer = null;
    _source = null;
    _playlist = null;
    loading = false;
    error = null;
    _queue.clear();
    _replace(null);
  }

  Future<void> forget(String id) async {
    if (_source?.id == id) close();
    if (await _cache(id).exists()) await _cache(id).delete();
  }

  void _replace(GuideData? data) {
    _data = data;
    _found.clear();
    notifyListeners();
  }

  /// Fait avancer l'heure à l'écran et renouvelle un guide trop ancien.
  void _tick() {
    final old = now - (_data?.loaded ?? 0) > _maxAge;
    if (old && !loading && now - _lastTry > 3600) unawaited(refresh());
    notifyListeners();
  }

  Future<void> refresh() async {
    final source = _source, playlist = _playlist;
    if (source == null || playlist == null || loading) return;
    final request = _request;
    final urls = guideUrls(source, playlist);
    if (urls.isEmpty) {
      error = 'Cette source n’indique pas de guide des programmes.';
      notifyListeners();
      return;
    }
    _lastTry = now;
    loading = true;
    error = null;
    notifyListeners();
    final files = <File>[];
    GuideData? data;
    try {
      for (final url in urls) {
        final file = File(
            '${directory.path}/guide_${source.id}_$request-${files.length}.tmp');
        files.add(file);
        try {
          await _download(url, file);
        } catch (_) {
          // Un autre guide de la liste peut fonctionner.
          files.removeLast();
          if (await file.exists()) await file.delete();
        }
        if (request != _request) return;
      }
      if (files.isNotEmpty) {
        final ids = <String>{}, names = <String>{};
        for (final c in playlist.channels) {
          if (c.kind != MediaKind.live) continue;
          if (c.tvgId.isNotEmpty) ids.add(guideId(c.tvgId));
          for (final name in [c.tvgName, c.title]) {
            if (name.isNotEmpty) names.add(guideName(name));
          }
        }
        data = await compute(parseGuide, (
          files: [for (final f in files) f.path],
          ids: ids,
          names: names,
          now: now,
          cache: _cache(source.id).path,
        ));
      }
    } catch (_) {
      // Signalé plus bas.
    } finally {
      for (final file in files) {
        try {
          await file.delete();
        } catch (_) {}
      }
    }
    if (request != _request) return;
    loading = false;
    if (data != null && data.programmes.isNotEmpty) {
      _replace(data);
      return;
    }
    // Le serveur Xtream sera interrogé chaîne par chaîne.
    if (source.type != SourceType.xtream) {
      error = files.isEmpty
          ? 'Guide des programmes indisponible pour le moment.'
          : 'Le guide reçu ne concerne aucune de vos chaînes.';
    }
    _asked.clear();
    _found.clear();
    notifyListeners();
  }

  Future<void> _download(String url, File file) async {
    final request = http.Request('GET', Uri.parse(url))
      ..headers['User-Agent'] = defaultUserAgent;
    final response =
        await _client.send(request).timeout(const Duration(seconds: 90));
    if (response.statusCode != 200) {
      throw SourceException('Le serveur a répondu ${response.statusCode}');
    }
    final output = file.openWrite();
    try {
      await output
          .addStream(response.stream.timeout(const Duration(seconds: 60)));
    } finally {
      await output.close();
    }
  }

  /// Programmes connus de [channel], du plus ancien au plus lointain.
  List<Programme> of(Channel channel) {
    if (channel.kind != MediaKind.live) return const [];
    final found = _found[channel];
    if (found != null) return found;
    final data = _data;
    final list = data?.of(channel) ?? const <Programme>[];
    if (data != null) _found[channel] = list;
    if (list.isEmpty && (data == null || data.programmes.isEmpty)) {
      _ask(channel);
    }
    return list;
  }

  /// Programme en cours, s'il est connu.
  Programme? current(Channel channel) {
    final time = now;
    for (final p in of(channel)) {
      if (p.start > time) break;
      if (p.stop > time) return p;
    }
    return null;
  }

  /// Certains serveurs Xtream ne donnent le guide que chaîne par chaîne.
  void _ask(Channel channel) {
    if (_source?.type != SourceType.xtream || loading || _lastTry == 0) return;
    if (!_asked.add(channel.url)) return;
    _queue.add(channel);
    _pump();
  }

  void _pump() {
    while (_running < 2 && _queue.isNotEmpty) {
      // Les dernières demandées sont celles qui sont à l'écran.
      unawaited(_askNow(_queue.removeLast(), _source!, _request));
    }
  }

  Future<void> _askNow(Channel channel, Source source, int request) async {
    _running++;
    try {
      final list = await XtreamClient(source, _client).shortGuide(channel);
      if (request == _request && list.isNotEmpty) {
        _found[channel] = list;
        notifyListeners();
      }
    } catch (_) {
      // La chaîne reste sans programme.
    } finally {
      _running--;
      _pump();
    }
  }

  @override
  void dispose() {
    _request++;
    _queue.clear();
    _timer?.cancel();
    super.dispose();
  }
}
