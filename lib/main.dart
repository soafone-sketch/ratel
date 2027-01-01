// Copyright (c) 2021, 2022 Astroncia; 2023 yuki-chan-nya; 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';

import 'app_state.dart';
import 'audio_handler.dart';
import 'gamepad.dart';
import 'l10n.dart';
import 'l10n/app_localizations.dart';
import 'pcm_tap.dart';
import 'player_service.dart';
import 'shell.dart';
import 'updater.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final directory = await getApplicationSupportDirectory();
  if (isDesktop) await importOldSettings(directory);
  applyLanguage('', WidgetsBinding.instance.platformDispatcher.locales);
  final state = AppState(directory);
  final player = PlayerService()..guide = state.guide;
  await state.init();
  unawaited(PcmTap.cleanUp());
  void setLiveBuffer() => player.liveBuffer = state.liveBuffer.value;
  setLiveBuffer();
  state.liveBuffer.addListener(setLiveBuffer);
  player.equalizer
    ..restore(state.equalizer)
    ..addListener(() => state.saveEqualizer(player.equalizer.toJson()));
  final updater = Updater(
    Directory('${directory.path}/update'),
    beforeInstall: state.prepareUpdate,
  );
  runApp(RatelApp(state: state, player: player, updater: updater));
  if (state.checkUpdates) unawaited(updater.checkSometimes());
  // Après runApp : sous Linux, le lecteur n'est prêt qu'une fois la fenêtre
  // affichée. L'attendre avant empêcherait la fenêtre de s'ouvrir.
  if (isDesktop) {
    unawaited(player.setVolume(state.volume).then((_) {
      player.player.stream.volume.listen(state.saveVolume);
    }));
  }
  if (Platform.isAndroid) await startAudioHandler(player);
}

class RatelApp extends StatefulWidget {
  const RatelApp({
    super.key,
    required this.state,
    required this.player,
    required this.updater,
  });

  final AppState state;
  final PlayerService player;
  final Updater updater;

  @override
  State<RatelApp> createState() => _RatelAppState();
}

class _RatelAppState extends State<RatelApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      // Android garde l'appli ouverte des jours entiers.
      if (widget.state.checkUpdates) {
        unawaited(widget.updater.checkSometimes());
      }
    }, onHide: () {
      // Sur ordinateur, réduire la fenêtre ne coupe pas la lecture.
      // La musique, elle, continue en arrière-plan.
      final music = widget.player.current?.isMusic ?? false;
      if (Platform.isAndroid && !music) widget.player.player.pause();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LanguageBuilder(
      language: widget.state.language,
      builder: (context, locale) => ValueListenableBuilder(
        valueListenable: widget.state.appearance,
        builder: (context, appearance, home) => MaterialApp(
          title: 'RATEL',
          debugShowCheckedModeBanner: false,
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: appearance.theme.data(Brightness.light),
          darkTheme: appearance.theme.data(Brightness.dark),
          themeMode:
              appearance.theme.hasLight ? appearance.mode : ThemeMode.dark,
          home: home,
        ),
        child: Shell(
          state: widget.state,
          player: widget.player,
          updater: widget.updater,
        ),
      ),
    );
  }
}
