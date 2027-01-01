// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ratel/app_state.dart';
import 'package:ratel/guide.dart';
import 'package:ratel/guide_page.dart';
import 'package:ratel/models.dart';
import 'package:ratel/xmltv.dart';

/// 1er janvier 2027, 20 h 10 UTC.
final _now =
    DateTime.utc(2027, 1, 1, 20, 10).millisecondsSinceEpoch ~/ 1000;

String _stamp(int minutes) {
  final d = DateTime.fromMillisecondsSinceEpoch(
      (_now + minutes * 60) * 1000,
      isUtc: true);
  String two(int n) => '$n'.padLeft(2, '0');
  return '${d.year}${two(d.month)}${two(d.day)}'
      '${two(d.hour)}${two(d.minute)}00 +0000';
}

String _programme(String id, int from, int to, String title) =>
    '<programme start="${_stamp(from)}" stop="${_stamp(to)}" channel="$id">'
    '<title lang="fr">$title</title><desc>Résumé de $title</desc></programme>';

final _xml = '<?xml version="1.0" encoding="UTF-8"?><tv>'
    '<channel id="Vide.fr"/>'
    '<channel id="C1.fr"><display-name>Première</display-name></channel>'
    '<channel id="C2.fr"><display-name>Ciné Lune</display-name></channel>'
    '<channel id="C3.fr"><display-name>Inconnue</display-name></channel>'
    '${_programme('C1.fr', 60, 120, 'Le film')}'
    '${_programme('C1.fr', -20, 60, 'Journal &amp; météo')}'
    '${_programme('C1.fr', -600, -500, 'Trop vieux')}'
    '${_programme('C1.fr', 4000, 4060, 'Trop loin')}'
    '${_programme('C2.fr', -5, 30, 'Court &#233;t&#xE9;')}'
    '${_programme('C3.fr', -5, 30, 'Ailleurs')}'
    '</tv>';

final _channels = [
  Channel(title: 'Une', url: 'http://h/1.ts', tvgId: 'c1.FR', group: 'A'),
  Channel(title: 'FR: Ciné Lune FHD', url: 'http://h/2.ts', group: 'B'),
  Channel(title: 'Sans guide', url: 'http://h/3.ts', group: 'B'),
];

Directory _temporary() {
  final directory = Directory.systemTemp.createTempSync('ratel');
  addTearDown(() {
    try {
      directory.deleteSync(recursive: true);
    } catch (_) {}
  });
  return directory;
}

Source _source(SourceType type) =>
    Source(id: '1', name: 'Essai', type: type, url: 'http://h', username: 'u');

