// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Couleurs d'un thème pour une luminosité donnée.
class _Palette {
  const _Palette({
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.tertiary,
    required this.background,
    required this.surface,
    required this.card,
    required this.text,
    required this.muted,
    required this.outline,
    this.glows = const [],
  });

  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color tertiary;

  /// Dégradé de fond, du haut vers le bas.
  final List<Color> background;

  /// Barres, menus et fenêtres.
  final Color surface;
  final Color card;
  final Color text;
  final Color muted;
  final Color outline;

  /// Halos de couleur derrière le contenu.
  final List<(Alignment, Color)> glows;
}

enum AppTheme {
  ratel(
    'RATEL',
    radius: 16,
    dark: _Palette(
      primary: Color(0xFFFF8650),
      onPrimary: Color(0xFF2B0E00),
      secondary: Color(0xFFFFB02E),
      tertiary: Color(0xFFFFC76B),
      background: [Color(0xFF1D1613), Color(0xFF100D0C)],
      surface: Color(0xFF231C19),
      card: Color(0xFF2A221E),
      text: Color(0xFFF5EDE6),
      muted: Color(0xFFBBADA3),
      outline: Color(0xFF4A3D36),
      glows: [
        (Alignment(-0.9, -1.1), Color(0x40E2571E)),
        (Alignment(1.1, 1), Color(0x22FFB02E)),
      ],
    ),
    light: _Palette(
      primary: Color(0xFFB83F0C),
      onPrimary: Colors.white,
      secondary: Color(0xFF8A5A00),
      tertiary: Color(0xFFD98300),
      background: [Color(0xFFFFF9F3), Color(0xFFF4EAE0)],
      surface: Color(0xFFFFFCF9),
      card: Color(0xFFFFFFFF),
      text: Color(0xFF241A15),
      muted: Color(0xFF6B5B51),
      outline: Color(0xFFDCCBBE),
      glows: [(Alignment(-0.9, -1.1), Color(0x33E2571E))],
    ),
  ),
  tron(
    'Tron',
    radius: 3,
    font: 'Rajdhani',
    grid: true,
    glow: true,
    dark: _Palette(
      primary: Color(0xFF2CE6FF),
      onPrimary: Color(0xFF001E26),
      secondary: Color(0xFFFF9F1C),
      tertiary: Color(0xFFFF9F1C),
      background: [Color(0xFF01040A), Color(0xFF031420)],
      surface: Color(0xFF04121D),
      card: Color(0xE6051926),
      text: Color(0xFFDDFBFF),
      muted: Color(0xFF83B7C4),
      outline: Color(0xFF12627A),
      glows: [(Alignment(0, 0.45), Color(0x3300C8FF))],
    ),
  ),
  mint(
    'Mint',
    radius: 8,
    dark: _Palette(
      primary: Color(0xFF8FD14F),
      onPrimary: Color(0xFF122400),
      secondary: Color(0xFF5FCFA0),
      tertiary: Color(0xFF5FCFA0),
      background: [Color(0xFF2D322F), Color(0xFF1F2321)],
      surface: Color(0xFF323835),
      card: Color(0xFF39403C),
      text: Color(0xFFEDF3EC),
      muted: Color(0xFFAFBBB1),
      outline: Color(0xFF505A54),
      glows: [(Alignment(1, -1.1), Color(0x3387CF3E))],
    ),
    light: _Palette(
      primary: Color(0xFF3B7D12),
      onPrimary: Colors.white,
      secondary: Color(0xFF1F7A55),
      tertiary: Color(0xFF2FA374),
      background: [Color(0xFFF6FAF3), Color(0xFFE6F0E1)],
      surface: Color(0xFFFBFDF9),
      card: Color(0xFFFFFFFF),
      text: Color(0xFF1C261B),
      muted: Color(0xFF55644F),
      outline: Color(0xFFC9D8C2),
      glows: [(Alignment(1, -1.1), Color(0x4087CF3E))],
    ),
  ),
  ubuntu(
    'Ubuntu',
    radius: 12,
    font: 'Ubuntu',
    dark: _Palette(
      primary: Color(0xFFFF7A4D),
      onPrimary: Color(0xFF330C00),
      secondary: Color(0xFFD9A0D0),
      tertiary: Color(0xFFD07FC4),
      background: [Color(0xFF46123A), Color(0xFF22001A)],
      surface: Color(0xFF38102E),
      card: Color(0xFF4A1C3F),
      text: Color(0xFFFCEFF7),
      muted: Color(0xFFD0B0C6),
      outline: Color(0xFF713F64),
      glows: [
        (Alignment(1.1, 1), Color(0x66E95420)),
        (Alignment(-1, -1), Color(0x4077216F)),
      ],
    ),
    light: _Palette(
      primary: Color(0xFFBF3A0B),
      onPrimary: Colors.white,
      secondary: Color(0xFF77216F),
      tertiary: Color(0xFF77216F),
      background: [Color(0xFFFCF7FA), Color(0xFFF1E4EC)],
      surface: Color(0xFFFFFBFD),
      card: Color(0xFFFFFFFF),
      text: Color(0xFF2C001E),
      muted: Color(0xFF6E5265),
      outline: Color(0xFFDCC6D5),
      glows: [
        (Alignment(1.1, 1), Color(0x40E95420)),
        (Alignment(-1, -1), Color(0x2677216F)),
      ],
    ),
  ),
  windows(
    'Windows',
    radius: 6,
    font: 'Segoe UI',
    dark: _Palette(
      primary: Color(0xFF60CDFF),
      onPrimary: Color(0xFF00202F),
      secondary: Color(0xFF9CC9F5),
      tertiary: Color(0xFF8E9BFF),
      background: [Color(0xFF1C2230), Color(0xFF1E1E20)],
      surface: Color(0xFF282A30),
      card: Color(0xFF2F3138),
      text: Color(0xFFFFFFFF),
      muted: Color(0xFFC3C6CC),
      outline: Color(0xFF44474F),
      glows: [
        (Alignment(-0.8, -1), Color(0x33227BD4)),
        (Alignment(1, 0.9), Color(0x226A5BD0)),
      ],
    ),
    light: _Palette(
      primary: Color(0xFF005FB8),
      onPrimary: Colors.white,
      secondary: Color(0xFF2B5D8C),
      tertiary: Color(0xFF5B5FC7),
      background: [Color(0xFFE9F1FA), Color(0xFFF3F3F5)],
      surface: Color(0xFFF9FAFC),
      card: Color(0xFFFFFFFF),
      text: Color(0xFF1B1B1D),
      muted: Color(0xFF5D6066),
      outline: Color(0xFFD5D9E0),
      glows: [
        (Alignment(-0.8, -1), Color(0x3360A8F0)),
        (Alignment(1, 0.9), Color(0x26A79BF0)),
      ],
    ),
  ),
  apple(
    'Apple',
    radius: 20,
    font: 'Inter',
    centered: true,
    dark: _Palette(
      primary: Color(0xFF4DA3FF),
      onPrimary: Color(0xFF001B36),
      secondary: Color(0xFFFF6482),
      tertiary: Color(0xFFFF6482),
      background: [Color(0xFF111114), Color(0xFF000000)],
      surface: Color(0xFF1C1C1E),
      card: Color(0xFF232326),
      text: Color(0xFFFFFFFF),
      muted: Color(0xFFABABB2),
      outline: Color(0xFF38383C),
      glows: [
        (Alignment(-1, -1), Color(0x2E0A84FF)),
        (Alignment(1, -0.6), Color(0x26FF375F)),
      ],
    ),
    light: _Palette(
      primary: Color(0xFF0066D6),
      onPrimary: Colors.white,
      secondary: Color(0xFFC9264A),
      tertiary: Color(0xFFFF2D55),
      background: [Color(0xFFF7F7FB), Color(0xFFEDEDF3)],
      surface: Color(0xFFFFFFFF),
      card: Color(0xFFFFFFFF),
      text: Color(0xFF1C1C1E),
      muted: Color(0xFF63636A),
      outline: Color(0xFFDADAE0),
      glows: [
        (Alignment(-1, -1), Color(0x2E0A84FF)),
        (Alignment(1, -0.6), Color(0x26FF375F)),
      ],
    ),
  );

