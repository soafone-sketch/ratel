// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'l10n/app_localizations.dart';

AppLocalizations _current = lookupAppLocalizations(const Locale('fr'));

/// Textes dans la langue en cours, tirés de lib/l10n/app_*.arb.
///
/// Sans contexte : les erreurs viennent souvent du réseau, pas des écrans.
AppLocalizations get tr => _current;

/// Code et nom de chaque langue, écrit dans cette langue.
final Map<String, String> languages = {
  for (final locale in AppLocalizations.supportedLocales)
    locale.languageCode: lookupAppLocalizations(locale).languageName,
};

/// Langue choisie, sinon la première de l'appareil qui soit traduite, sinon
/// l'anglais.
Locale resolveLanguage(String choice, List<Locale> device) {
  for (final code in [choice, for (final l in device) l.languageCode]) {
    if (languages.containsKey(code)) return Locale(code);
  }
  return const Locale('en');
}

/// Change la langue des textes. Vrai si elle est différente.
bool applyLanguage(String choice, List<Locale> device) {
  final locale = resolveLanguage(choice, device);
  if (locale.languageCode == tr.localeName) return false;
  _current = lookupAppLocalizations(locale);
  return true;
}

/// Applique la langue choisie et suit celle de l'appareil.
class LanguageBuilder extends StatefulWidget {
  const LanguageBuilder({
    super.key,
    required this.language,
    required this.builder,
  });

  final ValueListenable<String> language;
  final Widget Function(BuildContext context, Locale locale) builder;

  @override
  State<LanguageBuilder> createState() => _LanguageBuilderState();
}

class _LanguageBuilderState extends State<LanguageBuilder>
    with WidgetsBindingObserver {
  bool _apply() => applyLanguage(
        widget.language.value,
        WidgetsBinding.instance.platformDispatcher.locales,
      );

  @override
  void initState() {
    super.initState();
    _apply();
    WidgetsBinding.instance.addObserver(this);
    widget.language.addListener(_update);
  }

  @override
  void didChangeLocales(List<Locale>? locales) => _update();

  void _update() {
    if (!_apply()) return;
    // Redessine tout ce qui est ouvert, sans perdre la page ni la lecture.
    void redraw(Element element) {
      element.markNeedsBuild();
      element.visitChildren(redraw);
    }

    redraw(context as Element);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.language.removeListener(_update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, Locale(tr.localeName));
}

/// Frises horaires et commandes de lecture : de gauche à droite, même dans
/// une langue qui s'écrit de droite à gauche.
class LeftToRight extends StatelessWidget {
  const LeftToRight({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Directionality(textDirection: TextDirection.ltr, child: child);
}
