// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'gamepad_mapping.dart';
import 'themes.dart';

/// Réglages : action de chaque bouton de la manette.
class GamepadPage extends StatelessWidget {
  const GamepadPage({super.key, required this.mapping});

  final PadMapping mapping;

  Future<void> _edit(BuildContext context, PadInput input) async {
    final choice = await showDialog<({PadCommand? command})>(
      context: context,
      builder: (_) => _CommandDialog(input: input, current: mapping[input]),
    );
    if (choice != null) mapping.set(input, choice.command);
  }

  Future<void> _detect(BuildContext context) async {
    final input = await showDialog<PadInput>(
      context: context,
      builder: (_) => _DetectDialog(mapping: mapping),
    );
    if (input != null && context.mounted) await _edit(context, input);
  }

  @override
  Widget build(BuildContext context) => ThemedScaffold(
        appBar: AppBar(title: const Text('Manette')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: mapping,
            builder: (context, _) {
              final theme = Theme.of(context);
              final missing = mapping.missing;
              return LayoutBuilder(builder: (context, constraints) {
                final width = constraints.maxWidth - 32;
                final columns = max(1, width ~/ 340);
                final tile = (width - (columns - 1) * 12) / columns;
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Choisissez un bouton pour changer son action. Les '
                        'noms sont ceux d’une manette Xbox, suivis de ceux '
                        'd’une PlayStation.',
                      ),
                      const SizedBox(height: 12),
                      Wrap(spacing: 12, runSpacing: 8, children: [
                        FilledButton.icon(
                          autofocus: true,
                          onPressed: () => _detect(context),
                          icon: const Icon(Icons.sports_esports_outlined),
                          label: const Text('Détecter un bouton'),
                        ),
                        OutlinedButton(
                          onPressed:
                              mapping.changed == 0 ? null : mapping.reset,
                          child: const Text('Rétablir l’origine'),
                        ),
                      ]),
                      if (missing.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            'Plus aucun bouton pour : '
                            '${missing.map((c) => c.label).join(', ')}. '
                            'Il faudra la souris ou le clavier.',
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                      for (final group in PadGroup.values) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 24, bottom: 8),
                          child: Text(
                            group.label,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        Wrap(spacing: 12, runSpacing: 8, children: [
                          for (final input in PadInput.values)
                            if (input.group == group)
                              SizedBox(
                                width: tile,
                                child: _InputTile(
                                  input: input,
                                  command: mapping[input],
                                  onTap: () => _edit(context, input),
                                ),
                              ),
                        ]),
                      ],
                    ],
                  ),
                );
              });
            },
          ),
        ),
      );
}

class _InputTile extends StatelessWidget {
  const _InputTile({
    required this.input,
    required this.command,
    required this.onTap,
  });

  final PadInput input;
  final PadCommand? command;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final changed = command != input.standard;
    return Material(
      color: colors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            SizedBox(
              width: 124,
              height: 38,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    input.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (input.playStation != null)
                    Text(
                      input.playStation!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                command?.label ?? 'Aucune action',
                style: TextStyle(
                  color: changed
                      ? colors.primary
                      : command == null
                          ? colors.onSurfaceVariant
                          : null,
                ),
              ),
            ),
            Icon(Icons.edit_outlined, size: 18, color: colors.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

class _CommandDialog extends StatelessWidget {
  const _CommandDialog({required this.input, required this.current});

  final PadInput input;
  final PadCommand? current;

  @override
  Widget build(BuildContext context) => SimpleDialog(
        title: Text(input.fullName),
        children: [
          for (final command in <PadCommand?>[null, ...PadCommand.values])
            ListTile(
              autofocus: command == current,
              selected: command == current,
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              title: Text(command?.label ?? 'Aucune action'),
              subtitle: command == input.standard
                  ? const Text('Action d’origine')
                  : null,
              trailing: command == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop((command: command)),
            ),
        ],
      );
}

/// Attend un appui sur la manette et renvoie le bouton.
class _DetectDialog extends StatefulWidget {
  const _DetectDialog({required this.mapping});

  final PadMapping mapping;

  @override
  State<_DetectDialog> createState() => _DetectDialogState();
}

class _DetectDialogState extends State<_DetectDialog> {
  static const _delay = 10;

  /// Tous les boutons sont écoutés : sans délai, on resterait bloqué ici.
  late final Timer _timer;
  int _left = _delay;

  @override
  void initState() {
    super.initState();
    widget.mapping.capture = (input) => _close(input);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_left == 1) return _close(null);
      setState(() => _left--);
    });
  }

  void _close(PadInput? input) {
    _timer.cancel();
    widget.mapping.capture = null;
    if (mounted) Navigator.of(context).pop(input);
  }

  @override
  void dispose() {
    _timer.cancel();
    widget.mapping.capture = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        icon: const Icon(Icons.sports_esports_outlined, size: 40),
        title: const Text('Appuyez sur un bouton'),
        content: Text(
          'Appuyez sur le bouton de la manette à modifier.\n'
          'Fermeture dans $_left s.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => _close(null),
            child: const Text('Annuler'),
          ),
        ],
      );
}
