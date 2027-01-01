// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'l10n.dart';
import 'media_widgets.dart';

/// Permet d'aller directement à un élément de la grille.
class SparseGridController {
  _SparseGridState<Object?>? _state;

  void jumpTo(int index) => _state?._jumpTo(index);
}

/// Grille dont le nombre d'éléments est connu : seules les pages affichées
/// sont chargées, ce qui permet de sauter n'importe où.
class SparseGrid<T extends Object?> extends StatefulWidget {
  const SparseGrid({
    super.key,
    required this.load,
    required this.pageSize,
    required this.itemBuilder,
    this.controller,
    this.onFirstVisible,
    this.aspectRatio = 0.6,
  });

  /// Renvoie une page et le nombre total d'éléments.
  final Future<(List<T>, int)> Function(int offset) load;
  final int pageSize;
  final double aspectRatio;
  final SparseGridController? controller;

  /// Appelé au défilement, si le premier élément visible est chargé.
  final ValueChanged<T>? onFirstVisible;
  final Widget Function(BuildContext context, T item, List<T> loaded)
      itemBuilder;

  @override
  State<SparseGrid<T>> createState() => _SparseGridState<T>();
}

class _SparseGridState<T extends Object?> extends State<SparseGrid<T>> {
  static const _padding = 8.0;
  static const _maxWidth = 180.0;

  final _scroll = ScrollController();
  final _items = <int, T>{};
  final _loading = <int>{};
  int? _total;
  String? _error;
  Timer? _timer;
  int _columns = 1;
  double _rowHeight = 1;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _scroll.addListener(_onScroll);
    _load(0);
  }

  @override
  void didUpdateWidget(SparseGrid<T> old) {
    super.didUpdateWidget(old);
    widget.controller?._state = this;
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load(int page) async {
    if (!_loading.add(page)) return;
    try {
      final (items, total) = await widget.load(page * widget.pageSize);
      if (!mounted) return;
      setState(() {
        _total = total;
        for (var i = 0; i < items.length; i++) {
          _items[page * widget.pageSize + i] = items[i];
        }
      });
    } catch (e) {
      if (!mounted) return;
      _loading.remove(page);
      setState(() => _error = describeError(e));
    }
  }

  int get _firstVisible {
    if (!_scroll.hasClients) return 0;
    return max(0, ((_scroll.offset - _padding) / _rowHeight).round()) *
        _columns;
  }

  void _onScroll() {
    _schedule();
    final item = _items[_firstVisible];
    if (item != null) widget.onFirstVisible?.call(item);
  }

  /// Attend que le défilement se calme : les pages traversées à toute vitesse
  /// ne sont pas demandées.
  void _schedule() {
    if (_timer?.isActive ?? false) return;
    _timer = Timer(const Duration(milliseconds: 90), _loadVisible);
  }

  void _loadVisible() {
    final total = _total;
    if (!mounted || total == null || total == 0 || _error != null) return;
    if (!_scroll.hasClients) return;
    final view = _scroll.position.viewportDimension;
    final first = _firstVisible;
    // Un écran d'avance, pour que la télécommande ne bute pas sur du vide.
    final last = min(
      total - 1,
      first + ((2 * view / _rowHeight).ceil() + 1) * _columns,
    );
    for (var p = first ~/ widget.pageSize; p <= last ~/ widget.pageSize; p++) {
      _load(p);
    }
  }

  void _jumpTo(int index) {
    if (!_scroll.hasClients) return;
    final target = _padding + (index ~/ _columns) * _rowHeight;
    _scroll.jumpTo(target.clamp(0, _scroll.position.maxScrollExtent));
  }

  void _retry() {
    setState(() => _error = null);
    if (_total == null) {
      _load(0);
    } else {
      _loadVisible();
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _total;
    if (total == null) {
      if (_error != null) return ErrorRetry(message: _error!, onRetry: _retry);
      return const Center(child: CircularProgressIndicator());
    }
    if (total == 0) return Center(child: Text(tr.noResults));
    return Column(children: [
      Expanded(
        child: LayoutBuilder(builder: (context, constraints) {
          final width = constraints.maxWidth - 2 * _padding;
          _columns = max(1, (width / _maxWidth).ceil());
          _rowHeight = width / _columns / widget.aspectRatio;
          return GridView.builder(
            controller: _scroll,
            padding: const EdgeInsets.all(_padding),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: _columns,
              childAspectRatio: widget.aspectRatio,
            ),
            itemCount: total,
            itemBuilder: (context, index) {
              final item = _items[index];
              if (item == null) {
                _schedule();
                return const Card(
                  margin: EdgeInsets.all(6),
                  child: SizedBox.expand(),
                );
              }
              return widget.itemBuilder(context, item, _loaded());
            },
          );
        }),
      ),
      if (_error != null)
        ListTile(
          title: Text(_error!),
          trailing: TextButton(
            onPressed: _retry,
            child: Text(tr.retry),
          ),
        ),
    ]);
  }

  List<T>? _sorted;
  int _sortedLength = -1;

  /// Éléments chargés, dans l'ordre de la grille.
  List<T> _loaded() {
    if (_sortedLength != _items.length) {
      final keys = _items.keys.toList()..sort();
      _sorted = [for (final k in keys) _items[k] as T];
      _sortedLength = _items.length;
    }
    return _sorted!;
  }
}
