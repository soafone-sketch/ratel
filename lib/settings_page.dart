// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'gamepad.dart';
import 'gamepad_page.dart';
import 'themes.dart';
import 'update_widgets.dart';
import 'updater.dart';

void openSettings(BuildContext context, AppState state, Updater updater) {
  Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
    builder: (_) => SettingsPage(state: state, updater: updater),
  ));
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.state, required this.updater});

  final AppState state;
  final Updater updater;

  @override
  Widget build(BuildContext context) => ThemedScaffold(
        appBar: AppBar(title: const Text('Réglages')),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: state.appearance,
                builder: (context, appearance, _) => ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const _Heading('Apparence'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (mode, label, icon) in const [
                          (ThemeMode.dark, 'Sombre', Icons.dark_mode_outlined),
                          (ThemeMode.light, 'Clair', Icons.light_mode_outlined),
                          (
                            ThemeMode.system,
                            'Automatique',
                            Icons.brightness_auto_outlined,
                          ),
                        ])
                          ChoiceChip(
                            avatar: Icon(
                              icon,
                              size: 18,
                              color: appearance.mode == mode
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : null,
                            ),
                            showCheckmark: false,
                            label: Text(label),
                            selected: appearance.mode == mode,
                            onSelected: (_) => state.setAppearance(mode: mode),
                          ),
                      ],
                    ),
                    if (!appearance.theme.hasLight)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Le thème ${appearance.theme.label} est toujours sombre.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    const SizedBox(height: 16),
                    GridView.extent(
                      maxCrossAxisExtent: 280,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.35,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        for (final theme in AppTheme.values)
                          _Preview(
                            theme: theme,
                            selected: theme == appearance.theme,
                            onTap: () => state.setAppearance(theme: theme),
                          ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    // Sur Android, le système gère lui-même la manette.
                    if (isDesktop) ...[
                      const _Heading('Manette'),
                      _GamepadTile(state: state),
                      const SizedBox(height: 28),
                    ],
                    const _Heading('Mises à jour'),
                    UpdateSettings(state: state, updater: updater),
                  ],
                ),
              ),
            ),
            UpdateBar(updater: updater),
          ]),
        ),
      );
}

class _GamepadTile extends StatelessWidget {
  const _GamepadTile({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state.gamepad,
        builder: (context, _) => Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: const Icon(Icons.sports_esports_outlined),
            title: const Text('Attribution des boutons'),
            subtitle: Text(switch (state.gamepad.changed) {
              0 => 'Configuration d’origine',
              1 => '1 bouton modifié',
              final n => '$n boutons modifiés',
            }),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => GamepadPage(mapping: state.gamepad),
            )),
          ),
        ),
      );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(
          header: true,
          child: Text(text, style: Theme.of(context).textTheme.titleLarge),
        ),
      );
}

/// Aperçu dessiné avec le thème lui-même.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  final AppTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final outer = Theme.of(context).colorScheme;
    final data = theme.data(Theme.of(context).brightness);
    final colors = data.colorScheme;
    Widget block(Color color) => Expanded(
          child: Container(
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(theme.radius / 2),
            ),
          ),
        );
    return Semantics(
      selected: selected,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(theme.radius + 3),
          border: Border.all(
            color: selected ? outer.primary : outer.outlineVariant,
            width: selected ? 3 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: data,
          child: ThemeBackground(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                autofocus: selected,
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(
                            theme.label,
                            style: data.textTheme.titleLarge?.copyWith(
                              color: theme.glow
                                  ? colors.primary
                                  : colors.onSurface,
                              fontSize: 20,
                              letterSpacing: theme.glow ? 2 : null,
                            ),
                          ),
                        ),
                        if (selected)
                          Icon(Icons.check_circle, color: colors.primary),
                      ]),
                      const Spacer(),
                      SizedBox(
                        height: 44,
                        child: Row(children: [
                          block(colors.primary),
                          block(colors.tertiary),
                          block(colors.surfaceContainerHighest),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
