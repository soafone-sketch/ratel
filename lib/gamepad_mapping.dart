// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/foundation.dart';

import 'l10n.dart';

/// Ce que la manette peut demander à l'interface.
enum PadCommand {
  up(repeated: true, essential: true),
  down(repeated: true, essential: true),
  left(repeated: true, essential: true),
  right(repeated: true, essential: true),
  activate(essential: true),
  back(essential: true),
  home,
  previousService,
  nextService,
  previousTrack,
  nextTrack,
  playPause,
  favorite,
  volumeUp(repeated: true),
  volumeDown(repeated: true),
  seekBack(repeated: true),
  seekForward(repeated: true),
  equalizer;

  const PadCommand({this.repeated = false, this.essential = false});

  /// Se répète tant que le bouton est tenu.
  final bool repeated;

  /// Sans elle, l'interface ne se parcourt plus à la manette.
  final bool essential;

  String get label => switch (this) {
        up => tr.commandUp,
        down => tr.commandDown,
        left => tr.commandLeft,
        right => tr.commandRight,
        activate => tr.commandActivate,
        back => tr.commandBack,
        home => tr.home,
        previousService => tr.commandPreviousService,
        nextService => tr.commandNextService,
        previousTrack => tr.commandPreviousTrack,
        nextTrack => tr.commandNextTrack,
        playPause => tr.commandPlayPause,
        favorite => tr.favorite,
        volumeUp => tr.commandVolumeUp,
        volumeDown => tr.commandVolumeDown,
        seekBack => tr.commandSeekBack,
        seekForward => tr.commandSeekForward,
        equalizer => tr.equalizer,
      };
}

enum PadGroup {
  buttons,
  dpad,
  leftStick,
  rightStick;

  String get label => switch (this) {
        buttons => tr.padButtons,
        dpad => tr.padDpad,
        leftStick => tr.padLeftStick,
        rightStick => tr.padRightStick,
      };
}

/// Boutons d'une manette, avec leur action d'origine.
enum PadInput {
  a(PadGroup.buttons, PadCommand.activate, xbox: 'A'),
  b(PadGroup.buttons, PadCommand.back, xbox: 'B'),
  x(PadGroup.buttons, PadCommand.playPause, xbox: 'X'),
  y(PadGroup.buttons, PadCommand.favorite, xbox: 'Y'),
  leftBumper(PadGroup.buttons, PadCommand.previousService,
      playStation: 'L1', xbox: 'LB'),
  rightBumper(PadGroup.buttons, PadCommand.nextService,
      playStation: 'R1', xbox: 'RB'),
  leftTrigger(PadGroup.buttons, PadCommand.previousTrack,
      playStation: 'L2', xbox: 'LT'),
  rightTrigger(PadGroup.buttons, PadCommand.nextTrack,
      playStation: 'R2', xbox: 'RT'),
  back(PadGroup.buttons, PadCommand.home, playStation: 'Share'),
  start(PadGroup.buttons, PadCommand.playPause, playStation: 'Options'),
  leftStick(PadGroup.buttons, PadCommand.equalizer, playStation: 'L3'),
  rightStick(PadGroup.buttons, null, playStation: 'R3'),
  home(PadGroup.buttons, null, playStation: 'PS', xbox: 'Xbox'),
  touchpad(PadGroup.buttons, null),
  dpadUp(PadGroup.dpad, PadCommand.up),
  dpadDown(PadGroup.dpad, PadCommand.down),
  dpadLeft(PadGroup.dpad, PadCommand.left),
  dpadRight(PadGroup.dpad, PadCommand.right),
  leftStickUp(PadGroup.leftStick, PadCommand.up),
  leftStickDown(PadGroup.leftStick, PadCommand.down),
  leftStickLeft(PadGroup.leftStick, PadCommand.left),
  leftStickRight(PadGroup.leftStick, PadCommand.right),
  rightStickUp(PadGroup.rightStick, PadCommand.volumeUp),
  rightStickDown(PadGroup.rightStick, PadCommand.volumeDown),
  rightStickLeft(PadGroup.rightStick, PadCommand.seekBack),
  rightStickRight(PadGroup.rightStick, PadCommand.seekForward);

  const PadInput(
    this.group,
    this.standard, {
    String? xbox,
    String? playStation,
  })  : _xbox = xbox,
        _playStation = playStation;

  final PadGroup group;
  final PadCommand? standard;

  /// Noms identiques dans toutes les langues.
  final String? _xbox;
  final String? _playStation;

  /// Nom sur une manette Xbox.
  String get label => switch (this) {
        back => tr.padView,
        start => tr.padMenu,
        leftStick => tr.padLeftStickClick,
        rightStick => tr.padRightStickClick,
        touchpad => tr.padTouchpad,
        dpadUp || leftStickUp || rightStickUp => tr.up,
        dpadDown || leftStickDown || rightStickDown => tr.down,
        dpadLeft || leftStickLeft || rightStickLeft => tr.left,
        dpadRight || leftStickRight || rightStickRight => tr.right,
        _ => _xbox ?? name,
      };

  /// Nom sur une manette PlayStation, s'il est différent.
  String? get playStation => switch (this) {
        a => tr.padCross,
        b => tr.padCircle,
        x => tr.padSquare,
        y => tr.padTriangle,
        _ => _playStation,
      };

  String get fullName => group == PadGroup.buttons
      ? label
      : '${group.label}, ${label.toLowerCase()}';
}

/// Action de chaque bouton, modifiable dans les réglages.
class PadMapping extends ChangeNotifier {
  /// Seulement ce qui diffère de l'origine.
  final _changes = <PadInput, PadCommand?>{};

  /// Reçoit le prochain bouton pressé à la place de son action.
  ValueChanged<PadInput>? capture;

  int get changed => _changes.length;

  PadCommand? operator [](PadInput input) =>
      _changes.containsKey(input) ? _changes[input] : input.standard;

  void set(PadInput input, PadCommand? command) {
    if (this[input] == command) return;
    if (command == input.standard) {
      _changes.remove(input);
    } else {
      _changes[input] = command;
    }
    notifyListeners();
  }

  void reset() {
    if (_changes.isEmpty) return;
    _changes.clear();
    notifyListeners();
  }

  /// Actions indispensables qu'aucun bouton ne déclenche plus.
  List<PadCommand> get missing {
    final used = {for (final input in PadInput.values) this[input]};
    return [
      for (final c in PadCommand.values)
        if (c.essential && !used.contains(c)) c,
    ];
  }

  Map<String, dynamic> toJson() => {
        for (final e in _changes.entries) e.key.name: e.value?.name ?? '',
      };

  /// Ignore ce qu'une autre version de RATEL aurait écrit.
  void restore(Map<String, dynamic>? json) {
    _changes.clear();
    final inputs = PadInput.values.asNameMap();
    final commands = PadCommand.values.asNameMap();
    json?.forEach((name, value) {
      final input = inputs[name];
      final command = commands[value];
      if (input == null || command == null && value != '') return;
      if (command != input.standard) _changes[input] = command;
    });
    notifyListeners();
  }
}
