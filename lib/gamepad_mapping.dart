// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/foundation.dart';

/// Ce que la manette peut demander à l'interface.
enum PadCommand {
  up('Aller en haut', repeated: true, essential: true),
  down('Aller en bas', repeated: true, essential: true),
  left('Aller à gauche', repeated: true, essential: true),
  right('Aller à droite', repeated: true, essential: true),
  activate('Valider', essential: true),
  back('Revenir', essential: true),
  home('Accueil'),
  previousService('Service précédent'),
  nextService('Service suivant'),
  previousTrack('Titre ou chaîne précédent'),
  nextTrack('Titre ou chaîne suivant'),
  playPause('Lecture / pause'),
  favorite('Favori'),
  volumeUp('Monter le volume', repeated: true),
  volumeDown('Baisser le volume', repeated: true),
  seekBack('Reculer de 10 secondes', repeated: true),
  seekForward('Avancer de 10 secondes', repeated: true),
  equalizer('Égaliseur');

  const PadCommand(this.label, {this.repeated = false, this.essential = false});

  final String label;

  /// Se répète tant que le bouton est tenu.
  final bool repeated;

  /// Sans elle, l'interface ne se parcourt plus à la manette.
  final bool essential;
}

enum PadGroup {
  buttons('Boutons'),
  dpad('Croix directionnelle'),
  leftStick('Stick gauche'),
  rightStick('Stick droit');

  const PadGroup(this.label);
  final String label;
}

/// Boutons d'une manette, avec leur action d'origine.
enum PadInput {
  a('A', PadGroup.buttons, PadCommand.activate, 'Croix'),
  b('B', PadGroup.buttons, PadCommand.back, 'Rond'),
  x('X', PadGroup.buttons, PadCommand.playPause, 'Carré'),
  y('Y', PadGroup.buttons, PadCommand.favorite, 'Triangle'),
  leftBumper('LB', PadGroup.buttons, PadCommand.previousService, 'L1'),
  rightBumper('RB', PadGroup.buttons, PadCommand.nextService, 'R1'),
  leftTrigger('LT', PadGroup.buttons, PadCommand.previousTrack, 'L2'),
  rightTrigger('RT', PadGroup.buttons, PadCommand.nextTrack, 'R2'),
  back('Affichage', PadGroup.buttons, PadCommand.home, 'Share'),
  start('Menu', PadGroup.buttons, PadCommand.playPause, 'Options'),
  leftStick('Clic stick gauche', PadGroup.buttons, PadCommand.equalizer, 'L3'),
  rightStick('Clic stick droit', PadGroup.buttons, null, 'R3'),
  home('Xbox', PadGroup.buttons, null, 'PS'),
  touchpad('Pavé tactile', PadGroup.buttons, null),
  dpadUp('Haut', PadGroup.dpad, PadCommand.up),
  dpadDown('Bas', PadGroup.dpad, PadCommand.down),
  dpadLeft('Gauche', PadGroup.dpad, PadCommand.left),
  dpadRight('Droite', PadGroup.dpad, PadCommand.right),
  leftStickUp('Haut', PadGroup.leftStick, PadCommand.up),
  leftStickDown('Bas', PadGroup.leftStick, PadCommand.down),
  leftStickLeft('Gauche', PadGroup.leftStick, PadCommand.left),
  leftStickRight('Droite', PadGroup.leftStick, PadCommand.right),
  rightStickUp('Haut', PadGroup.rightStick, PadCommand.volumeUp),
  rightStickDown('Bas', PadGroup.rightStick, PadCommand.volumeDown),
  rightStickLeft('Gauche', PadGroup.rightStick, PadCommand.seekBack),
  rightStickRight('Droite', PadGroup.rightStick, PadCommand.seekForward);

  const PadInput(this.label, this.group, this.standard, [this.playStation]);

  /// Nom sur une manette Xbox.
  final String label;
  final PadGroup group;
  final PadCommand? standard;

  /// Nom sur une manette PlayStation, s'il est différent.
  final String? playStation;

  String get fullName =>
      group == PadGroup.buttons ? label : '${group.label}, ${label.toLowerCase()}';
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