  const AppTheme(
    this.label, {
    required _Palette dark,
    _Palette? light,
    required this.radius,
    this.font,
    this.grid = false,
    this.glow = false,
    this.centered = false,
  })  : _dark = dark,
        _light = light;

  final String label;
  final double radius;
  final String? font;
  final bool grid;
  final bool glow;
  final bool centered;
  final _Palette _dark;

  /// null : thème toujours sombre.
  final _Palette? _light;

  bool get hasLight => _light != null;

  _Palette _palette(Brightness brightness) =>
      brightness == Brightness.light ? _light ?? _dark : _dark;

  static final _cache = <(AppTheme, Brightness), ThemeData>{};

  ThemeData data(Brightness brightness) {
    final effective = hasLight ? brightness : Brightness.dark;
    return _cache.putIfAbsent((this, effective), () => _build(effective));
  }

  ThemeData _build(Brightness brightness) {
    final p = _palette(brightness);
    Color mix(double amount) => Color.lerp(p.surface, p.text, amount)!;
    final scheme = ColorScheme.fromSeed(
      seedColor: p.primary,
      brightness: brightness,
    ).copyWith(
      primary: p.primary,
      onPrimary: p.onPrimary,
      primaryContainer: Color.lerp(p.surface, p.primary, 0.28),
      onPrimaryContainer: p.text,
      secondary: p.secondary,
      secondaryContainer: Color.lerp(p.surface, p.primary, 0.24),
      onSecondaryContainer: p.text,
      tertiary: p.tertiary,
      surface: p.surface,
      onSurface: p.text,
      onSurfaceVariant: p.muted,
      surfaceContainerLowest: p.background.last,
      surfaceContainerLow: p.card,
      surfaceContainer: mix(0.03),
      surfaceContainerHigh: mix(0.06),
      surfaceContainerHighest: mix(0.1),
      surfaceTint: Colors.transparent,
      outline: Color.lerp(p.outline, p.text, 0.35),
      outlineVariant: p.outline,
    );
    final corner = BorderRadius.circular(radius);
    final small = BorderRadius.circular(min(radius, 14));
    final border = BorderSide(
      color: glow ? p.primary.withValues(alpha: 0.45) : p.outline,
    );
    final buttonShape = WidgetStatePropertyAll<OutlinedBorder>(
      RoundedRectangleBorder(borderRadius: small),
    );
    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: font,
      fontFamilyFallback: const ['Segoe UI Variable', 'Open Sans', 'Roboto'],
    );
    return base.copyWith(
      scaffoldBackgroundColor: p.background.last,
      // Visible de loin, pour la télécommande et la manette.
      focusColor: p.primary.withValues(alpha: 0.3),
      hoverColor: p.primary.withValues(alpha: 0.08),
      textTheme: base.textTheme.copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: Colors.transparent,
        foregroundColor: p.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: centered,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: glow ? p.primary : p.text,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: glow ? 2 : null,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: brightness == Brightness.light && !glow ? 1.5 : 0,
        shadowColor: Colors.black38,
        shape: RoundedRectangleBorder(borderRadius: corner, side: border),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.primary.withValues(alpha: 0.24),
        indicatorShape: RoundedRectangleBorder(borderRadius: small),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.surface.withValues(alpha: 0.7),
        useIndicator: true,
        indicatorColor: p.primary.withValues(alpha: 0.24),
        indicatorShape: RoundedRectangleBorder(borderRadius: small),
        selectedIconTheme: IconThemeData(color: p.primary),
        selectedLabelTextStyle: base.textTheme.labelMedium?.copyWith(
          color: p.primary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: base.textTheme.labelMedium?.copyWith(
          color: p.muted,
          fontSize: 12,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.card,
        selectedColor: p.primary,
        checkmarkColor: p.onPrimary,
        labelStyle: base.textTheme.labelLarge?.copyWith(
          color: p.text,
          fontSize: 14,
        ),
        secondaryLabelStyle: base.textTheme.labelLarge?.copyWith(
          color: p.onPrimary,
          fontSize: 14,
        ),
        side: border,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius >= 16 ? 20 : radius),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: p.card,
        border: OutlineInputBorder(borderRadius: small, borderSide: border),
        enabledBorder:
            OutlineInputBorder(borderRadius: small, borderSide: border),
        focusedBorder: OutlineInputBorder(
          borderRadius: small,
          borderSide: BorderSide(color: p.primary, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(shape: buttonShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          shape: buttonShape,
          side: WidgetStatePropertyAll(border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: corner, side: border),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        shape: RoundedRectangleBorder(borderRadius: small, side: border),
      ),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.surface),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      listTileTheme: ListTileThemeData(
        selectedColor: p.primary,
        shape: RoundedRectangleBorder(borderRadius: small),
      ),
      extensions: [RatelStyle(this, brightness)],
    );
  }
}

/// Donne accès au thème RATEL depuis le [ThemeData] courant.
class RatelStyle extends ThemeExtension<RatelStyle> {
  const RatelStyle(this.theme, this.brightness);

