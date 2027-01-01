// Copyright (c) 2021, 2022 Astroncia; 2023 yuki-chan-nya; 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import 'package:http/http.dart' as http;

import 'gamepad_mapping.dart';
import 'guide.dart';
import 'jellyfin.dart';
import 'l10n.dart';
import 'models.dart';
import 'navidrome.dart';
import 'parsers.dart';
import 'themes.dart';
import 'xtream.dart';

Playlist _parseText(String text) {
  final playlist = parsePlaylist(text);
  return Playlist(groupSeries(playlist.channels), epgUrls: playlist.epgUrls);
}

Playlist _decodeCache(String text) =>
    Playlist.fromJson(jsonDecode(text) as Map<String, dynamic>);

String _encodeCache(Playlist playlist) => jsonEncode(playlist.toJson());

String decodeBytes(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

/// Reprend sur ordinateur les réglages de l'époque « Yuki Player ».
Future<void> importOldSettings(Directory directory) async {
  try {
    if (await File('${directory.path}/settings.json').exists()) return;
    for (final name in const ['yuki_player', 'fr.soafone.yuki_player']) {
      final old = Directory('${directory.parent.path}/$name');
      if (!await File('${old.path}/settings.json').exists()) continue;
      await directory.create(recursive: true);
      await for (final entry in old.list()) {
        if (entry is! File || !entry.path.endsWith('.json')) continue;
        final file = entry.path.split(RegExp(r'[/\\]')).last;
        await entry.copy('${directory.path}/$file');
      }
      return;
    }
  } catch (_) {
    // L'appli démarre alors sans réglages.
  }
}

class AppState extends ChangeNotifier {
  AppState(this.directory, {http.Client? client, int Function()? clock})
      : _client = client ?? http.Client(),
        _clock = clock;

  final Directory directory;
  final http.Client _client;

  /// Remplace l'heure dans les tests.
  final int Function()? _clock;

  List<Source> sources = [];
  Set<String> favorites = {};

  /// Volume retenu sur ordinateur, de 0 à 100.
  double volume = 100;

  final appearance = ValueNotifier<({AppTheme theme, ThemeMode mode})>(
    (theme: AppTheme.ratel, mode: ThemeMode.dark),
  );

  void setAppearance({AppTheme? theme, ThemeMode? mode}) {
    appearance.value = (
      theme: theme ?? appearance.value.theme,
      mode: mode ?? appearance.value.mode,
    );
    _saveSoon();
  }

  /// Code de la langue choisie. Vide : celle de l'appareil.
  final language = ValueNotifier<String>('');

  void setLanguage(String value) {
    language.value = value;
    _saveSoon();
  }

  /// Secondes de direct chargées avant de lancer une chaîne.
  static const liveBuffers = [2, 5, 10, 15];
  final liveBuffer = ValueNotifier<int>(5);

  void setLiveBuffer(int seconds) {
    liveBuffer.value = seconds;
    _saveSoon();
  }

  /// Cherche une nouvelle version au démarrage.
  bool checkUpdates = true;

  void setCheckUpdates(bool value) {
    checkUpdates = value;
    notifyListeners();
    _saveSoon();
  }

  /// Boutons de la manette.
  final gamepad = PadMapping();

  /// Réglages de l'égaliseur.
  Map<String, dynamic>? equalizer;
  Source? active;
  Playlist? playlist;
  late final guide = Guide(directory, _client, clock: _clock);
  bool loading = false;
  String? error;
  JellyfinClient? jellyfin;
  NavidromeClient? navidrome;
  int _request = 0;

  File get _settings => File('${directory.path}/settings.json');
  File get _previous => File('${directory.path}/settings.previous.json');
  File _cache(Source s) => File('${directory.path}/playlist_${s.id}.json');

  Future<void> init() async {
    await directory.create(recursive: true);
    try {
      final data = await _read();
      if (data != null) {
        sources = [
          for (final s in data['sources'] as List)
            Source.fromJson(s as Map<String, dynamic>),
        ];
        favorites = (data['favorites'] as List).cast<String>().toSet();
        volume = (data['volume'] as num? ?? 100).toDouble();
        checkUpdates = data['checkUpdates'] as bool? ?? true;
        language.value = data['language'] as String? ?? '';
        final buffer = data['liveBuffer'];
        if (liveBuffers.contains(buffer)) liveBuffer.value = buffer as int;
        equalizer = data['equalizer'] as Map<String, dynamic>?;
        if (data['gamepad'] case final Map<String, dynamic> buttons) {
          gamepad.restore(buttons);
        }
        appearance.value = (
          theme: AppTheme.values.asNameMap()[data['theme']] ?? AppTheme.ratel,
          mode:
              ThemeMode.values.asNameMap()[data['themeMode']] ?? ThemeMode.dark,
        );
        for (final s in sources) {
          if (s.id == data['active']) active = s;
        }
        for (final s in data['accounts'] as List? ?? const []) {
          _attach(Source.fromJson(s as Map<String, dynamic>));
        }
      }
    } catch (_) {
      error = tr.errorUnreadableSettings;
    }
    gamepad.addListener(_saveSoon);
    notifyListeners();
  }

  /// Réglages enregistrés, ou la copie faite avant la dernière mise à jour
  /// s'ils sont abîmés. null au tout premier démarrage.
  Future<Map<String, dynamic>?> _read() async {
    Object? failure;
    for (final file in [_settings, _previous]) {
      try {
        if (!await file.exists()) continue;
        return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      } catch (e) {
        failure = e;
      }
    }
    if (failure != null) throw failure;
    return null;
  }

  /// Termine les enregistrements en attente et garde une copie des réglages.
  Future<void> prepareUpdate() async {
    _saveTimer?.cancel();
    await _save();
    await _settings.copy(_previous.path);
  }

  /// Charge la dernière source IPTV à la première ouverture de cet onglet.
  Future<void> openIptv() async {
    if (playlist != null || loading) return;
    final source = active ?? (sources.isEmpty ? null : sources.first);
    if (source != null) await select(source);
  }

  void _attach(Source account) {
    if (account.type == SourceType.jellyfin) {
      jellyfin = JellyfinClient(account, _client);
    } else {
      navidrome = NavidromeClient(account, _client);
    }
  }

  /// Connecte Jellyfin ou Navidrome. Seul un jeton est conservé.
  Future<void> login(
    SourceType type,
    String url,
    String username,
    String password,
  ) async {
    _attach(type == SourceType.jellyfin
        ? await JellyfinClient.login(_client, url, username, password)
        : await NavidromeClient.login(_client, url, username, password));
    notifyListeners();
    await _save();
  }

  Future<void> logout(SourceType type) async {
    if (type == SourceType.jellyfin) {
      final client = jellyfin;
      jellyfin = null;
      unawaited(client?.logout());
    } else {
      navidrome = null;
    }
    notifyListeners();
    await _save();
  }

  Future<void> _pending = Future.value();
  Timer? _saveTimer;

  /// Une écriture à la fois : elles partagent le même fichier temporaire.
  Future<void> _save() {
    final next = _pending.then((_) => _write());
    _pending = next.catchError((Object _) {});
    return next;
  }

  /// Enregistre le volume une fois le curseur immobile.
  void saveVolume(double value) {
    if (value == volume) return;
    volume = value;
    _saveSoon();
  }

  void saveEqualizer(Map<String, dynamic> value) {
    equalizer = value;
    _saveSoon();
  }

  void _saveSoon() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), _save);
  }

  Future<void> _write() async {
    final temporary = File('${_settings.path}.tmp');
    await temporary.writeAsString(
      jsonEncode({
        'sources': [for (final s in sources) s.toJson()],
        'favorites': favorites.toList(),
        'volume': volume,
        'checkUpdates': checkUpdates,
        'language': language.value,
        'liveBuffer': liveBuffer.value,
        'equalizer': equalizer,
        'gamepad': gamepad.toJson(),
        'theme': appearance.value.theme.name,
        'themeMode': appearance.value.mode.name,
        'active': active?.id,
        'accounts': [
          if (jellyfin != null) jellyfin!.account.toJson(),
          if (navidrome != null) navidrome!.account.toJson(),
        ],
      }),
      flush: true,
    );
    await temporary.rename(_settings.path);
  }

  /// Ouvre une source depuis le cache, ou la télécharge la première fois.
  Future<void> select(Source source) async {
    final request = ++_request;
    active = source;
    playlist = null;
    error = null;
    loading = true;
    notifyListeners();
    await _save();
    try {
      if (await _cache(source).exists()) {
        final cached =
            await compute(_decodeCache, await _cache(source).readAsString());
        if (request != _request) return;
        playlist = cached;
        loading = false;
        notifyListeners();
        unawaited(guide.open(source, cached));
        return;
      }
    } catch (_) {
      // Cache illisible : on recharge la source.
    }
    if (request == _request) await refresh();
  }

  Future<void> refresh() async {
    final source = active;
    if (source == null) return;
    final request = ++_request;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final loaded = await _load(source);
      await _cache(source).writeAsString(await compute(_encodeCache, loaded));
      if (request == _request) {
        playlist = loaded;
        unawaited(guide.open(source, loaded, force: true));
      }
    } catch (e) {
      if (request == _request) error = describeError(e);
    }
    if (request == _request) {
      loading = false;
      notifyListeners();
    }
  }

  Future<Playlist> _load(Source source) async {
    switch (source.type) {
      case SourceType.xtream:
        return XtreamClient(source, _client).load();
      case SourceType.file:
        throw SourceException(tr.errorRefreshFile);
      case SourceType.jellyfin:
      case SourceType.navidrome:
        throw SourceException(tr.errorIptvSource);
      case SourceType.url:
        final uri = Uri.tryParse(source.url.trim());
        if (uri == null || !uri.isScheme('http') && !uri.isScheme('https')) {
          throw SourceException(tr.errorPlaylistAddress);
        }
        final response = await _client.get(uri, headers: {
          'User-Agent': defaultUserAgent,
        }).timeout(const Duration(seconds: 90));
        if (response.statusCode != 200) {
          throw SourceException(tr.errorStatus(response.statusCode));
        }
        return compute(_parseText, decodeBytes(response.bodyBytes));
    }
  }

  Future<void> addSource(Source source, {List<int>? fileBytes}) async {
    if (fileBytes != null) {
      final parsed = await compute(_parseText, decodeBytes(fileBytes));
      await _cache(source).writeAsString(await compute(_encodeCache, parsed));
    }
    sources = [...sources, source];
    await select(source);
  }

  Future<void> removeSource(Source source) async {
    sources = [
      for (final s in sources)
        if (s.id != source.id) s,
    ];
    if (await _cache(source).exists()) await _cache(source).delete();
    await guide.forget(source.id);
    if (active?.id == source.id) {
      _request++;
      active = null;
      playlist = null;
      loading = false;
      error = null;
      if (sources.isNotEmpty) return select(sources.first);
    }
    await _save();
    notifyListeners();
  }

  String _favoriteKey(Channel c) => '${active?.id}|${c.key}';

  bool isFavorite(Channel channel) => favorites.contains(_favoriteKey(channel));

  Future<void> toggleFavorite(Channel channel) async {
    final key = _favoriteKey(channel);
    if (!favorites.remove(key)) favorites.add(key);
    notifyListeners();
    await _save();
  }

  Future<List<Channel>> episodes(Channel series) async {
    if (series.seriesId.isEmpty) return series.episodes;
    return XtreamClient(active!, _client).episodes(series);
  }
}

/// Les erreurs réseau peuvent contenir l'adresse complète, donc le mot de passe.
String describeError(Object error) => switch (error) {
      SourceException(:final message) => message,
      FormatException(:final message) => message,
      TimeoutException() => tr.errorTimeout,
      _ => tr.errorConnection,
    };
