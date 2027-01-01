// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'equalizer_panel.dart';
import 'gamepad.dart';
import 'l10n.dart';
import 'media_widgets.dart';
import 'navidrome.dart';
import 'navidrome_page.dart' show formatDuration;
import 'player_service.dart';
import 'playlist_dialogs.dart';
import 'themes.dart';
import 'visualizer.dart';
import 'volume.dart';

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.player, this.size});

  final PlayerService player;
  final double? size;

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
        stream: player.player.stream.playing,
        initialData: player.player.state.playing,
        builder: (_, snapshot) {
          final playing = snapshot.data ?? false;
          return IconButton(
            iconSize: size,
            tooltip: playing ? tr.pause : tr.play,
            onPressed: player.player.playOrPause,
            icon: Icon(playing ? Icons.pause : Icons.play_arrow),
          );
        },
      );
}

/// Barre affichée dans tous les services tant que de la musique est lancée.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.player});

  final PlayerService player;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: player,
        builder: (context, _) {
          final song = player.current;
          if (song == null || !song.isMusic) return const SizedBox.shrink();
          final client = song.reporter;
          final wide = MediaQuery.sizeOf(context).width >= 700;
          return Material(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(
                  RatelStyle.of(context).theme.radius / 2,
                ),
                child: SizedBox.square(
                  dimension: 44,
                  child: Cover(url: song.logo, icon: Icons.music_note),
                ),
              ),
              title: Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                player.error ?? song.group,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (wide) EqualizerButton(equalizer: player.equalizer),
                if (isDesktop && wide) VolumeControl(player: player),
                if (wide && client is NavidromeClient)
                  StarButton(client: client, id: song.mediaId),
                LeftToRight(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _PlayButton(player: player),
                    IconButton(
                      tooltip: tr.next,
                      onPressed: () => player.step(1),
                      icon: const Icon(Icons.skip_next),
                    ),
                  ]),
                ),
                IconButton(
                  tooltip: tr.stop,
                  onPressed: player.stop,
                  icon: const Icon(Icons.close),
                ),
              ]),
              onTap: () => Navigator.of(context, rootNavigator: true)
                  .push(MaterialPageRoute<void>(
                builder: (_) => NowPlayingPage(player: player),
              )),
            ),
          );
        },
      );
}

class NowPlayingPage extends StatefulWidget {
  const NowPlayingPage({super.key, required this.player});

  final PlayerService player;

  @override
  State<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<NowPlayingPage> {
  /// Remplace la pochette. Gardé d'une ouverture à l'autre.
  static bool _visualizer = false;

  /// Un seul visualiseur à la fois : chacun décode le titre.
  bool _fullScreen = false;

  PlayerService get player => widget.player;

  Future<void> _openFullScreen() async {
    setState(() => _fullScreen = true);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => VisualizerPage(player: player),
    ));
    if (mounted) setState(() => _fullScreen = false);
  }

  /// Reprend les couleurs de la pochette derrière le contenu.
  Widget _backdrop() => Positioned.fill(
        child: ListenableBuilder(
          listenable: player,
          builder: (_, __) {
            final cover = player.current?.logo ?? '';
            if (cover.isEmpty) return const SizedBox.shrink();
            return ExcludeSemantics(
              child: RepaintBoundary(
                child: ClipRect(
                  child: Opacity(
                    opacity: 0.3,
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(
                        sigmaX: 40,
                        sigmaY: 40,
                        tileMode: TileMode.clamp,
                      ),
                      child: Image.network(
                        cover,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) => ThemedScaffold(
        appBar: AppBar(
          title: Text(tr.nowPlaying),
          actions: [
            IconButton(
              tooltip: _visualizer ? tr.showCover : tr.visualizer,
              isSelected: _visualizer,
              onPressed: () => setState(() => _visualizer = !_visualizer),
              icon: const Icon(Icons.graphic_eq),
            ),
            IconButton(
              tooltip: tr.visualizerFullScreen,
              onPressed: _openFullScreen,
              icon: const Icon(Icons.fullscreen),
            ),
            EqualizerButton(equalizer: player.equalizer),
          ],
        ),
        body: Stack(children: [
          _backdrop(),
          SafeArea(
            child: ListenableBuilder(
              listenable: player,
              builder: (context, _) {
                final song = player.current;
                if (song == null) {
                  return Center(child: Text(tr.nothingPlaying));
                }
                final theme = Theme.of(context).textTheme;
                final client = song.reporter;
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(children: [
                    Expanded(
                      child: _visualizer
                          ? _fullScreen
                              ? const SizedBox.shrink()
                              : Visualizer(player: player)
                          : Center(
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: Card(
                                  clipBehavior: Clip.antiAlias,
                                  elevation: 8,
                                  child: Cover(
                                    url: song.logo,
                                    icon: Icons.music_note,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      song.title,
                      style: theme.titleLarge,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      [song.group, song.album]
                          .where((s) => s.isNotEmpty)
                          .join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (player.error != null) Text(player.error!),
                    LeftToRight(child: _SeekBar(player: player)),
                    LeftToRight(
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                          IconButton(
                            iconSize: 40,
                            tooltip: tr.previous,
                            onPressed: () => player.step(-1),
                            icon: const Icon(Icons.skip_previous),
                          ),
                          _PlayButton(player: player, size: 56),
                          IconButton(
                            iconSize: 40,
                            tooltip: tr.next,
                            onPressed: () => player.step(1),
                            icon: const Icon(Icons.skip_next),
                          ),
                        ])),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (client is NavidromeClient) ...[
                          StarButton(client: client, id: song.mediaId),
                          IconButton(
                            tooltip: tr.addToPlaylist,
                            onPressed: () =>
                                addToPlaylist(context, client, [song.mediaId]),
                            icon: const Icon(Icons.playlist_add),
                          ),
                        ],
                        if (isDesktop)
                          VolumeControl(player: player, width: 200),
                      ],
                    ),
                  ]),
                );
              },
            ),
          ),
        ]),
      );
}

class _SeekBar extends StatefulWidget {
  const _SeekBar({required this.player});

  final PlayerService player;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final player = widget.player.player;
    return StreamBuilder<Duration>(
      stream: player.stream.position,
      initialData: player.state.position,
      builder: (context, snapshot) {
        final known = player.state.duration;
        final duration = known > Duration.zero
            ? known
            : widget.player.current?.duration ?? Duration.zero;
        final max = duration.inMilliseconds.toDouble();
        final position = snapshot.data ?? Duration.zero;
        final value = (_dragging ?? position.inMilliseconds.toDouble())
            .clamp(0.0, max > 0 ? max : 1.0);
        return Column(children: [
          Slider(
            max: max > 0 ? max : 1,
            value: value,
            onChanged: max > 0 ? (v) => setState(() => _dragging = v) : null,
            onChangeEnd: (v) {
              player.seek(Duration(milliseconds: v.round()));
              setState(() => _dragging = null);
            },
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(formatDuration(Duration(milliseconds: value.round()))),
            Text(formatDuration(duration)),
          ]),
        ]);
      },
    );
  }
}
