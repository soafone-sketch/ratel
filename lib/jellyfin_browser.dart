// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:flutter/material.dart';

import 'alphabet_bar.dart';
import 'jellyfin.dart';
import 'jellyfin_filter.dart';
import 'sparse_grid.dart';

/// Bibliothèque ou résultats de recherche Jellyfin, avec filtres et alphabet.
class JellyfinBrowser extends StatefulWidget {
  const JellyfinBrowser({
    super.key,
    required this.client,
    required this.itemBuilder,
    this.library,
    this.query = '',
  });

  final JellyfinClient client;

  /// null : recherche dans toutes les bibliothèques.
  final JellyfinItem? library;
  final String query;
  final Widget Function(JellyfinItem item, List<JellyfinItem> loaded)
      itemBuilder;

  @override
  State<JellyfinBrowser> createState() => _JellyfinBrowserState();
}

class _JellyfinBrowserState extends State<JellyfinBrowser> {
  final _grid = SparseGridController();
  final _letter = ValueNotifier<String?>(null);
  JellyfinFilter _filter = const JellyfinFilter();
  List<String> _genres = const [];
  List<int> _decades = const [];
  Timer? _timer;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _loadChoices();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _letter.dispose();
    super.dispose();
  }

  Future<void> _loadChoices() async {
    try {
      final (genres, years) = await widget.client.choices(widget.library);
      if (!mounted) return;
      setState(() {
        _genres = genres;
        _decades = {for (final y in years) y ~/ 10 * 10}.toList()
          ..sort((a, b) => b.compareTo(a));
      });
    } catch (_) {
      // Les autres filtres restent utilisables.
    }
  }

  void _setFilter(JellyfinFilter filter) {
    _letter.value = null;
    setState(() => _filter = filter);
  }

  /// Attend un instant : un glissement traverse plusieurs lettres.
  void _goTo(String letter) {
    _letter.value = letter;
    final request = ++_request;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 120), () async {
      try {
        final index = letter == '#'
            ? 0
            : await widget.client.countBefore(
                letter,
                library: widget.library,
                query: widget.query,
                filter: _filter,
              );
        if (!mounted || request != _request) return;
        _grid.jumpTo(index);
        // La fin de liste peut empêcher d'amener la lettre tout en haut.
        _letter.value = letter;
      } catch (_) {
        if (!mounted || request != _request) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Le serveur ne répond pas.')),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // L'alphabet n'a de sens que dans une liste triée par titre.
    final alphabet = widget.library != null &&
        widget.query.isEmpty &&
        _filter.sort == JellyfinSort.name;
    return Column(children: [
      _FilterBar(
        filter: _filter,
        genres: _genres,
        decades: _decades,
        searching: widget.library == null,
        music: widget.library?.collection == 'music',
        onChanged: _setFilter,
      ),
      Expanded(
        child: Row(children: [
          Expanded(
            child: SparseGrid<JellyfinItem>(
              key: ValueKey((widget.query, _filter)),
              controller: _grid,
              pageSize: JellyfinClient.pageSize,
              load: (offset) => widget.client.browse(
                library: widget.library,
                query: widget.query,
                filter: _filter,
                offset: offset,
              ),
              onFirstVisible: (item) =>
                  _letter.value = AlphabetBar.letterOf(item.sortName),
              itemBuilder: (_, item, loaded) =>
                  widget.itemBuilder(item, loaded),
            ),
          ),
          if (alphabet)
            ValueListenableBuilder(
              valueListenable: _letter,
              builder: (_, letter, __) =>
                  AlphabetBar(current: letter, onSelect: _goTo),
            ),
        ]),
      ),
    ]);
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filter,
    required this.genres,
    required this.decades,
    required this.searching,
    required this.music,
    required this.onChanged,
  });

  final JellyfinFilter filter;
  final List<String> genres;
  final List<int> decades;
  final bool searching;
  final bool music;
  final ValueChanged<JellyfinFilter> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Row(children: [
          if (searching)
            _MenuChip<JellyfinType>(
              name: 'Tous les types',
              value: filter.type,
              choices: {for (final t in JellyfinType.values) t: t.label},
              onSelected: (v) => onChanged(filter.copyWith(type: () => v)),
            ),
          if (genres.isNotEmpty)
            _MenuChip<String>(
              name: 'Tous les genres',
              value: filter.genre,
              choices: {for (final g in genres) g: g},
              onSelected: (v) => onChanged(filter.copyWith(genre: () => v)),
            ),
          if (decades.isNotEmpty)
            _MenuChip<int>(
              name: 'Toutes les années',
              value: filter.decade,
              choices: {for (final d in decades) d: '$d à ${d + 9}'},
              onSelected: (v) => onChanged(filter.copyWith(decade: () => v)),
            ),
          if (!music)
            _MenuChip<JellyfinStatus>(
              name: 'Vus et non vus',
              value: filter.status,
              choices: {for (final s in JellyfinStatus.values) s: s.label},
              onSelected: (v) => onChanged(filter.copyWith(status: () => v)),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('Favoris'),
              selected: filter.favorite,
              onSelected: (v) => onChanged(filter.copyWith(favorite: v)),
            ),
          ),
          _MenuChip<JellyfinSort>(
            name: 'Trier : ${filter.sort.label}',
            icon: Icons.sort,
            value: null,
            optional: false,
            choices: {for (final s in JellyfinSort.values) s: s.label},
            onSelected: (v) => onChanged(filter.copyWith(sort: v)),
          ),
          if (filter.isActive)
            TextButton.icon(
              onPressed: () => onChanged(JellyfinFilter(sort: filter.sort)),
              icon: const Icon(Icons.close, size: 18),
              label: const Text('Effacer les filtres'),
            ),
        ]),
      );
}

/// Pastille qui ouvre une liste de choix.
class _MenuChip<T extends Object> extends StatelessWidget {
  const _MenuChip({
    required this.name,
    required this.value,
    required this.choices,
    required this.onSelected,
    this.icon,
    this.optional = true,
  });

  /// Texte affiché sans choix, et premier élément du menu.
  final String name;
  final T? value;
  final Map<T, String> choices;
  final ValueChanged<T?> onSelected;
  final IconData? icon;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = value != null;
    final color = active ? colors.onPrimary : colors.onSurface;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: PopupMenuButton<VoidCallback>(
        tooltip: name,
        borderRadius: BorderRadius.circular(20),
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          if (optional)
            PopupMenuItem(value: () => onSelected(null), child: Text(name)),
          for (final MapEntry(:key, value: label) in choices.entries)
            PopupMenuItem(
              value: () => onSelected(key),
              child: Text(
                label,
                style: key == value ? TextStyle(color: colors.primary) : null,
              ),
            ),
        ],
        child: Chip(
          backgroundColor: active ? colors.primary : null,
          label: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
            ],
            Text(choices[value] ?? name, style: TextStyle(color: color)),
            Icon(Icons.arrow_drop_down, size: 18, color: color),
          ]),
        ),
      ),
    );
  }
}
