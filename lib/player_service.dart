// Copyright (c) 2021, 2022 Astroncia; 2023 yuki-chan-nya; 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'equalizer.dart';
import 'guide.dart';
import 'l10n.dart';
import 'models.dart';
import 'xtream.dart';

/// hover : ouvert par la souris, se referme quand elle s'en va.
/// pinned : ouvert volontairement, au clavier, au bouton ou à la télécommande.
enum ChannelPanelMode { closed, hover, pinned }

class PlayerService extends ChangeNotifier {
  PlayerService() {
    controller = VideoController(player);
    equalizer.addListener(_scheduleEqualizer);
    _subscriptions = [
      player.stream.error.listen((_) {
        error = tr.errorPlayback;
        notifyListeners();
      }),
      player.stream.position.listen((position) {
        if (position > Duration.zero && error != null) {
          error = null;
          notifyListeners();
        }
        if (position > Duration.zero) _position = position;
        if (position > const Duration(seconds: 10)) _retries = 0;
      }),
      player.stream.completed.listen((completed) {
        if (completed) _onCompleted();
      }),
    ];
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      final channel = _reported;
      if (channel == null) return;
      _report(channel.reporter?.progress(
        channel,
        _position,
        !player.state.playing,
      ));
    });
  }

  final Player player = Player(
    configuration: const PlayerConfiguration(
      title: 'RATEL',
      protocolWhitelist: [
        'udp', 'rtp', 'rtsp', 'rtmp', 'rtmps', 'tcp', 'tls', 'data', 'file', //
        'http', 'https', 'crypto', 'httpproxy', 'hls',
      ],
    ),
  );
  late final VideoController controller;
  late final List<StreamSubscription<dynamic>> _subscriptions;

  late final Timer _timer;

  final equalizer = Equalizer();
  Timer? _equalizerTimer;

  /// Regroupe les changements pendant qu'un curseur bouge.
  void _scheduleEqualizer() {
    if (_equalizerTimer?.isActive ?? false) return;
    _equalizerTimer = Timer(const Duration(milliseconds: 120), () async {
      final platform = player.platform;
      if (platform is! NativePlayer) return;
      await platform.setProperty(
        'replaygain-fallback',
        equalizer.headroom.toStringAsFixed(1),
      );
      await platform.setProperty('af', equalizer.filter);
    });
  }

  /// Programmes des chaînes, affichés à côté de la vidéo.
  Guide? guide;

  Channel? current;

  /// Élément dont le serveur attend encore l'arrêt.
  Channel? _reported;
  Duration _position = Duration.zero;
  List<Channel> _queue = const [];
  String? error;
  int _retries = 0;

  final channelPanel = ValueNotifier(ChannelPanelMode.closed);

  /// Liste d'où vient la lecture, dont on tire la catégorie en cours.
  List<Channel> _catalog = const [];
  bool _byGroup = false;
  String _label = '';
  List<Channel>? _category;
  String? _categoryGroup;

  /// Autres chaînes de la catégorie en cours, y compris celle-ci.
  List<Channel> get category {
    final channel = current;
    if (channel == null || channel.isMusic) return const [];
    // Une liste peut compter des dizaines de milliers de chaînes.
    if (_category == null || _byGroup && _categoryGroup != channel.group) {
      _category = categoryOf(_catalog, channel, byGroup: _byGroup);
      _categoryGroup = channel.group;
    }
    return _category!;
  }

  bool get hasCategory => category.length > 1;

  String get categoryLabel {
    if (!_byGroup) return _label;
    final group = current?.group ?? '';
    return group.isEmpty ? tr.noGroup : group;
  }

  void toggleChannelPanel() {
    if (channelPanel.value != ChannelPanelMode.closed) {
      closeChannelPanel();
    } else if (hasCategory) {
      channelPanel.value = ChannelPanelMode.pinned;
    }
  }

  void closeChannelPanel() => channelPanel.value = ChannelPanelMode.closed;

  /// Lit une chaîne du menu ; précédent et suivant restent dans la catégorie.
  Future<void> playFromCategory(Channel channel) async {
    _queue = category;
    if (channelPanel.value == ChannelPanelMode.pinned) closeChannelPanel();
    if (channel.key == current?.key && error == null) return;
    _retries = 0;
    await _open(channel);
  }

  /// [catalog] : toute la liste d'origine, sans la recherche en cours. Avec
  /// [byGroup], la catégorie est le groupe de la chaîne ; sinon toute la
  /// liste, présentée sous le nom [label].
  Future<void> play(
    Channel channel,
    List<Channel> queue, {
    List<Channel>? catalog,
    bool byGroup = false,
    String? label,
  }) async {
    _queue = queue;
    _catalog = catalog ?? queue;
    _byGroup = byGroup;
    _label = label ?? tr.inThisList;
    _category = null;
    _retries = 0;
    await _open(channel);
  }

  Future<void> _open(Channel channel) async {
    _finish();
    current = channel;
    error = null;
    _position = channel.start;
    notifyListeners();
    if (player.platform case final NativePlayer platform) {
      // Direct : après une coupure du réseau, trois secondes d'avance évitent
      // qu'elle se répète aussitôt.
      final live = channel.kind == MediaKind.live;
      await platform.setProperty('cache-pause-wait', live ? '3' : '1');
    }
    if (!identical(channel, current)) return;
    await player.open(Media(
      channel.url,
      start: channel.start > Duration.zero ? channel.start : null,
      httpHeaders: {
        'User-Agent': defaultUserAgent,
        ...channel.headers,
      },
    ));
    if (!identical(channel, current) || channel.reporter == null) return;
    _reported = channel;
    _report(channel.reporter?.started(channel, channel.start));
  }

  void _finish() {
    final channel = _reported;
    _reported = null;
    if (channel != null) {
      _report(channel.reporter?.stopped(channel, _position));
    }
  }

  /// Un serveur injoignable ne doit pas gêner la lecture.
  void _report(Future<void>? request) {
    request?.catchError((Object _) {});
  }

  Future<void> _onCompleted() async {
    final channel = current;
    if (channel == null) return;
    if (channel.kind == MediaKind.live) return _reconnect();
    // Sans lecture réelle, on n'enchaîne pas : toute la liste défilerait.
    final played = _position > const Duration(seconds: 1);
    _finish();
    if (channel.autoNext && played) await step(1, wrap: false);
  }

  double _audible = 100;

  /// Volume de 0 à 100.
  Future<void> setVolume(double volume) =>
      player.setVolume(volume.clamp(0.0, 100.0));

  Future<void> changeVolume(double offset) =>
      setVolume(player.state.volume + offset);

  Future<void> toggleMute() async {
    final volume = player.state.volume;
    if (volume > 0) _audible = volume;
    await setVolume(volume > 0 ? 0 : _audible);
  }

  Future<void> seekBy(Duration offset) async {
    final target = player.state.position + offset;
    await player.seek(target < Duration.zero ? Duration.zero : target);
  }

  /// Un direct ne se termine pas : c'est une coupure, on relance trois fois.
  Future<void> _reconnect() async {
    final channel = current;
    if (channel == null || channel.kind != MediaKind.live) return;
    if (_retries >= 3) return;
    _retries++;
    await Future<void>.delayed(Duration(seconds: 2 * _retries));
    if (identical(channel, current)) await _open(channel);
  }

  Future<void> step(int offset, {bool wrap = true}) async {
    final channel = current;
    if (channel == null) return;
    final playable = [
      for (final c in _queue)
        if (!c.isSeries) c,
    ];
    final index = playable.indexWhere((c) => c.key == channel.key);
    if (index < 0) return;
    if (!wrap && index + offset >= playable.length) return;
    _retries = 0;
    await _open(playable[(index + offset) % playable.length]);
  }

  Future<void> stop() async {
    _finish();
    current = null;
    error = null;
    notifyListeners();
    await player.stop();
  }

  @override
  void dispose() {
    _timer.cancel();
    _equalizerTimer?.cancel();
    equalizer.dispose();
    channelPanel.dispose();
    for (final s in _subscriptions) {
      s.cancel();
    }
    player.dispose();
    super.dispose();
  }
}