void main() {
  test('Dates XMLTV', () {
    final noon = DateTime.utc(2027, 1, 1, 12).millisecondsSinceEpoch ~/ 1000;
    expect(parseXmltvDate('20270101120000 +0000'), noon);
    expect(parseXmltvDate('20270101130000 +0100'), noon);
    expect(parseXmltvDate('20270101083000 -0330'), noon);
    expect(parseXmltvDate('202701011200'), noon);
    expect(parseXmltvDate('demain'), 0);
  });

  test('Noms de chaînes rapprochés', () {
    expect(guideName('FR: TF1 FHD'), guideName('tf1'));
    expect(guideName('|FR| Canal+ HD'), guideName('CANAL+'));
    expect(guideName('Ciné Lune (1080p)'), guideName('Ciné-Lune'));
    expect(guideName('HD1'), 'hd1');
    expect(guideName('France 2'), isNot(guideName('France 3')));
  });

  test('Guide lu par morceaux de toute taille', () {
    for (final size in [1, 7, 50, 100000]) {
      final reader = XmltvReader(
        ids: {'c1.fr'},
        names: {guideName('FR: Ciné Lune FHD')},
        from: _now - 7200,
        to: _now + 36 * 3600,
      );
      for (var i = 0; i < _xml.length; i += size) {
        reader.add(_xml.substring(
            i, i + size > _xml.length ? _xml.length : i + size));
      }
      final data = reader.finish(_now);
      expect(data.of(_channels[0]).map((p) => p.title),
          ['Journal & météo', 'Le film']);
      expect(data.of(_channels[1]).single.title, 'Court été');
      expect(data.of(_channels[2]), isEmpty);
      expect(data.programmes.keys, isNot(contains('c3.fr')));
    }
  });

  test('Heures de fin absentes ou qui se chevauchent', () {
    Programme p(int start, int stop) =>
        Programme(start: start, stop: stop, title: '$start');
    final list = tidy([p(300, 0), p(100, 250), p(200, 300), p(300, 400)]);
    expect([for (final p in list) (p.start, p.stop)],
        [(100, 200), (200, 300), (300, 400)]);
  });

  test('Guide compressé téléchargé une fois, puis relu sur l’appareil',
      () async {
    final directory = _temporary();
    var downloads = 0;
    final client = MockClient((request) async {
      downloads++;
      return http.Response.bytes(gzip.encode(utf8.encode(_xml)), 200);
    });
    final playlist = Playlist(_channels, epgUrls: ['http://h/guide.xml.gz']);
    for (var i = 0; i < 2; i++) {
      final guide = Guide(directory, client, clock: () => _now);
      addTearDown(guide.dispose);
      await guide.open(_source(SourceType.url), playlist);
      expect(guide.error, isNull);
      expect(guide.current(_channels[0])!.title, 'Journal & météo');
      expect(guide.current(_channels[1])!.description, 'Résumé de Court été');
      expect(guide.current(_channels[2]), isNull);
    }
    expect(downloads, 1);
    expect(
      directory.listSync().map((f) => f.path.split('/').last),
      ['guide_1.json'],
    );

    // Trop ancien, il est renouvelé ; en cas d'échec, l'ancien reste.
    final later = Guide(
      directory,
      MockClient((_) async => http.Response('', 500)),
      clock: () => _now + 13 * 3600,
    );
    addTearDown(later.dispose);
    await later.open(_source(SourceType.url), playlist);
    expect(later.error, contains('indisponible'));
    expect(later.of(_channels[0]), hasLength(2));
  });

  test('Xtream : chaîne par chaîne si le guide complet manque', () async {
    final asked = <String>[];
    final client = MockClient((request) async {
      if (request.url.path == '/xmltv.php') return http.Response('', 404);
      asked.add(request.url.queryParameters['stream_id']!);
      return http.Response(
        jsonEncode({
          'epg_listings': [
            {
              'title': base64.encode(utf8.encode('Météo')),
              'description': '',
              'start_timestamp': '${_now - 60}',
              'stop_timestamp': '${_now + 600}',
            },
          ],
        }),
        200,
      );
    });
    final guide = Guide(_temporary(), client, clock: () => _now);
    addTearDown(guide.dispose);
    await guide.open(
      _source(SourceType.xtream),
      Playlist(_channels, epgUrls: ['http://h/xmltv.php']),
    );
    expect(guide.error, isNull);
    expect(guide.current(_channels[0]), isNull);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(guide.current(_channels[0])!.title, 'Météo');
    guide.current(_channels[0]);
    expect(asked, ['1']);
  });

  test('Adresse du guide déduite d’une playlist Xtream', () {
    final source = Source(
      id: '1',
      name: '',
      type: SourceType.url,
      url: 'http://h:80/get.php?username=u&password=p&type=m3u_plus',
    );
    expect(guideUrls(source, Playlist([])),
        ['http://h/xmltv.php?username=u&password=p']);
    expect(guideUrls(_source(SourceType.url), Playlist([])), isEmpty);
  });

  for (final size in const [Size(360, 640), Size(1280, 720)]) {
    testWidgets('Grille des programmes en ${size.width.toInt()} de large',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final directory = _temporary();
      final state = AppState(
        directory,
        client: MockClient(
            (_) async => http.Response.bytes(utf8.encode(_xml), 200)),
        clock: () => _now,
      );
      final source = _source(SourceType.url);
      await tester.runAsync(() async {
        state.active = source;
        state.playlist = Playlist(_channels, epgUrls: ['http://h/guide.xml']);
        state.favorites.add('1|${_channels[0].key}');
        await state.guide.open(source, state.playlist!);
      });
      final opened = <String>[];
      await tester.pumpWidget(MaterialApp(
        home: GuidePage(
          state: state,
          isPlaying: (_) => false,
          onOpen: (channel, channels, label) =>
              opened.add('${channel.title}/${channels.length}/$label'),
        ),
      ));
      await tester.pumpAndSettle();
      // Les favoris d'abord.
      expect(find.text('Une'), findsOneWidget);
      expect(find.text('Sans guide'), findsNothing);
      expect(tester.takeException(), isNull);

      // La chaîne ou son programme en cours l'ouvrent.
      await tester.tap(find.text('Une'));
      await tester.tap(find.text('Journal & météo'));
      expect(opened, ['Une/1/Favoris', 'Une/1/Favoris']);

      // Un programme à venir montre ses détails.
      await tester.tap(find.byTooltip('Plus tard'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Le film'));
      await tester.pumpAndSettle();
      expect(find.text('Résumé de Le film'), findsOneWidget);
      await tester.tap(find.text('Ouvrir la chaîne'));
      await tester.pumpAndSettle();
      expect(opened, hasLength(3));

      // Télécommande : la gauche revient vers maintenant.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Maintenant'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Favoris'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Toutes les chaînes').last);
      await tester.pumpAndSettle();
      expect(find.text('Court été'), findsOneWidget);
      expect(find.text('Programme inconnu'), findsOneWidget);
      expect(tester.takeException(), isNull);
      state.guide.close();
      await tester.pumpWidget(const SizedBox());
    });
  }
}
