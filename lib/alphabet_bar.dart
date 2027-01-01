// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/material.dart';

import 'l10n.dart';

/// Lettres empilées au bord droit. Un appui ou un glissement choisit la lettre.
class AlphabetBar extends StatefulWidget {
  const AlphabetBar({super.key, required this.current, required this.onSelect});

  static const letters = [
    '#', 'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', //
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  ];

  /// Lettre sous laquelle ranger un titre.
  static String letterOf(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return '#';
    final first = trimmed[0].toUpperCase();
    return letters.contains(first) ? first : '#';
  }

  final String? current;
  final ValueChanged<String> onSelect;

  @override
  State<AlphabetBar> createState() => _AlphabetBarState();
}

class _AlphabetBarState extends State<AlphabetBar> {
  static const _letters = AlphabetBar.letters;

  /// Lettre sous le doigt pendant un glissement.
  String? _dragged;

  void _drag(double y, double height) {
    final index =
        (y / height * _letters.length).floor().clamp(0, _letters.length - 1);
    final letter = _letters[index];
    if (letter == _dragged) return;
    setState(() => _dragged = letter);
    widget.onSelect(letter);
  }

  void _endDrag() {
    if (mounted && _dragged != null) setState(() => _dragged = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SizedBox(
      width: 34,
      child: LayoutBuilder(builder: (context, constraints) {
        final height = constraints.maxHeight;
        // Écran bas : une lettre sur deux ou trois, mais le glissement les
        // atteint toutes.
        final step = (_letters.length * 14 / height).ceil().clamp(1, 9);
        final dragged = _dragged;
        return Stack(clipBehavior: Clip.none, children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (d) => _drag(d.localPosition.dy, height),
            onVerticalDragUpdate: (d) => _drag(d.localPosition.dy, height),
            onVerticalDragEnd: (_) => _endDrag(),
            onVerticalDragCancel: _endDrag,
            child: Column(children: [
              for (var i = 0; i < _letters.length; i += step)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: tr.goToLetter(_letters[i]),
                    excludeSemantics: true,
                    child: InkResponse(
                      radius: 18,
                      onTap: () => widget.onSelect(_letters[i]),
                      child: Center(
                        child: FittedBox(
                          child: Text(
                            _letters[i],
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: _letters[i] == widget.current
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          if (dragged != null)
            PositionedDirectional(
              end: 44,
              top: (_letters.indexOf(dragged) / _letters.length * height - 16)
                  .clamp(0.0, height > 60 ? height - 60 : 0.0),
              child: IgnorePointer(
                child: CircleAvatar(
                  radius: 28,
                  backgroundColor: colors.primary,
                  child: Text(
                    dragged,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(color: colors.onPrimary),
                  ),
                ),
              ),
            ),
        ]);
      }),
    );
  }
}