  final AppTheme theme;
  final Brightness brightness;

  static RatelStyle of(BuildContext context) =>
      Theme.of(context).extension<RatelStyle>() ??
      const RatelStyle(AppTheme.ratel, Brightness.dark);

  @override
  RatelStyle copyWith() => this;

  @override
  RatelStyle lerp(RatelStyle? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

/// Force la version sombre du thème : lecteur vidéo et visualiseur.
class DarkZone extends StatelessWidget {
  const DarkZone({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
        data: RatelStyle.of(context).theme.data(Brightness.dark),
        child: child,
      );
}

/// Page posée sur le fond du thème.
class ThemedScaffold extends StatelessWidget {
  const ThemedScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.floatingActionButton,
    this.bottomNavigationBar,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) => ThemeBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: appBar,
          body: body,
          floatingActionButton: floatingActionButton,
          bottomNavigationBar: bottomNavigationBar,
        ),
      );
}

/// Voile noir plus dense à gauche, sous le texte d'une bannière.
class TextShade extends StatelessWidget {
  const TextShade({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _ShadePainter());
}

class _ShadePainter extends CustomPainter {
  const _ShadePainter();

  @override
  void paint(Canvas canvas, Size size) {
    const dark = Color(0xD9000000), light = Color(0x26000000);
    canvas.drawVertices(
      ui.Vertices(
        ui.VertexMode.triangleStrip,
        [
          Offset.zero,
          Offset(0, size.height),
          Offset(size.width, 0),
          Offset(size.width, size.height),
        ],
        colors: const [dark, dark, light, light],
      ),
      BlendMode.dst,
      Paint(),
    );
  }

