// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'gamepad.dart';
import 'guide_page.dart';
import 'home_page.dart' show ChannelLogo;
import 'player_service.dart';
import 'themes.dart';

/// Menu des autres chaînes de la catégorie, par-dessus la vidéo.
///
/// Repris de yuki-iptv : il apparaît quand la souris approche du bord droit.
/// La touche L, le bouton du lecteur ou la télécommande l'ouvrent aussi.
class ChannelOverlay extends StatefulWidget {
  const ChannelOverlay({
    super.key,
    required this.player,
    required this.always,
    required this.child,
  });

  final PlayerService player;

  /// Faux : seulement quand la vidéo est en plein écran.
  final bool always;
  final Widget child;

  @override
  State<ChannelOverlay> createState() => _ChannelOverlayState();
}

class _ChannelOverlayState extends State<ChannelOverlay> {
  /// Zone sensible au bord de l'écran.
  static const _edge = 48.0;

  /// Laisse libre la barre du lecteur et son bouton plein écran.
  static const _bottom = 72.0;

  Timer? _hide;

  ValueNotifier<ChannelPanelMode> get _mode => widget.player.channelPanel;

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  void _enter() {
    _hide?.cancel();
    if (_mode.value == ChannelPanelMode.closed) {
      _mode.value = ChannelPanelMode.hover;
    }
  }

  void _exit() {
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 350), () {
      if (_mode.value == ChannelPanelMode.hover) {
        _mode.value = ChannelPanelMode.closed;
      }
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyL) {
      return KeyEventResult.ignored;
    }
    widget.player.toggleChannelPanel();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.always && !isFullscreen(context)) return widget.child;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          widget.player,
          widget.player.guide,
          _mode,
        ]),
        builder: (context, _) {
          final available = widget.player.hasCategory;
          final open = available && _mode.value != ChannelPanelMode.closed;
          final width = MediaQuery.sizeOf(context).width;
          return Stack(fit: StackFit.expand, children: [
            widget.child,
            if (available && !open)
              Positioned(
                top: 0,
                right: 0,
                bottom: _bottom,
                width: _edge,
                child: MouseRegion(opaque: false, onEnter: (_) => _enter()),
              ),
            Positioned(
              top: 0,
              right: 0,
              bottom: _bottom,
              width: min(360, width * 0.85),
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  transitionBuilder: (child, animation) => SlideTransition(
                    position: Tween(
                      begin: const Offset(1, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                  child: open
                      ? MouseRegion(
                          onEnter: (_) => _enter(),
                          onExit: (_) => _exit(),
                          // Toujours sombre, même en plein écran avec un
                          // thème clair.
                          child: DarkZone(
                            child: _ChannelPanel(player: widget.player),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _ChannelPanel extends StatefulWidget {
  const _ChannelPanel({required this.player});

  final PlayerService player;

  @override
  State<_ChannelPanel> createState() => _ChannelPanelState();
}

class _ChannelPanelState extends State<_ChannelPanel> {
  static const _rowHeight = 66.0;

  final _focus = FocusNode();
  late final ScrollController _scroll;

  /// Élément à resélectionner en quittant le menu.
  FocusNode? _previous;

  PlayerService get player => widget.player;

  @override
  void initState() {
    super.initState();
    final index =
        player.category.indexWhere((c) => c.key == player.current?.key);
    // La chaîne en cours apparaît vers le haut, avec les précédentes.
    _scroll = ScrollController(
      initialScrollOffset: max(0, index - 3) * _rowHeight,
    );
    if (player.channelPanel.value == ChannelPanelMode.pinned) {
      _previous = FocusManager.instance.primaryFocus;
      player.channelPanel.addListener(_onMode);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  void _onMode() {
    if (player.channelPanel.value != ChannelPanelMode.closed) return;
    final previous = _previous;
    _previous = null;
    if (previous?.context != null) previous!.requestFocus();
  }

  @override
  void dispose() {
    player.channelPanel.removeListener(_onMode);
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final channels = player.category;
    final current = player.current?.key;
    return PadHandler(
      onCommand: (command) {
        if (command != PadCommand.back && command != PadCommand.left) {
          return false;
        }
        player.closeChannelPanel();
        return true;
      },
      child: Material(
        color: Colors.black.withValues(alpha: 0.72),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(children: [
              Expanded(
                child: Text(
                  player.categoryLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              Text('${channels.length}', style: theme.textTheme.bodySmall),
            ]),
          ),
          Expanded(
            child: Scrollbar(
              controller: _scroll,
              child: ListView.builder(
                controller: _scroll,
                itemExtent: _rowHeight,
                itemCount: channels.length,
                itemBuilder: (context, index) {
                  final channel = channels[index];
                  final selected = channel.key == current;
                  return ListTile(
                    focusNode: selected ? _focus : null,
                    selected: selected,
                    selectedTileColor:
                        theme.colorScheme.primary.withValues(alpha: 0.18),
                    leading: ChannelLogo(channel: channel),
                    title: Text(
                      channel.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: currentProgramme(player.guide, channel),
                    onTap: () => player.playFromCategory(channel),
                  );
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
