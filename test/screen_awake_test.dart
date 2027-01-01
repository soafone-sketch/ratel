// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

@TestOn('linux')
library;

import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ratel/screen_awake.dart';

/// Bureau factice : note les blocages en cours.
class _Desktop extends DBusObject {
  _Desktop(super.path, this.release);

  final String release;
  final active = <int>{};
  final flags = <int>[];
  int requests = 0;

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.name == 'Inhibit') {
      active.add(++requests);
      if (call.values.length == 4) flags.add(call.values[3].asUint32());
      return DBusMethodSuccessResponse([DBusUint32(requests)]);
    }
    if (call.name == release) {
      active.remove(call.values.single.asUint32());
      return DBusMethodSuccessResponse();
    }
    return DBusMethodErrorResponse.unknownMethod();
  }
}

void main() {
  late DBusServer server;
  late DBusAddress address;
  final clients = <DBusClient>[];

  DBusClient connect() {
    final client = DBusClient(address);
    clients.add(client);
    return client;
  }

  setUp(() async {
    server = DBusServer();
    address = await server.listenAddress(
      DBusAddress.unix(dir: Directory.systemTemp),
    );
  });
  tearDown(() async {
    for (final client in clients) {
      await client.close();
    }
    clients.clear();
    await server.close();
  });

  Future<_Desktop> desktop(String name, String path, String release) async {
    final object = _Desktop(DBusObjectPath(path), release);
    final client = connect();
    await client.registerObject(object);
    await client.requestName(name);
    return object;
  }

  test('Cinnamon : bloqué pendant la lecture, libéré ensuite', () async {
    final session = await desktop(
      'org.gnome.SessionManager',
      '/org/gnome/SessionManager',
      'Uninhibit',
    );
    final awake = ScreenAwake(connect: connect);
    await awake.set(true);
    await awake.set(true);
    expect(session.active, hasLength(1));
    expect(session.flags, [8]);
    await awake.set(false);
    expect(session.active, isEmpty);

    // Pause et reprise rapides : le dernier état gagne.
    awake
      ..set(true)
      ..set(false)
      ..set(true);
    await awake.set(true);
    expect(session.active, hasLength(1));
    await awake.set(false);
    expect(session.active, isEmpty);
  });

  test('Autres bureaux, et aucun service', () async {
    final awake = ScreenAwake(connect: connect);
    await awake.set(true);
    await awake.set(false);
    final saver = await desktop(
      'org.freedesktop.ScreenSaver',
      '/org/freedesktop/ScreenSaver',
      'UnInhibit',
    );
    await awake.set(true);
    expect(saver.active, hasLength(1));
    await awake.set(false);
    expect(saver.active, isEmpty);
  });
}