  @override
  bool shouldRepaint(_ShadePainter old) => false;
}

class ThemeBackground extends StatelessWidget {
  const ThemeBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final style = RatelStyle.of(context);
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(
        child: CustomPaint(
          painter: _BackgroundPainter(style.theme, style.brightness),
        ),
      ),
      child,
    ]);
  }
}

/// Fonds calculés point par point puis agrandis : certains pilotes graphiques
/// dessinent mal les dégradés.
class _Backdrops extends ChangeNotifier {
  static final instance = _Backdrops();
  static const _size = 96;

  final _images = <(AppTheme, Brightness), ui.Image?>{};

  /// null tant que l'image n'est pas prête.
  ui.Image? of(AppTheme theme, Brightness brightness) {
    final key = (theme, brightness);
    if (!_images.containsKey(key)) {
      _images[key] = null;
      ui.decodeImageFromPixels(
        _pixels(theme._palette(brightness)),
        _size,
        _size,
        ui.PixelFormat.rgba8888,
        (image) {
          _images[key] = image;
          notifyListeners();
        },
      );
    }
    return _images[key];
  }

  static Uint8List _pixels(_Palette palette) {
    final pixels = Uint8List(_size * _size * 4);
    for (var y = 0; y < _size; y++) {
      for (var x = 0; x < _size; x++) {
        final u = x / (_size - 1), v = y / (_size - 1);
        var color =
            Color.lerp(palette.background.first, palette.background.last, v)!;
        for (final (center, glow) in palette.glows) {
          final dx = u - (center.x + 1) / 2, dy = v - (center.y + 1) / 2;
          final fade = max(0.0, 1 - sqrt(dx * dx + dy * dy) / 0.85);
          color = Color.alphaBlend(
            glow.withValues(alpha: glow.a * fade * fade * (3 - 2 * fade)),
            color,
          );
        }
        final i = (y * _size + x) * 4;
        pixels[i] = (color.r * 255).round();
        pixels[i + 1] = (color.g * 255).round();
        pixels[i + 2] = (color.b * 255).round();
        pixels[i + 3] = 255;
      }
    }
    return pixels;
  }
}

class _BackgroundPainter extends CustomPainter {
  _BackgroundPainter(this.theme, this.brightness)
      : super(repaint: _Backdrops.instance);

  final AppTheme theme;
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final palette = theme._palette(brightness);
    final area = Offset.zero & size;
    canvas
      ..clipRect(area)
      ..drawRect(area, Paint()..color = palette.background.last);
    final image = _Backdrops.instance.of(theme, brightness);
    if (image != null) {
      canvas.drawImageRect(
        image,
        // Sans les bords, que l'agrandissement assombrirait.
        Rect.fromLTRB(1, 1, image.width - 1, image.height - 1),
        area,
        Paint()..filterQuality = FilterQuality.high,
      );
    }
    if (theme.grid) _paintGrid(canvas, size, palette.primary);
  }

  /// Sol quadrillé en perspective, jusqu'à un horizon lumineux.
  void _paintGrid(Canvas canvas, Size size, Color color) {
    final horizon = size.height * 0.62;
    final depth = size.height - horizon;
    final center = size.width / 2;
    final line = Paint()
      ..color = color.withValues(alpha: 0.22)
      ..strokeWidth = 1;
    final spacing = max(size.width, 600) / 14;
    for (var i = -24; i <= 24; i++) {
      canvas.drawLine(
        Offset(center + i * spacing * 0.18, horizon),
        Offset(center + i * spacing * 1.6, size.height),
        line,
      );
    }
    for (var i = 1; i <= 12; i++) {
      final y = horizon + depth * pow(i / 12, 2.4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    canvas
      ..drawLine(
        Offset(0, horizon),
        Offset(size.width, horizon),
        Paint()
          ..color = color.withValues(alpha: 0.5)
          ..strokeWidth = 5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      )
      ..drawLine(
        Offset(0, horizon),
        Offset(size.width, horizon),
        Paint()
          ..color = color.withValues(alpha: 0.7)
          ..strokeWidth = 1.2,
      );
  }

  @override
  bool shouldRepaint(_BackgroundPainter old) =>
      old.theme != theme || old.brightness != brightness;
}
