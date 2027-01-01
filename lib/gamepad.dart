// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:gamepads/gamepads.dart';

import 'gamepad_mapping.dart';

export 'gamepad_mapping.dart' show PadCommand;

final bool isDesktop = Platform.isWindows || Platform.isLinux;

/// Permet à une partie de l'écran de traiter une commande avant les autres.
/// [onCommand] renvoie true si la commande est traitée.
class PadHandler extends StatelessWidget {
  const PadHandler({super.key, required this.onCommand, required this.child});

  final bool Function(PadCommand command) onCommand;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Pilote l'interface avec une manette sur Windows et Linux.
///
/// Sur Android, le système transforme déjà la manette en touches.
class GamepadNavigator extends StatefulWidget {
  const GamepadNavigator({
    super.key,
    required this.onCommand,
    required this.child,
    this.mapping,
    this.events,
  });

  final ValueChanged<PadCommand> onCommand;
  final Widget child;

  /// Actions choisies par l'utilisateur. null : celles d'origine.
  final PadMapping? mapping;

  /// Remplace la vraie manette dans les tests.
  final Stream<NormalizedGamepadEvent>? events;

  @override
  State<GamepadNavigator> createState() => _GamepadNavigatorState();
}

class _GamepadNavigatorState extends State<GamepadNavigator> {
  static const _buttons = {
    GamepadButton.a: PadInput.a,
    GamepadButton.b: PadInput.b,
    GamepadButton.x: PadInput.x,
    GamepadButton.y: PadInput.y,
    GamepadButton.leftBumper: PadInput.leftBumper,
    GamepadButton.rightBumper: PadInput.rightBumper,
    GamepadButton.leftTrigger: PadInput.leftTrigger,
    GamepadButton.rightTrigger: PadInput.rightTrigger,
    GamepadButton.back: PadInput.back,
    GamepadButton.start: PadInput.start,
    GamepadButton.home: PadInput.home,
    GamepadButton.leftStick: PadInput.leftStick,
    GamepadButton.rightStick: PadInput.rightStick,
    GamepadButton.touchpad: PadInput.touchpad,
    GamepadButton.dpadUp: PadInput.dpadUp,
    GamepadButton.dpadDown: PadInput.dpadDown,
    GamepadButton.dpadLeft: PadInput.dpadLeft,
    GamepadButton.dpadRight: PadInput.dpadRight,
  };

  /// Sens négatif, puis positif.
  static const _axes = {
    GamepadAxis.leftStickX: (PadInput.leftStickLeft, PadInput.leftStickRight),
    GamepadAxis.leftStickY: (PadInput.leftStickDown, PadInput.leftStickUp),
    GamepadAxis.rightStickX: (
      PadInput.rightStickLeft,
      PadInput.rightStickRight,
    ),
    GamepadAxis.rightStickY: (PadInput.rightStickDown, PadInput.rightStickUp),
    GamepadAxis.leftTrigger: (null, PadInput.leftTrigger),
    GamepadAxis.rightTrigger: (null, PadInput.rightTrigger),
  };

  StreamSubscription<NormalizedGamepadEvent>? _subscription;
  final _standard = PadMapping();

  /// Boutons enfoncés.
  final _held = <PadInput>{};

  /// Gâchettes qui donnent leur course : leur contact en double est ignoré.
  final _analog = <PadInput>{};
  Timer? _repeat;

  @override
  void initState() {
    super.initState();
    final events =
        widget.events ?? (isDesktop ? Gamepads.normalizedEvents : null);
    _subscription = events?.listen(_onEvent, onError: (Object _) {});
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _repeat?.cancel();
    _standard.dispose();
    super.dispose();
  }

  void _onEvent(NormalizedGamepadEvent event) {
    final button = _buttons[event.button];
    final axis = _axes[event.axis];
    if (button != null) {
      if (!_analog.contains(button)) _press(button, event.value > 0.5);
    } else if (axis != null) {
      final (negative, positive) = axis;
      if (negative == null) _analog.add(positive);
      // Deux seuils : un stick tenu à la limite ne déclenche pas en boucle.
      bool pushed(PadInput? input, double value) =>
          value > (_held.contains(input) ? 0.35 : 0.6);
      final changes = [
        if (negative != null) (negative, pushed(negative, -event.value)),
        (positive, pushed(positive, event.value)),
      ];
      // Un sens est relâché avant que l'autre soit pris en compte.
      for (final (input, pressed) in changes) {
        if (!pressed) _press(input, false);
      }
      for (final (input, pressed) in changes) {
        if (pressed) _press(input, true);
      }
    }
  }

  void _press(PadInput input, bool pressed) {
    if (pressed == _held.contains(input)) return;
    _repeat?.cancel();
    if (!pressed) {
      _held.remove(input);
      return;
    }
    _held.add(input);
    final mapping = widget.mapping ?? _standard;
    final capture = mapping.capture;
    if (capture != null) {
      if (_active) capture(input);
      return;
    }
    final command = mapping[input];
    if (command == null) return;
    _run(command);
    if (command.repeated) {
      _repeat = Timer(
        const Duration(milliseconds: 400),
        () => _repeat = Timer.periodic(
          const Duration(milliseconds: 120),
          (_) => _run(command),
        ),
      );
    }
  }

  /// Sous Linux, la manette est lue même quand une autre fenêtre est active.
  bool get _active {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return mounted &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
  }

  void _run(PadCommand command) {
    if (!_active) return;
    // Affiche l'élément sélectionné, comme avec un clavier.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;

    final focus = FocusManager.instance.primaryFocus;
    final focused = focus?.context;
    if (focused != null) {
      var handled = false;
      focused.visitAncestorElements((element) {
        final ancestor = element.widget;
        if (ancestor is PadHandler) handled = ancestor.onCommand(command);
        return !handled;
      });
      if (handled) return;
    }
    switch (command) {
      case PadCommand.up:
        focus?.focusInDirection(TraversalDirection.up);
      case PadCommand.down:
        focus?.focusInDirection(TraversalDirection.down);
      case PadCommand.left:
        focus?.focusInDirection(TraversalDirection.left);
      case PadCommand.right:
        focus?.focusInDirection(TraversalDirection.right);
      case PadCommand.activate:
        if (focused != null) {
          Actions.maybeInvoke(focused, const ActivateIntent());
        }
      default:
        widget.onCommand(command);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
