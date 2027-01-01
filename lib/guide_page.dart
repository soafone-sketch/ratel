// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'gamepad.dart';
import 'guide.dart';
import 'home_page.dart' show ChannelLogo;
import 'models.dart';
import 'themes.dart';

String _hour(int seconds) {
  final d = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  return '${'${d.hour}'.padLeft(2, '0')}:${'${d.minute}'.padLeft(2, '0')}';
}

String _day(int seconds, int now) {
  DateTime midnight(int s) {
    final d = DateTime.fromMillisecondsSinceEpoch(s * 1000);
    return DateTime.utc(d.year, d.month, d.day);
  }

  final day = midnight(seconds);
  return switch (day.difference(midnight(now)).inDays) {
    0 => 'Aujourd’hui',
    1 => 'Demain',
    _ => '${'${day.day}'.padLeft(2, '0')}/${'${day.month}'.padLeft(2, '0')}',
  };
}

/// Programme en cours sous le nom d'une chaîne, avec son avancement.
/// null si le guide ne le connaît pas.
Widget? currentProgramme(Guide? guide, Channel channel) {
  final programme = guide?.current(channel);
  if (guide == null || programme == null) return null;
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '${_hour(programme.start)}  ${programme.title}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      const SizedBox(height: 3),
      ExcludeSemantics(
        child: LinearProgressIndicator(
          value: programme.progress(guide.now),
          minHeight: 3,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    ],
  );
}

/// Grille des programmes : une ligne par chaîne, le temps de gauche à droite.
class GuidePage extends StatefulWidget {
  const GuidePage({
    super.key,
    required this.state,
    required this.isPlaying,
    required this.onOpen,
  });

  final AppState state;
  final bool Function(Channel channel) isPlaying;

  /// [channels] est la liste affichée, nommée [label].
  final void Function(Channel channel, List<Channel> channels, String label)
      onOpen;

  @override
  State<GuidePage> createState() => _GuidePageState();
}

/// Choix de la liste : favoris, toutes les chaînes ou un groupe.
typedef _Filter = ({bool favorites, String? group});

class _GuidePageState extends State<GuidePage> {
  static const _minute = 5.0;
  static const _hours = 24;
  static const _header = 36.0;
  static const _rowHeight = 64.0;
  static const _width = _hours * 60 * _minute;
  static const _Filter _all = (favorites: false, group: null);
  static const _Filter _favorites = (favorites: true, group: null);

  late final _time = ScrollController(initialScrollOffset: _nowOffset);
  final _vertical = ScrollController();

  /// Début de la grille, à l'heure ou la demi-heure pile.
  late int _start = _halfHour();

  late _Filter _filter;

  AppState get state => widget.state;
  Guide get guide => state.guide;

  @override
  void initState() {
    super.initState();
    _filter = _live.any(state.isFavorite) ? _favorites : _all;
    guide.addListener(_follow);
  }

  @override
  void dispose() {
    guide.removeListener(_follow);
    _time.dispose();
    _vertical.dispose();
    super.dispose();
  }

  int _halfHour() => guide.now - guide.now % 1800;

  /// Garde un peu de ce qui vient de passer à gauche.
  double get _nowOffset => max(0, (guide.now - _start) / 60 - 10) * _minute;

  /// La page peut rester ouverte des heures : la grille avance avec le temps.
  void _follow() {
    if (guide.now - _start < 2 * 3600) return;
    final shift = (_halfHour() - _start) / 60 * _minute;
    setState(() => _start = _halfHour());
    if (_time.hasClients) _time.jumpTo(max(0, _time.offset - shift));
  }

  List<Channel> get _live => [
        for (final c in state.playlist?.channels ?? const <Channel>[])
          if (c.kind == MediaKind.live) c,
      ];

  void _moveTo(double offset) {
    if (!_time.hasClients) return;
    unawaited(_time.animateTo(
      offset.clamp(0.0, _time.position.maxScrollExtent),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    ));
  }

  /// Flèches et manette : faux au bord, pour rejoindre le reste de l'écran.
  bool _shift(int direction) {
    if (!_time.hasClients || direction < 0 && _time.offset <= 0) return false;
    _moveTo(_time.offset + direction * 30 * _minute);
    return true;
  }

  void _open(Channel channel, List<Channel> channels) =>
      widget.onOpen(channel, channels, _label(_filter));

