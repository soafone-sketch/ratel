// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

typedef _Service = ({
  String name,
  String path,
  String interface,
  String release,
  bool session,
});

/// Empêche l'écran de s'éteindre ou l'économiseur de se lancer.
class ScreenAwake {
  ScreenAwake({@visibleForTesting this.connect = DBusClient.session});

  final DBusClient Function() connect;

  /// Chaque bureau Linux écoute l'un de ces services. Le portail utilisé par
  /// wakelock_plus n'existe pas partout, et échoue sans le dire.
  static const _services = <_Service>[
    // Cinnamon, MATE, GNOME.
    (
      name: 'org.gnome.SessionManager',
      path: '/org/gnome/SessionManager',
      interface: 'org.gnome.SessionManager',
      release: 'Uninhibit',
      session: true,
    ),
    // KDE, Xfce.
    (
      name: 'org.freedesktop.ScreenSaver',
      path: '/org/freedesktop/ScreenSaver',
      interface: 'org.freedesktop.ScreenSaver',
      release: 'UnInhibit',
      session: false,
    ),
    // Extinction de l'écran sous Xfce.
    (
      name: 'org.freedesktop.PowerManagement',
      path: '/org/freedesktop/PowerManagement/Inhibit',
      interface: 'org.freedesktop.PowerManagement.Inhibit',
      release: 'UnInhibit',
      session: false,
    ),
  ];

  bool _wanted = false;
  bool _active = false;
  Future<void>? _running;

  /// Gardée ouverte : le bureau lève le blocage si la connexion se ferme.
  DBusClient? _client;
  final _cookies = <_Service, int>{};

  Future<void> set(bool value) {
    _wanted = value;
    return _running ??= _apply().whenComplete(() => _running = null);
  }

  /// Une demande à la fois, jusqu'à l'état voulu.
  Future<void> _apply() async {
    while (_active != _wanted) {
      final value = _active = _wanted;
      if (Platform.isLinux) {
        await (value ? _inhibit() : _release());
      } else {
        try {
          await WakelockPlus.toggle(enable: value);
        } catch (e) {
          debugPrint('Veille : ${e.runtimeType}');
        }
      }
    }
  }

  Future<void> _inhibit() async {
    final client = _client ??= connect();
    for (final service in _services) {
      try {
        final reply = await _object(client, service).callMethod(
          service.interface,
          'Inhibit',
          [
            const DBusString('fr.soafone.ratel'),
            if (service.session) const DBusUint32(0),
            const DBusString('Lecture vidéo'),
            // 8 : la session n'est pas considérée comme inactive.
            if (service.session) const DBusUint32(8),
          ],
          replySignature: DBusSignature('u'),
        );
        _cookies[service] = reply.returnValues.single.asUint32();
      } catch (_) {
        // Absent de ce bureau.
      }
    }
    if (_cookies.isEmpty) debugPrint('Veille : aucun service disponible');
  }

  Future<void> _release() async {
    final client = _client;
    if (client == null) return;
    for (final MapEntry(key: service, value: cookie) in _cookies.entries) {
      try {
        await _object(client, service).callMethod(
          service.interface,
          service.release,
          [DBusUint32(cookie)],
          replySignature: DBusSignature.empty,
        );
      } catch (_) {
        // Le service a pu redémarrer entre-temps.
      }
    }
    _cookies.clear();
  }

  DBusRemoteObject _object(DBusClient client, _Service service) =>
      DBusRemoteObject(
        client,
        name: service.name,
        path: DBusObjectPath(service.path),
      );
}
