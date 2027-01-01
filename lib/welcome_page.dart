// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter/material.dart';

import 'l10n.dart';
import 'themes.dart';

enum Service {
  jellyfin('Jellyfin', Icons.movie_outlined),
  navidrome('Navidrome', Icons.library_music_outlined),
  xtream('Xtream', Icons.live_tv);

  const Service(this.label, this.icon);
  final String label;
  final IconData icon;

  String get description => switch (this) {
        jellyfin => tr.jellyfinSubtitle,
        navidrome => tr.navidromeSubtitle,
        xtream => tr.xtreamSubtitle,
      };
}

/// Premier écran : choix du service.
class WelcomePage extends StatelessWidget {
  const WelcomePage({
    super.key,
    required this.accounts,
    required this.onSelect,
    this.onSettings,
  });

  /// Nom du compte de chaque service déjà configuré.
  final Map<Service, String> accounts;
  final ValueChanged<Service> onSelect;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        return Stack(fit: StackFit.expand, children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset(
                    'branding/logo.png',
                    width: 72,
                    height: 72,
                    filterQuality: FilterQuality.medium,
                  ),
                  const SizedBox(width: 16),
                  Flexible(
                      child: FittedBox(
                          child: Text(
                    'RATEL',
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3,
                      color: RatelStyle.of(context).theme.glow
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface,
                    ),
                  ))),
                ]),
                const SizedBox(height: 28),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    for (final service in Service.values)
                      _ServiceCard(
                        service: service,
                        account: accounts[service],
                        wide: wide,
                        onTap: () => onSelect(service),
                      ),
                  ],
                ),
              ]),
            ),
          ),
          if (onSettings != null)
            PositionedDirectional(
              top: 8,
              end: 8,
              child: IconButton(
                tooltip: tr.settings,
                onPressed: onSettings,
                icon: const Icon(Icons.settings_outlined),
              ),
            ),
        ]);
      },
    );
  }
}

class _ServiceCard extends StatefulWidget {
  const _ServiceCard({
    required this.service,
    required this.account,
    required this.wide,
    required this.onTap,
  });

  final Service service;
  final String? account;
  final bool wide;
  final VoidCallback onTap;

  @override
  State<_ServiceCard> createState() => _ServiceCardState();
}

class _ServiceCardState extends State<_ServiceCard> {
  bool _active = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final service = widget.service;
    // Une nuance propre à chaque service, tirée du thème.
    final accent = Color.lerp(
      colors.primary,
      colors.tertiary,
      service.index / (Service.values.length - 1),
    )!;
    final badge = Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          RatelStyle.of(context).theme.radius,
        ),
        color: accent.withValues(alpha: 0.18),
      ),
      child: Icon(service.icon, size: 34, color: accent),
    );
    final texts = [
      Text(service.label, style: theme.textTheme.titleLarge),
      Text(
        service.description,
        style: theme.textTheme.bodyMedium
            ?.copyWith(color: colors.onSurfaceVariant),
      ),
      const SizedBox(height: 6),
      Text(
        widget.account ?? tr.notConnected,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: widget.account == null ? colors.onSurfaceVariant : accent,
          fontWeight: FontWeight.w700,
        ),
      ),
    ];
    return SizedBox(
      width: widget.wide ? 220 : 340,
      child: AnimatedScale(
        scale: _active ? 1.04 : 1,
        duration: const Duration(milliseconds: 140),
        child: Card(
          clipBehavior: Clip.antiAlias,
          margin: EdgeInsets.zero,
          child: InkWell(
            autofocus: service == Service.values.first,
            onTap: widget.onTap,
            onHover: (value) => setState(() => _active = value),
            onFocusChange: (value) => setState(() => _active = value),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: widget.wide
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [badge, const SizedBox(height: 18), ...texts],
                    )
                  : Row(children: [
                      badge,
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: texts,
                        ),
                      ),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}
