// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ratel/app_state.dart';
import 'package:ratel/equalizer.dart';
import 'package:ratel/equalizer_panel.dart';
import 'package:ratel/gamepad_mapping.dart';
import 'package:ratel/gamepad_page.dart';
import 'package:ratel/guide_page.dart';
import 'package:ratel/l10n.dart';
import 'package:ratel/l10n/app_localizations.dart';
import 'package:ratel/login_page.dart';
import 'package:ratel/models.dart';
import 'package:ratel/settings_page.dart';
import 'package:ratel/sources_page.dart';
import 'package:ratel/updater.dart';
import 'package:ratel/welcome_page.dart';

Map<String, String> _texts(File file) => {
      for (final MapEntry(:key, :value)
          in (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>)
              .entries)
        if (!key.startsWith('@')) key: value as String,
    };

/// Valeurs insérées dans un texte, sans les mots d'un pluriel.
Set<String> _values(String text) => {
      for (final m in RegExp(r'\{(\w+)(?:\}|, plural)').allMatches(text))
        if (!text.contains(', plural') || m[1] == 'count') m[1]!,
    };

Widget _app(AppState state, Widget home) => LanguageBuilder(
      language: state.language,
      builder: (_, locale) => MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: home,
      ),
    );

void main() {
  late Directory directory;
  late AppState state;
  setUp(() {
    directory = Directory.systemTemp.createTempSync('ratel');
    state = AppState(directory);
  });
  tearDown(() {
    applyLanguage('fr', const []);
    directory.deleteSync(recursive: true);
  });

  test('Chaque langue a tous les textes et toutes les valeurs', () {
    final files = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.arb'));
    expect(files, hasLength(languages.length));
    final french = _texts(File('lib/l10n/app_fr.arb'));
    for (final file in files) {
      final texts = _texts(file);
      expect(texts.keys.toSet(), french.keys.toSet(), reason: file.path);
      for (final MapEntry(:key, :value) in texts.entries) {
        expect(value.trim(), isNotEmpty, reason: '${file.path} $key');
        expect(_values(value), _values(french[key]!),
            reason: '${file.path} $key');
      }
    }
  });

  test('Langue choisie, sinon celle de l’appareil, sinon l’anglais', () {
    const device = [Locale('pt', 'BR'), Locale('de', 'AT'), Locale('es')];
    expect(resolveLanguage('', device), const Locale('de'));
    expect(resolveLanguage('ar', device), const Locale('ar'));
    expect(resolveLanguage('inconnue', device), const Locale('de'));
    expect(resolveLanguage('', const [Locale('pt')]), const Locale('en'));
    expect(resolveLanguage('', const []), const Locale('en'));
    expect(
      resolveLanguage(
        '',
        const [Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans')],
      ),
      const Locale('zh'),
    );
  });

  test('Pluriels', () {
    applyLanguage('ar', const []);
    expect({
      for (final n in [0, 1, 2, 3, 11, 100]) tr.songCount(n)
    }, hasLength(6));
    applyLanguage('fr', const []);
    expect(tr.songCount(1), '1 titre');
    expect(tr.songCount(12), '12 titres');
  });

  test('Langue et réserve TV retrouvées au redémarrage', () async {
    await state.init();
    expect(state.language.value, '');
    expect(state.liveBuffer.value, 5);
    state
      ..setLanguage('it')
      ..setLiveBuffer(10);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    final next = AppState(directory);
    await next.init();
    expect(next.language.value, 'it');
    expect(next.liveBuffer.value, 10);
  });

  testWidgets('Changement immédiat, sans quitter la page', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('es', 'MX')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(_app(
      state,
      SettingsPage(state: state, updater: Updater(directory)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Ajustes'), findsOneWidget);

    await tester.tap(find.text('Español'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('الإعدادات'))),
        TextDirection.rtl);

    // L'appareil change de langue : le choix reste prioritaire.
    tester.platformDispatcher.localesTestValue = const [Locale('de')];
    await tester.pumpAndSettle();
    expect(find.text('الإعدادات'), findsOneWidget);
    state.setLanguage('');
    await tester.pumpAndSettle();
    expect(find.text('Einstellungen'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
  });

  for (final code in languages.keys) {
    for (final size in const [Size(320, 568), Size(1280, 800)]) {
      testWidgets('Écrans en $code, ${size.width.round()} px', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final updater = Updater(directory);
        state
          ..language.value = code
          ..playlist = Playlist(const []);
        final errors = <String>[];
        final pages = {
          'accueil': Scaffold(
            body: WelcomePage(
              accounts: const {Service.jellyfin: 'Alice'},
              onSelect: (_) {},
              onSettings: () {},
            ),
          ),
          'réglages': SettingsPage(state: state, updater: updater),
          'manette': GamepadPage(
            mapping: PadMapping()
              ..set(PadInput.b, null)
              ..set(PadInput.a, null),
          ),
          'connexion': LoginPage(state: state, type: SourceType.jellyfin),
          'sources': SourcesPage(state: state),
          'programme': GuidePage(
            state: state,
            isPlaying: (_) => false,
            onOpen: (_, __, ___) {},
          ),
          'égaliseur': Scaffold(
            appBar: AppBar(
              actions: [EqualizerButton(equalizer: Equalizer())],
            ),
          ),
        };
        for (final MapEntry(:key, :value) in pages.entries) {
          await tester.pumpWidget(_app(state, value));
          await tester.pumpAndSettle();
          if (key == 'égaliseur') {
            await tester.tap(find.byTooltip(tr.equalizer));
            await tester.pumpAndSettle();
          }
          if (key == 'sources') {
            await tester.tap(find.text(tr.add));
            await tester.pumpAndSettle();
            expect(find.text(tr.addSource), findsOneWidget);
          }
          final error = tester.takeException();
          if (error != null) errors.add('$key : $error');
          await tester.pumpWidget(const SizedBox());
        }
        expect(errors, isEmpty);
        state.guide.close();
      });
    }
  }
}
