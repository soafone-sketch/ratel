// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ratel/app_state.dart';
import 'package:ratel/update_widgets.dart';
import 'package:ratel/updater.dart';
import 'package:ratel/version.dart';

const _bytes = [1, 2, 3, 4];

Map<String, dynamic> _release({String version = '1.2.0', String? digest}) => {
      'tag_name': 'v$version',
      'body': '- Un ajout\n  sur deux lignes\n- Un autre',
      'assets': [
        {
          'name': 'app.bin',
          'browser_download_url': 'https://exemple.test/app.bin',
          'digest': digest ?? 'sha256:${sha256.convert(_bytes)}',
          'size': _bytes.length,
        },
      ],
    };

Directory _temporary() {
  final directory = Directory.systemTemp.createTempSync('ratel é');
  addTearDown(() {
    try {
      directory.deleteSync(recursive: true);
    } catch (_) {}
  });
  return directory;
}

http.Client _server(Map<String, dynamic> release) =>
    MockClient((request) async => request.url.path == '/app.bin'
        ? http.Response.bytes(_bytes, 200)
        : http.Response.bytes(utf8.encode(jsonEncode(release)), 200));

void _write(String path, String text) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(text);

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('Version affichée identique à celle de pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version: '));
    expect(line.substring(9).split('+').first.trim(), appVersion);
  });

  test('Comparaison des versions', () {
    expect(isNewer('0.10.0', '0.9.9'), isTrue);
    expect(isNewer('1.0', '0.9.9'), isTrue);
    expect(isNewer('0.8.0', '0.8.0'), isFalse);
    expect(isNewer('0.8', '0.8.0'), isFalse);
    expect(isNewer('0.7.9', '0.8.0'), isFalse);
  });

  test('Nouvelle version téléchargée, vérifiée puis installée', () async {
    final folder = Directory('${_temporary().path}/update');
    final steps = <String>[];
    final updater = Updater(
      folder,
      client: _server(_release()),
      current: '1.1.0',
      file: 'app.bin',
      beforeInstall: () async => steps.add('réglages'),
      install: (file) async => steps.add('${await file.length()} octets'),
    );
    await updater.check(quiet: true);
    expect(updater.release!.version, '1.2.0');
    expect(updater.release!.notes, '• Un ajout sur deux lignes\n• Un autre');
    await updater.update();
    expect(steps, ['réglages', '4 octets']);
    expect(updater.progress, 1);
  });

  test('Vérification espacée au retour dans l’appli', () async {
    var requests = 0;
    final updater = Updater(
      Directory('${_temporary().path}/update'),
      client: MockClient((_) async {
        requests++;
        return http.Response(jsonEncode(_release()), 200);
      }),
      current: '1.2.0',
      file: 'app.bin',
    );
    await updater.checkSometimes();
    await updater.checkSometimes();
    expect(requests, 1);
    await updater.check();
    expect(requests, 2);
  });

  test('Fichier abîmé jamais installé', () async {
    final folder = Directory('${_temporary().path}/update');
    var installed = false;
    final updater = Updater(
      folder,
      client: _server(_release(digest: 'sha256:${'0' * 64}')),
      current: '1.1.0',
      file: 'app.bin',
      install: (_) async => installed = true,
    );
    await updater.check();
    await updater.update();
    expect(installed, isFalse);
    expect(updater.message, contains('abîmé'));
    expect(folder.existsSync(), isFalse);
    expect(updater.step, UpdateStep.idle);
  });

  test('Rien à proposer : même version, sans empreinte ou sans réseau',
      () async {
    final folder = Directory('${_temporary().path}/update');
    Future<Updater> check(http.Client client, {bool quiet = false}) async {
      final updater = Updater(folder,
          client: client, current: '1.2.0', file: 'app.bin');
      await updater.check(quiet: quiet);
      expect(updater.release, isNull);
      return updater;
    }

    expect((await check(_server(_release()))).message, 'RATEL est à jour.');
    await check(_server(_release(version: '2.0', digest: '')));
    final offline =
        MockClient((_) async => throw const SocketException('coupé'));
    expect((await check(offline)).message, contains('impossible'));
    expect((await check(offline, quiet: true)).message, isNull);
  });

  test('Réglages retrouvés depuis la copie si le fichier est abîmé', () async {
    final directory = _temporary();
    final state = AppState(directory);
    await state.init();
    state.favorites.add('1|chaîne');
    state.setCheckUpdates(false);
    await state.prepareUpdate();
    _write('${directory.path}/settings.json', '{"sour');
    final restored = AppState(directory);
    await restored.init();
    expect(restored.favorites, {'1|chaîne'});
    expect(restored.checkUpdates, isFalse);
    expect(restored.error, isNull);
  });

  test('Fichiers remplacés, les autres intacts', () async {
    final target = _temporary().path;
    _write('$target/ratel', 'ancien');
    _write('$target/data/a', 'ancien');
    _write('$target/data/retiré', 'ancien');
    _write('$target/mes notes.txt', 'à moi');
    final staged = '$target/.update/bundle';
    _write('$staged/ratel', 'nouveau');
    _write('$staged/data/a', 'nouveau');
    _write('$staged/lib/b', 'nouveau');
    await replaceBundle(Directory(staged), Directory(target));
    expect(_read('$target/ratel'), 'nouveau');
    expect(_read('$target/data/a'), 'nouveau');
    expect(_read('$target/lib/b'), 'nouveau');
    expect(File('$target/data/retiré').existsSync(), isFalse);
    expect(_read('$target/mes notes.txt'), 'à moi');
  });

  test('Archive décompressée, archive illisible refusée', () async {
    final root = _temporary().path;
    _write('$root/source/ratel/data/a', 'nouveau');
    final result = await Process.run(
      'tar',
      ['-czf', 'app.tar.gz', '-C', 'source', 'ratel'],
      workingDirectory: root,
    );
    expect(result.exitCode, 0, reason: '${result.stderr}');
    final target = Directory('$root/appli')..createSync();
    final staged = await unpack(File('$root/app.tar.gz'), target);
    expect(_read('${staged.path}/data/a'), 'nouveau');

    _write('$root/faux.tar.gz', 'pas une archive');
    await expectLater(unpack(File('$root/faux.tar.gz'), target),
        throwsA(isA<UpdateException>()));
    expect(Directory('$root/appli/.update').existsSync(), isFalse);
  });

  test('Windows : remplacé après fermeture, puis relancé', () async {
    final root = _temporary().path;
    final target = Directory('$root/Mon dossier [1]')..createSync();
    final system = '${Platform.environment['SystemRoot']}\\System32';
    // Un vrai programme, ouvert pendant la mise à jour.
    final executable = File('$system\\PING.EXE')
        .copySync('${target.path}\\ratel.exe');
    _write('${target.path}/data/a', 'ancien');
    final running = await Process.start(
        executable.path, ['-n', '4', '127.0.0.1']);
    final staged = '${target.path}/.update/bundle';
    // « relance » écrit un fichier témoin.
    File('$system\\whoami.exe').copySync(
        (File('$staged/ratel.exe')..createSync(recursive: true)).path);
    _write('$staged/data/a', 'nouveau');
    final download = Directory('$root/update');
    await startWindowsScript(
      staged: Directory(staged),
      executable: executable,
      waitFor: running.pid,
      folder: download,
    );
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(_read('${target.path}/data/a'), 'ancien');
    await running.exitCode;
    for (var i = 0; i < 80 && download.existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    final log = File('${download.path}.log');
    expect(log.existsSync() ? log.readAsBytesSync() : '', '');
    expect(_read('${target.path}/data/a'), 'nouveau');
    expect(executable.lengthSync(), File('$system\\whoami.exe').lengthSync());
    expect(Directory('${target.path}/.update').existsSync(), isFalse);
    expect(download.existsSync(), isFalse);
  }, skip: !Platform.isWindows, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('Annonce lisible sur un petit téléphone', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final updater = Updater(
      Directory('inutile'),
      client: _server(_release()),
      current: '1.1.0',
      file: 'app.bin',
      install: (_) async {},
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(bottomNavigationBar: UpdateBar(updater: updater)),
    ));
    expect(find.text('Mettre à jour'), findsNothing);
    await updater.check(quiet: true);
    await tester.pumpAndSettle();
    expect(find.text('RATEL 1.2.0 est disponible'), findsOneWidget);
    await tester.tap(find.text('Nouveautés'));
    await tester.pumpAndSettle();
    expect(find.textContaining('• Un ajout'), findsOneWidget);
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Plus tard'));
    await tester.pumpAndSettle();
    expect(find.text('Mettre à jour'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