  Future<void> _details(
    Channel channel,
    Programme programme,
    List<Channel> channels,
  ) async {
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(programme.title),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${channel.title} · ${_day(programme.start, guide.now)}, '
                  '${_hour(programme.start)} – ${_hour(programme.stop)}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                if (programme.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(programme.description),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Fermer'),
          ),
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ouvrir la chaîne'),
          ),
        ],
      ),
    );
    if (open == true && mounted) _open(channel, channels);
  }

  static String _label(_Filter filter) => filter.favorites
      ? 'Favoris'
      : filter.group ?? 'Toutes les chaînes';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([state, guide]),
        builder: (context, _) {
          final live = _live;
          final groups = {
            for (final c in live)
              if (c.group.isNotEmpty) c.group,
          };
          final filter =
              _filter.group == null || groups.contains(_filter.group)
                  ? _filter
                  : _all;
          final channels = [
            for (final c in live)
              if (filter.favorites
                  ? state.isFavorite(c)
                  : filter.group == null || c.group == filter.group)
                c,
          ];
          return ThemedScaffold(
            appBar: AppBar(
              title: const Text('Programme'),
              actions: [
                IconButton(
                  tooltip: 'Actualiser le guide',
                  onPressed: guide.loading ? null : guide.refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            body: SafeArea(
              child: Column(children: [
                if (guide.loading) const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(children: [
                    Expanded(
                      child: DropdownButton<_Filter>(
                        isExpanded: true,
                        value: filter,
                        items: [
                          for (final f in <_Filter>[
                            _favorites,
                            _all,
                            for (final g in groups) (favorites: false, group: g),
                          ])
                            DropdownMenuItem(
                              value: f,
                              child: Text(
                                _label(f),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => setState(() => _filter = value!),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Plus tôt',
                      onPressed: () => _shift(-2),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    TextButton(
                      onPressed: () => _moveTo(_nowOffset),
                      child: const Text('Maintenant'),
                    ),
                    IconButton(
                      tooltip: 'Plus tard',
                      onPressed: () => _shift(2),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ]),
                ),
                if (guide.error != null || guide.loading)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                    child: Text(guide.error ??
                        'Téléchargement du guide : cela peut prendre une '
                            'minute.'),
                  ),
                Expanded(
                  child: channels.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              filter.favorites
                                  ? 'Aucune chaîne en favori. Touchez l’étoile '
                                      'd’une chaîne pour la voir ici.'
                                  : 'Aucune chaîne en direct.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : _grid(channels),
                ),
              ]),
            ),
          );
        },
      );

  Widget _grid(List<Channel> channels) => LayoutBuilder(
        builder: (context, constraints) {
          final view = constraints.maxWidth;
          final label = view < 700 ? 112.0 : 220.0;
          final total = label + _width;
          return Scrollbar(
            controller: _vertical,
            notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
            child: ScrollConfiguration(
              // La souris peut aussi faire glisser la grille.
              behavior: ScrollConfiguration.of(context).copyWith(
                scrollbars: false,
                dragDevices: PointerDeviceKind.values.toSet(),
              ),
              child: SingleChildScrollView(
                controller: _time,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: total,
                  child: Column(children: [
                    SizedBox(
                      height: _header,
                      width: total,
                      child: _Hours(
                        time: _time,
                        start: _start,
                        now: guide.now,
                        minute: _minute,
                        label: label,
                        view: view,
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        controller: _vertical,
                        itemExtent: _rowHeight,
                        itemCount: channels.length,
                        itemBuilder: (context, index) {
                          final channel = channels[index];
                          return _Row(
                            channel: channel,
                            programmes: guide.of(channel),
                            loading: guide.loading,
                            time: _time,
                            start: _start,
                            now: guide.now,
                            minute: _minute,
                            label: label,
                            view: view,
                            playing: widget.isPlaying(channel),
                            autofocus: index == 0,
                            onShift: _shift,
                            onOpen: () => _open(channel, channels),
                            onDetails: (p) => _details(channel, p, channels),
                          );
                        },
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

double _offset(ScrollController time) => time.hasClients
    ? time.offset.clamp(0.0, double.infinity)
    : time.initialScrollOffset;

/// Heures en haut de la grille. Le jour reste affiché à gauche.
class _Hours extends StatelessWidget {
  const _Hours({
    required this.time,
    required this.start,
    required this.now,
    required this.minute,
    required this.label,
    required this.view,
  });

  final ScrollController time;
  final int start, now;
  final double minute, label, view;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge;
    return ListenableBuilder(
      listenable: time,
      builder: (context, _) {
        final offset = _offset(time);
        final step = 30 * minute;
        final first = offset ~/ step;
        return Stack(children: [
          for (var i = first; i <= first + view ~/ step + 1; i++)
            Positioned(
              left: label + i * step,
              top: 0,
              bottom: 0,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(_hour(start + i * 1800), style: style),
              ),
            ),
          // Repère de l'heure, prolongé par la teinte des programmes en cours.
          Positioned(
            left: label + (now - start) / 60 * minute - 1,
            top: _GuidePageState._header - 12,
            bottom: 0,
            width: 3,
            child: ColoredBox(color: Theme.of(context).colorScheme.primary),
          ),
          Positioned(
            left: offset,
            top: 0,
            bottom: 0,
            width: label,
            child: ColoredBox(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    _day(start + (offset / minute * 60).round(), now),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

/// Chaîne, fixe à gauche, et ses programmes qui défilent.
class _Row extends StatelessWidget {
  const _Row({
    required this.channel,
    required this.programmes,
    required this.loading,
    required this.time,
    required this.start,
    required this.now,
    required this.minute,
    required this.label,
    required this.view,
    required this.playing,
    required this.autofocus,
    required this.onShift,
    required this.onOpen,
    required this.onDetails,
  });

  final Channel channel;
  final List<Programme> programmes;
  final bool loading;
  final ScrollController time;
  final int start, now;
  final double minute, label, view;
  final bool playing, autofocus;
  final bool Function(int direction) onShift;
  final VoidCallback onOpen;
  final ValueChanged<Programme> onDetails;

  double _x(int seconds) => label + (seconds - start) / 60 * minute;

  @override
  Widget build(BuildContext context) {
    return PadHandler(
      onCommand: (command) => switch (command) {
        PadCommand.left => onShift(-1),
        PadCommand.right => onShift(1),
        _ => false,
      },
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, event) {
          if (event is KeyUpEvent) return KeyEventResult.ignored;
          final direction = switch (event.logicalKey) {
            LogicalKeyboardKey.arrowLeft => -1,
            LogicalKeyboardKey.arrowRight => 1,
            _ => 0,
          };
          return direction != 0 && onShift(direction)
              ? KeyEventResult.handled
              : KeyEventResult.ignored;
        },
        child: ListenableBuilder(
          listenable: time,
          builder: (context, child) {
            final offset = _offset(time);
            final left = offset + label, right = offset + view;
            final colors = Theme.of(context).colorScheme;
            return Stack(children: [
              if (programmes.isEmpty)
                Positioned(
                  left: left + 12,
                  top: 0,
                  bottom: 0,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      loading ? 'Chargement…' : 'Programme inconnu',
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ),
                ),
              for (final p in programmes)
                if (_x(p.stop) > left && _x(p.start) < right)
                  Positioned(
                    left: max(_x(p.start), label),
                    width: _x(p.stop) - max(_x(p.start), label),
                    top: 3,
                    bottom: 3,
                    child: _Block(
                      programme: p,
                      now: now,
                      // Le titre reste visible quand le début est caché.
                      hidden: max(0, left - max(_x(p.start), label)),
                      elapsed: ((_x(now) - max(_x(p.start), label)) /
                              (_x(p.stop) - max(_x(p.start), label)))
                          .clamp(0.0, 1.0),
                      onTap: p.start <= now && p.stop > now
                          ? onOpen
                          : () => onDetails(p),
                      onLongPress: () => onDetails(p),
                    ),
                  ),
              Positioned(
                left: offset,
                top: 0,
                bottom: 0,
                width: label,
                child: child!,
              ),
            ]);
          },
          child: _ChannelCell(
            channel: channel,
            playing: playing,
            autofocus: autofocus,
            narrow: label < 200,
            onTap: onOpen,
          ),
        ),
      ),
    );
  }
}

class _ChannelCell extends StatelessWidget {
  const _ChannelCell({
    required this.channel,
    required this.playing,
    required this.autofocus,
    required this.narrow,
    required this.onTap,
  });

  final Channel channel;
  final bool playing, autofocus, narrow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final name = Text(
      channel.title,
      maxLines: narrow && channel.logo.isNotEmpty ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: narrow ? 13 : 15,
        height: 1.2,
        color: playing ? colors.primary : null,
      ),
    );
    return Material(
      color: colors.surfaceContainerHigh,
      child: InkWell(
        autofocus: autofocus,
        onTap: onTap,
        focusColor: colors.primary.withValues(alpha: 0.35),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: narrow ? 8 : 12),
          child: narrow
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (channel.logo.isNotEmpty)
                      Flexible(child: ChannelLogo(channel: channel)),
                    name,
                  ],
                )
              : Row(children: [
                  ChannelLogo(channel: channel),
                  const SizedBox(width: 12),
                  Expanded(child: name),
                ]),
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.programme,
    required this.now,
    required this.hidden,
    required this.elapsed,
    required this.onTap,
    required this.onLongPress,
  });

  final Programme programme;
  final int now;
  final double hidden;

  /// Part du bloc située avant maintenant, de 0 à 1.
  final double elapsed;
  final VoidCallback onTap, onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final current = programme.start <= now && programme.stop > now;
    return Padding(
      padding: const EdgeInsets.only(right: 3),
      child: Material(
        color: current
            ? colors.primaryContainer
            : colors.surfaceContainerHighest.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          // La partie déjà diffusée est plus foncée.
          decoration: BoxDecoration(
            gradient: current
                ? LinearGradient(
                    colors: [
                      colors.primary.withValues(alpha: 0.28),
                      colors.primary.withValues(alpha: 0.28),
                      Colors.transparent,
                      Colors.transparent,
                    ],
                    stops: [0, elapsed, elapsed, 1],
                  )
                : null,
          ),
          child: InkWell(
            // Télécommande : seule la chaîne se sélectionne.
            canRequestFocus: false,
            onTap: onTap,
            onLongPress: onLongPress,
            onSecondaryTap: onLongPress,
            child: Padding(
              padding: EdgeInsets.only(left: 8 + hidden, right: 4),
              // Trop étroit, le texte est coupé au lieu de déborder.
              child: ClipRect(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      programme.title,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: current ? FontWeight.w700 : null,
                      ),
                    ),
                    Text(
                      '${_hour(programme.start)} – ${_hour(programme.stop)}',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
        ),
        ),
      ),
    );
  }
}
