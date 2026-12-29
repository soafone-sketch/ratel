// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ratel/app_state.dart';
import 'package:ratel/theme_page.dart';
import 'package:ratel/themes.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('Textes lisibles dans tous les thèmes', () {
    for (final theme in AppTheme.values) {
      for (final brightness in Brightness.values) {
        final colors = theme.data(brightness).colorScheme;
        final name = '${theme.label} ${brightness.name}';
        for (final surface in [
          colors.surface,
          colors.surfaceContainerLow,
          colors.surfaceContainerLowest,
        ]) {
          final solid = Color.alphaBlend(surface, colors.surface);
          expect(_contrast(colors.onSurface, solid), greaterThan(7),
              reason: name);
          expect(_contrast(colors.onSurfaceVariant, solid), greaterThan(4.5),
              reason: name);
          expect(_contrast(colors.primary, solid), greaterThan(3),
              reason: name);
        }
        expect(_contrast(colors.onPrimary, colors.primary), greaterThan(4.5),
            reason: name);
      }
    }
  });

  testWidgets('Choix du thème appliqué et conservé', (tester) async {
    final directory = Directory.systemTemp.createTempSync('ratel');
    addTearDown(() => directory.deleteSync(recursive: true));
    final state = AppState(directory);
    await tester.pumpWidget(ValueListenableBuilder(
      valueListenable: state.appearance,
      builder: (_, appearance, child) => MaterialApp(
        theme: appearance.theme.data(Brightness.light),
        darkTheme: appearance.theme.data(Brightness.dark),
        themeMode: appearance.mode,
        home: child,
      ),
      child: ThemePage(state: state),
    ));
    await tester.tap(find.text('Tron'));
    await tester.pumpAndSettle();
    expect(state.appearance.value.theme, AppTheme.tron);
    expect(find.textContaining('toujours sombre'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(seconds: 1));
    final restored = await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final next = AppState(directory);
      await next.init();
      return next;
    });
    expect(restored!.appearance.value.theme, AppTheme.tron);
  });
}
