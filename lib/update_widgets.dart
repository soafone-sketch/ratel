// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'updater.dart';

Future<void> _showNotes(BuildContext context, Release release) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('RATEL ${release.version}'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Text(release.notes.isEmpty
                ? 'Pas de description pour cette version.'
                : release.notes),
          ),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );

/// Annonce une nouvelle version au bas de l'écran.
class UpdateBar extends StatelessWidget {
  const UpdateBar({super.key, required this.updater});

  final Updater updater;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: updater,
        builder: (context, _) {
          final release = updater.release;
          if (release == null || updater.dismissed) {
            return const SizedBox.shrink();
          }
          final theme = Theme.of(context);
          final colors = theme.colorScheme;
          final busy = updater.step == UpdateStep.downloading ||
              updater.step == UpdateStep.installing;
          final text = switch (updater.step) {
            UpdateStep.downloading =>
              'Téléchargement de RATEL ${release.version} : '
                  '${(updater.progress * 100).floor()} %',
            UpdateStep.installing => Platform.isAndroid
                ? 'Confirmez l’installation. RATEL se fermera : rouvrez-le '
                    'ensuite.'
                : 'Installation : RATEL va redémarrer.',
            _ => updater.message ?? 'RATEL ${release.version} est disponible',
          };
          return Material(
            color: Color.alphaBlend(
              colors.primary.withValues(alpha: 0.12),
              colors.surface,
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (busy)
                LinearProgressIndicator(
                  value: updater.step == UpdateStep.downloading
                      ? updater.progress
                      : null,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 4,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.system_update_alt, color: colors.primary),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(text, style: theme.textTheme.bodyLarge),
                          ),
                          const SizedBox(width: 12),
                        ]),
                      ),
                      if (!busy)
                        Wrap(alignment: WrapAlignment.end, spacing: 4, children: [
                          TextButton(
                            onPressed: () => _showNotes(context, release),
                            child: const Text('Nouveautés'),
                          ),
                          FilledButton(
                            onPressed: updater.update,
                            child: Text(updater.message == null
                                ? 'Mettre à jour'
                                : 'Réessayer'),
                          ),
                          IconButton(
                            tooltip: 'Plus tard',
                            onPressed: updater.dismiss,
                            icon: const Icon(Icons.close),
                          ),
                        ]),
                    ],
                  ),
                ),
              ),
            ]),
          );
        },
      );
}

/// Partie « Mises à jour » des réglages.
class UpdateSettings extends StatelessWidget {
  const UpdateSettings({super.key, required this.state, required this.updater});

  final AppState state;
  final Updater updater;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([updater, state]),
        builder: (context, _) {
          final release = updater.release;
          final checking = updater.step == UpdateStep.checking;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Version installée : ${updater.current}. Vos comptes, serveurs '
                'et favoris sont conservés à chaque mise à jour.',
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Vérifier au démarrage'),
                value: state.checkUpdates,
                onChanged: state.setCheckUpdates,
              ),
              if (release == null)
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: checking ? null : updater.check,
                      child: Text(
                        checking ? 'Vérification…' : 'Vérifier maintenant',
                      ),
                    ),
                    if (updater.message != null) Text(updater.message!),
                  ],
                ),
            ],
          );
        },
      );
}
