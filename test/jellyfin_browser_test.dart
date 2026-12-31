// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ratel/alphabet_bar.dart';
import 'package:ratel/jellyfin.dart';
import 'package:ratel/jellyfin_browser.dart';
import 'package:ratel/jellyfin_filter.dart';
import 'package:ratel/models.dart';

void main() {
  /// Bibliothèque de 520 films, vingt par lettre : « A00 », « A01 »…
  final titles = [
    for (final letter in AlphabetBar.letters.skip(1))
      for (var i = 0; i < 20; i++) '$letter${'$i'.padLeft(2, '0')}',
  ];
  final requests = <Map<String, String>>[];

  final client = JellyfinClient(
    Source(
      id: 'jellyfin',
      name: 'Alice',
      type: SourceType.jellyfin,
      url: 'http://127.0.0.1',
      username: 'alice',
      password: 'jeton',
      extra: 'u1|d1',
    ),
    MockClient((request) async {
      final query = request.url.queryParameters;
      Object body;
      if (request.url.path == '/Items/Filters') {
        body = {
          'Genres': ['Drame', 'Action'],
          'Years': [1994, 1999, 2021],
        };
      } else {
        requests.add(query);
        var list = titles;
        if (query['nameLessThan'] case final String limit) {
          list = [for (final t in list) if (t.compareTo(limit) < 0) t];
        }
        if (query['genres'] == 'Drame') list = list.take(3).toList();
        final start = int.parse(query['startIndex'] ?? '0');
        body = {
          'TotalRecordCount': list.length,
          'Items': [
            for (final t in list.skip(start).take(int.parse(query['limit']!)))
              {'Id': t, 'Name': t, 'Type': 'Movie', 'MediaType': 'Video'},
          ],
        };
      }
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    }),
  );
  final library = JellyfinItem({
    'Id': 'films',
    'Name': 'Films',
    'CollectionType': 'movies',
    'IsFolder': true,
  });

  setUp(requests.clear);

  test('Filtres traduits pour Jellyfin', () {
    const filter = JellyfinFilter(
      genre: 'Science-fiction',
      decade: 1990,
      status: JellyfinStatus.unplayed,
      favorite: true,
      sort: JellyfinSort.added,
    );
    expect(filter.toQuery(), {
      'genres': 'Science-fiction',
      'years': '1990,1991,1992,1993,1994,1995,1996,1997,1998,1999',
      'filters': 'IsUnplayed,IsFavorite',
      'sortBy': 'DateCreated,SortName',
      'sortOrder': 'Descending,Ascending',
    });
    final cleared = filter.copyWith(genre: () => null, favorite: false);
    expect(cleared.genre, isNull);
    expect(cleared.decade, 1990);
    expect(const JellyfinFilter().isActive, isFalse);
  });

  test('Lettre de classement', () {
    expect(AlphabetBar.letterOf('matrix'), 'M');
    expect(AlphabetBar.letterOf('0000000012 hommes'), '#');
    expect(AlphabetBar.letterOf(''), '#');
  });

  test('Catégorie : même groupe, sans les séries', () {
    Channel channel(String title, String group, [MediaKind? kind]) => Channel(
          title: title,
          url: title,
          group: group,
          kind: kind ?? MediaKind.live,
        );
    final a = channel('a', 'Infos');
    final all = [
      a,
      channel('b', 'Sport'),
      channel('c', 'Infos'),
      channel('d', 'Infos', MediaKind.series),
    ];
    List<String> names(bool byGroup) =>
        [for (final c in categoryOf(all, a, byGroup: byGroup)) c.title];
    expect(names(true), ['a', 'c']);
    expect(names(false), ['a', 'b', 'c']);
  });

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: JellyfinBrowser(
          client: client,
          library: library,
          itemBuilder: (item, _) => Text(item.name),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Alphabet : saut direct à une lettre', (tester) async {
    await pump(tester, const Size(1000, 700));
    expect(find.text('A00'), findsOneWidget);
    expect(find.text('T00'), findsNothing);

    await tester.tap(find.text('T'));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(find.text('T00'), findsOneWidget);
    // Les pages intermédiaires ne sont pas téléchargées.
    final pages = [
      for (final r in requests)
        if (!r.containsKey('nameLessThan')) int.parse(r['startIndex']!),
    ];
    expect(pages.any((p) => p > 60 && p < 300), isFalse, reason: '$pages');

    await tester.tap(find.text('#'));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(find.text('A00'), findsOneWidget);
  });

  testWidgets('Alphabet au doigt sur un écran bas', (tester) async {
    await pump(tester, const Size(640, 320));
    final bar = tester.getRect(find.byType(AlphabetBar));
    final gesture = await tester.startGesture(bar.topCenter);
    for (var i = 1; i <= 20; i++) {
      await gesture.moveTo(bar.topCenter + Offset(0, bar.height * i / 20.2));
      await tester.pump(const Duration(milliseconds: 16));
    }
    // La lettre s'affiche en grand sous le doigt.
    expect(find.byType(CircleAvatar), findsOneWidget);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(find.byType(CircleAvatar), findsNothing);
    expect(find.text('Z00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Filtre par genre, et alphabet masqué hors tri par titre',
      (tester) async {
    await pump(tester, const Size(1200, 700));
    await tester.tap(find.text('Tous les genres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drame'));
    await tester.pumpAndSettle();
    expect(find.text('A02'), findsOneWidget);
    expect(find.text('A03'), findsNothing);

    await tester.ensureVisible(find.text('Effacer les filtres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Effacer les filtres'));
    await tester.pumpAndSettle();
    expect(find.text('A03'), findsOneWidget);
    expect(find.byType(AlphabetBar), findsOneWidget);

    await tester.ensureVisible(find.text('Trier : Titre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trier : Titre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mieux notés'));
    await tester.pumpAndSettle();
    expect(requests.last['sortBy'], 'CommunityRating,SortName');
    expect(find.byType(AlphabetBar), findsNothing);
  });
}
