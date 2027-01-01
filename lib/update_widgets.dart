// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:io';

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'l10n.dart';
import 'updater.dart';

Future<void> _showNotes(BuildContext context, Release release) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('RATEL ${release.version}'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child:
                Text(release.notes.isEmpty ? tr.noReleaseNotes : release.notes),
          ),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(),
            child: Text(tr.close),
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
            UpdateStep.downloading => tr.downloadingUpdate(
                (updater.progress * 100).floor(), release.version),
            UpdateStep.installing =>
              Platform.isAndroid ? tr.installingAndroid : tr.installingDesktop,
            _ => updater.message ?? tr.updateAvailable(release.version),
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
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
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
                        Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 4,
                            children: [
                              TextButton(
                                onPressed: () => _showNotes(context, release),
                                child: Text(tr.whatsNew),
                              ),
                              FilledButton(
                                onPressed: updater.update,
                                child: Text(updater.message == null
                                    ? tr.updateNow
                                    : tr.retry),
                              ),
                              IconButton(
                                tooltip: tr.updateLater,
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
                tr.installedVersion(updater.current),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr.checkAtStartup),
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
                        checking ? tr.checking : tr.checkNow,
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
