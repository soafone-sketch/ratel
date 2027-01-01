// Copyright (c) 2021, 2022 Astroncia; 2023 yuki-chan-nya; 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'channel_panel.dart';
import 'equalizer_panel.dart';
import 'gamepad.dart';
import 'guide_page.dart';
import 'l10n.dart';
import 'models.dart';
import 'player_service.dart';
import 'themes.dart';

/// Vidéo avec le titre et l'erreur éventuelle.
class PlayerView extends StatelessWidget {
  const PlayerView({super.key, required this.player, this.onExpand});

  final PlayerService player;
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([player, player.guide]),
      builder: (context, _) {
        final channel = player.current;
        if (channel == null || channel.isMusic) {
          return Center(child: Text(tr.chooseChannel));
        }
        return Column(children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              Video(
                controller: player.controller,
                // Dans les contrôles, le menu des chaînes suit la vidéo
                // jusqu'en plein écran.
                controls: (state) => ChannelOverlay(
                  player: player,
                  always: onExpand == null,
                  child: LeftToRight(child: AdaptiveVideoControls(state)),
                ),
              ),
              if (player.error != null)
                Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(player.error!, textAlign: TextAlign.center),
                    ),
                  ),
                ),
            ]),
          ),
          if (onExpand != null)
            ListTile(
              title: Text(channel.title, overflow: TextOverflow.ellipsis),
              subtitle: currentProgramme(player.guide, channel),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                EqualizerButton(equalizer: player.equalizer),
                IconButton(
                  tooltip: tr.enlarge,
                  onPressed: onExpand,
                  icon: const Icon(Icons.open_in_full),
                ),
                IconButton(
                  tooltip: tr.stop,
                  onPressed: player.stop,
                  icon: const Icon(Icons.stop),
                ),
              ]),
            ),
        ]);
      },
    );
  }
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.player});

  final PlayerService player;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  bool get _panelOpen =>
      widget.player.channelPanel.value == ChannelPanelMode.pinned;

  @override
  void initState() {
    super.initState();
    widget.player.channelPanel.addListener(_onPanel);
  }

  @override
  void dispose() {
    widget.player.channelPanel.removeListener(_onPanel);
    widget.player.closeChannelPanel();
    super.dispose();
  }

  void _onPanel() => setState(() {});

  /// Télécommande : OK met en pause. En direct, haut/bas change de chaîne et
  /// droite ouvre la liste. Dans un film, gauche/droite avance ou recule.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final live = widget.player.current?.kind == MediaKind.live;
    if (_panelOpen) {
      // Le menu a la main : les flèches y choisissent une chaîne.
      if (key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.escape) {
        widget.player.closeChannelPanel();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (live && key == LogicalKeyboardKey.arrowRight) {
      widget.player.toggleChannelPanel();
    } else if (key == LogicalKeyboardKey.channelUp ||
        key == LogicalKeyboardKey.pageUp ||
        live && key == LogicalKeyboardKey.arrowUp) {
      widget.player.step(-1);
    } else if (key == LogicalKeyboardKey.channelDown ||
        key == LogicalKeyboardKey.pageDown ||
        live && key == LogicalKeyboardKey.arrowDown) {
      widget.player.step(1);
    } else if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.mediaPlayPause) {
      widget.player.player.playOrPause();
    } else if (!live && key == LogicalKeyboardKey.arrowLeft) {
      widget.player.seekBy(const Duration(seconds: -10));
    } else if (!live && key == LogicalKeyboardKey.arrowRight) {
      widget.player.seekBy(const Duration(seconds: 10));
    } else if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).maybePop();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// Manette, quand la vidéo est sélectionnée.
  bool _onPad(PadCommand command) {
    final player = widget.player;
    final live = player.current?.kind == MediaKind.live;
    if (_panelOpen) return false;
    switch (command) {
      case PadCommand.right when live:
        player.toggleChannelPanel();
      case PadCommand.activate:
        player.player.playOrPause();
      case PadCommand.up when live:
        player.step(-1);
      case PadCommand.down when live:
        player.step(1);
      case PadCommand.left when !live:
        player.seekBy(const Duration(seconds: -10));
      case PadCommand.right when !live:
        player.seekBy(const Duration(seconds: 10));
      default:
        return false;
    }
    return true;
  }

  void _showTracks() {
    final player = widget.player.player;
    String name(String id, String? title, String? language) {
      if (id == 'auto') return tr.automatic;
      if (id == 'no') return tr.trackNone;
      final parts = [title, language].whereType<String>().toList();
      return parts.isEmpty ? tr.trackNumber(id) : parts.join(' · ');
    }

    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(title: Text(tr.audio)),
          for (final AudioTrack t in player.state.tracks.audio)
            ListTile(
              selected: t == player.state.track.audio,
              title: Text(name(t.id, t.title, t.language)),
              onTap: () {
                player.setAudioTrack(t);
                Navigator.of(context).pop();
              },
            ),
          const Divider(),
          ListTile(title: Text(tr.subtitles)),
          for (final SubtitleTrack t in player.state.tracks.subtitle)
            ListTile(
              selected: t == player.state.track.subtitle,
              title: Text(name(t.id, t.title, t.language)),
              onTap: () {
                player.setSubtitleTrack(t);
                Navigator.of(context).pop();
              },
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    return PopScope(
      canPop: !_panelOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) player.closeChannelPanel();
      },
      child: DarkZone(
        child: Focus(
          onKeyEvent: _onKey,
          child: Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              toolbarHeight: 48,
              title: ListenableBuilder(
                listenable: Listenable.merge([player, player.guide]),
                builder: (context, _) {
                  final channel = player.current;
                  final programme =
                      channel == null ? null : player.guide?.current(channel);
                  final title = Text(
                    channel?.title ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  );
                  if (programme == null) return title;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DefaultTextStyle.merge(
                        style: const TextStyle(fontSize: 16, height: 1.2),
                        child: title,
                      ),
                      Text(
                        programme.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  );
                },
              ),
              actions: [
                ListenableBuilder(
                  listenable: player,
                  builder: (_, __) => IconButton(
                    tooltip: tr.otherChannels,
                    isSelected: _panelOpen,
                    onPressed:
                        player.hasCategory ? player.toggleChannelPanel : null,
                    icon: const Icon(Icons.view_list),
                  ),
                ),
                EqualizerButton(equalizer: player.equalizer),
                IconButton(
                  tooltip: tr.audioAndSubtitles,
                  onPressed: _showTracks,
                  icon: const Icon(Icons.subtitles_outlined),
                ),
                LeftToRight(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: tr.previous,
                      onPressed: () => player.step(-1),
                      icon: const Icon(Icons.skip_previous),
                    ),
                    IconButton(
                      tooltip: tr.next,
                      onPressed: () => player.step(1),
                      icon: const Icon(Icons.skip_next),
                    ),
                  ]),
                ),
              ],
            ),
            body: SafeArea(
              // Prend le focus pour que la télécommande agisse sur la lecture.
              child: PadHandler(
                onCommand: _onPad,
                child:
                    Focus(autofocus: true, child: PlayerView(player: player)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
