import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'bespoke_icons.dart';

export 'bespoke_icons.dart';

/// PBank Design System Tokens (`src/index.css` & `DESIGN.md` — Platinum Daylight, Obsidian Dark, True AMOLED).
class PBankColors {
  const PBankColors._();

  // Platinum Daylight (Light — 2026 Quiet Luxury Porcelain)
  static const Color lightCanvas = Color(0xFFF4F6F3);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceMuted = Color(0xFFF3F6F3);
  static const Color lightBorder = Color(0xFFE5EAE3);
  static const Color lightTextPrimary = Color(0xFF0E1410);
  static const Color lightTextSecondary = Color(0xFF515B54);
  static const Color lightTextMuted = Color(0xFF707B74);

  // Obsidian Dark
  static const Color darkCanvas = Color(0xFF0A0D0B);
  static const Color darkSurface = Color(0xFF131815);
  static const Color darkSurfaceMuted = Color(0xFF1C231F);
  static const Color darkBorder = Color(0xFF232B26);
  static const Color darkTextPrimary = Color(0xFFF3F5F2);
  static const Color darkTextSecondary = Color(0xFF9EA9A1);
  static const Color darkTextMuted = Color(0xFF7A867E);

  // True AMOLED
  static const Color amoledCanvas = Color(0xFF000000);
  static const Color amoledSurface = Color(0xFF0C0F0D);

  // Two-Register Pistachio Accent (WCAG AAA calibrated)
  static const Color pistachioFill = Color(0xFF9FE870);
  static const Color pistachioFillDark = Color(0xFFA6EE76);
  static const Color pistachioFillInk = Color(0xFF0F2612);
  static const Color pistachioInkLight = Color(0xFF1D5724);
  static const Color pistachioInkDark = Color(0xFFA6EE76);
  static const Color pistachioSoft = Color(0xFFEAF6DF);
  static const Color pistachioSoftDark = Color(0x22A6EE76);

  // Semantic Status
  static const Color dangerLight = Color(0xFFB91C1C);
  static const Color dangerSoftLight = Color(0xFFFEECEC);
  static const Color dangerDark = Color(0xFFF87171);
  static const Color dangerSoftDark = Color(0x24F87171);
  static const Color warningLight = Color(0xFF925400);
  static const Color warningSoftLight = Color(0xFFFEF4E4);
  static const Color warningDark = Color(0xFFFBBF24);
  static const Color warningSoftDark = Color(0x24FBBF24);

  // Brushed Metallic Platinum
  static const LinearGradient platinumCardGradient = LinearGradient(
    begin: Alignment(-0.85, -0.9),
    end: Alignment(0.85, 0.9),
    colors: <Color>[
      Color(0xFF272E2A),
      Color(0xFF161B18),
      Color(0xFF0D100E),
    ],
    stops: <double>[0.0, 0.50, 1.0],
  );

  // Royal Gold Receipt Gradient (`HomeTab.tsx` VIP Receipt)
  static const LinearGradient royalGoldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      Color(0xFF1A1712),
      Color(0xFF141816),
      Color(0xFF121614),
    ],
  );
}

@immutable
class PBankPalette extends ThemeExtension<PBankPalette> {
  const PBankPalette({
    required this.isDark,
    required this.isAmoled,
    required this.canvas,
    required this.surface,
    required this.subtle,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.pistachioFill,
    required this.pistachioOnFill,
    required this.pistachioInk,
    required this.pistachioSoft,
    required this.danger,
    required this.dangerSoft,
    required this.warning,
    required this.warningSoft,
  });

  final bool isDark;
  final bool isAmoled;
  final Color canvas;
  final Color surface;
  final Color subtle;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color pistachioFill;
  final Color pistachioOnFill;
  final Color pistachioInk;
  final Color pistachioSoft;
  final Color danger;
  final Color dangerSoft;
  final Color warning;
  final Color warningSoft;

  static const PBankPalette platinumDaylight = PBankPalette(
    isDark: false,
    isAmoled: false,
    canvas: PBankColors.lightCanvas,
    surface: PBankColors.lightSurface,
    subtle: PBankColors.lightSurfaceMuted,
    border: PBankColors.lightBorder,
    textPrimary: PBankColors.lightTextPrimary,
    textSecondary: PBankColors.lightTextSecondary,
    textTertiary: PBankColors.lightTextMuted,
    pistachioFill: PBankColors.pistachioFill,
    pistachioOnFill: PBankColors.pistachioFillInk,
    pistachioInk: PBankColors.pistachioInkLight,
    pistachioSoft: PBankColors.pistachioSoft,
    danger: PBankColors.dangerLight,
    dangerSoft: PBankColors.dangerSoftLight,
    warning: PBankColors.warningLight,
    warningSoft: PBankColors.warningSoftLight,
  );

  static const PBankPalette obsidianDark = PBankPalette(
    isDark: true,
    isAmoled: false,
    canvas: PBankColors.darkCanvas,
    surface: PBankColors.darkSurface,
    subtle: PBankColors.darkSurfaceMuted,
    border: PBankColors.darkBorder,
    textPrimary: PBankColors.darkTextPrimary,
    textSecondary: PBankColors.darkTextSecondary,
    textTertiary: PBankColors.darkTextMuted,
    pistachioFill: PBankColors.pistachioFillDark,
    pistachioOnFill: Color(0xFF0B1F0E),
    pistachioInk: PBankColors.pistachioInkDark,
    pistachioSoft: PBankColors.pistachioSoftDark,
    danger: PBankColors.dangerDark,
    dangerSoft: PBankColors.dangerSoftDark,
    warning: PBankColors.warningDark,
    warningSoft: PBankColors.warningSoftDark,
  );

  static const PBankPalette trueAmoled = PBankPalette(
    isDark: true,
    isAmoled: true,
    canvas: PBankColors.amoledCanvas,
    surface: PBankColors.amoledSurface,
    subtle: Color(0xFF141916),
    border: Color(0x24A8E66B),
    textPrimary: PBankColors.darkTextPrimary,
    textSecondary: PBankColors.darkTextSecondary,
    textTertiary: PBankColors.darkTextMuted,
    pistachioFill: PBankColors.pistachioFillDark,
    pistachioOnFill: Color(0xFF0B1F0E),
    pistachioInk: PBankColors.pistachioInkDark,
    pistachioSoft: PBankColors.pistachioSoftDark,
    danger: PBankColors.dangerDark,
    dangerSoft: PBankColors.dangerSoftDark,
    warning: PBankColors.warningDark,
    warningSoft: PBankColors.warningSoftDark,
  );

  static PBankPalette of(BuildContext context) {
    return Theme.of(context).extension<PBankPalette>() ?? platinumDaylight;
  }

  Color get dangerRed => danger;

  @override
  PBankPalette copyWith({
    bool? isDark,
    bool? isAmoled,
    Color? canvas,
    Color? surface,
    Color? subtle,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? pistachioFill,
    Color? pistachioOnFill,
    Color? pistachioInk,
    Color? pistachioSoft,
    Color? danger,
    Color? dangerSoft,
    Color? warning,
    Color? warningSoft,
  }) {
    return PBankPalette(
      isDark: isDark ?? this.isDark,
      isAmoled: isAmoled ?? this.isAmoled,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      subtle: subtle ?? this.subtle,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      pistachioFill: pistachioFill ?? this.pistachioFill,
      pistachioOnFill: pistachioOnFill ?? this.pistachioOnFill,
      pistachioInk: pistachioInk ?? this.pistachioInk,
      pistachioSoft: pistachioSoft ?? this.pistachioSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
    );
  }

  @override
  PBankPalette lerp(ThemeExtension<PBankPalette>? other, double t) {
    if (other is! PBankPalette) return this;
    return PBankPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      isAmoled: t < 0.5 ? isAmoled : other.isAmoled,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      pistachioFill: Color.lerp(pistachioFill, other.pistachioFill, t)!,
      pistachioOnFill: Color.lerp(pistachioOnFill, other.pistachioOnFill, t)!,
      pistachioInk: Color.lerp(pistachioInk, other.pistachioInk, t)!,
      pistachioSoft: Color.lerp(pistachioSoft, other.pistachioSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
    );
  }
}

/// `.pbank-surface-card` — 2026 Quiet Luxury Porcelain Surface with whisper-soft ambient elevation.
class PBankSurfaceCard extends StatelessWidget {
  const PBankSurfaceCard({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.padding,
    this.surfaceColor,
    this.onTap,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? surfaceColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final radius = BorderRadius.circular(borderRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: p.isDark
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x0A0E1711),
                  blurRadius: 18,
                  offset: Offset(0, 5),
                ),
                BoxShadow(
                  color: Color(0x050E1711),
                  blurRadius: 3,
                  offset: Offset(0, 1),
                ),
              ],
      ),
      child: Material(
        color: surfaceColor ?? p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: p.isDark ? p.border : p.border.withValues(alpha: 0.72),
            width: p.isDark ? 1.0 : 0.75,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: padding != null ? Padding(padding: padding!, child: child) : child,
              )
            : (padding != null ? Padding(padding: padding!, child: child) : child),
      ),
    );
  }
}

/// Clean 2026 standalone InputDecoration builder (single hairline resting border + crisp pistachio focus ring).
class PBankInputDecoration {
  const PBankInputDecoration._();

  static InputDecoration filled(
    PBankPalette p, {
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    double radius = 14,
    Color? fillColor,
    EdgeInsetsGeometry contentPadding = const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
  }) {
    final shape = OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: p.border.withValues(alpha: 0.85)),
    );
    return InputDecoration(
      hintText: hintText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: fillColor ?? p.subtle,
      isDense: true,
      contentPadding: contentPadding,
      hintStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        fontSize: 13.5,
        color: p.textTertiary,
      ),
      border: shape,
      enabledBorder: shape,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: p.pistachioInk, width: 1.5),
      ),
    );
  }
}

/// `.pbank-platinum-card` (`src/index.css`) — Sculpted Obsidian Platinum without muddy shadow bleed
class PBankPlatinumCard extends StatelessWidget {
  const PBankPlatinumCard({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.padding,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final box = DecoratedBox(
      decoration: BoxDecoration(
        gradient: PBankColors.platinumCardGradient,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? const Color(0x30EBF2EC),
          width: 0.9,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x2E090D0A),
            blurRadius: 18,
            offset: Offset(0, 7),
          ),
          BoxShadow(
            color: Color(0x16090D0A),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        splashColor: const Color(0x1FA8E66B),
        highlightColor: const Color(0x12FFFFFF),
        child: box,
      ),
    );
  }
}

/// Primary Pill CTA (`.pbank-btn-primary` / `.pbank-btn-secondary` in `src/index.css`).
class PBankPrimaryPillButton extends StatelessWidget {
  const PBankPrimaryPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.leadingWidget,
    this.usePistachio = false,
    this.height = 54,
    this.fontSize = 15,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? leadingWidget;
  final bool usePistachio;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final bgColor = usePistachio ? p.pistachioFill : p.surface;
    final fgColor = usePistachio ? p.pistachioOnFill : p.textPrimary;
    final enforcedHeight = height < 44 ? 44.0 : height;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: onPressed == null
            ? const <BoxShadow>[]
            : (usePistachio
                ? <BoxShadow>[
                    BoxShadow(
                      color: p.isDark
                          ? const Color(0x2CA6EE76)
                          : const Color(0x467ECB3C),
                      blurRadius: 18,
                      offset: const Offset(0, 7),
                    ),
                  ]
                : (p.isDark
                    ? const <BoxShadow>[]
                    : const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x0B0E1711),
                          blurRadius: 14,
                          offset: Offset(0, 4),
                        ),
                      ])),
      ),
      child: SizedBox(
        height: enforcedHeight,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: bgColor,
            foregroundColor: fgColor,
            disabledBackgroundColor: usePistachio
                ? p.pistachioFill.withValues(alpha: 0.38)
                : p.subtle,
            disabledForegroundColor: usePistachio
                ? p.pistachioOnFill.withValues(alpha: 0.55)
                : p.textTertiary,
            elevation: 0,
            shadowColor: Colors.transparent,
            side: usePistachio
                ? BorderSide(color: p.pistachioOnFill.withValues(alpha: 0.06), width: 0.8)
                : BorderSide(
                    color: p.isDark ? p.border : p.border.withValues(alpha: 0.8),
                    width: p.isDark ? 1.0 : 0.75,
                  ),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            textStyle: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (leadingWidget != null) ...<Widget>[
                leadingWidget!,
                const SizedBox(width: 8),
              ] else if (icon != null) ...<Widget>[
                Icon(icon, size: 19),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 44x44+ Circular Architectural Platinum Icon Button (guarantees >=44x44 ergonomic tap target).
class PBankCircleIconButton extends StatelessWidget {
  const PBankCircleIconButton({
    super.key,
    required this.onTap,
    required this.child,
    this.tooltip,
    this.semanticLabel,
    this.size = 44,
    this.backgroundColor,
    this.borderColor,
  });

  final VoidCallback onTap;
  final Widget child;
  final String? tooltip;
  final String? semanticLabel;
  final double size;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final label = tooltip ?? semanticLabel;
    final visualSize = size < 40 ? 40.0 : size;
    final hitSize = visualSize < 44 ? 44.0 : visualSize;
    final button = SizedBox(
      width: hitSize,
      height: hitSize,
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: p.isDark
                ? const <BoxShadow>[]
                : const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x0A0E1711),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
          ),
          child: Material(
            color: backgroundColor ?? p.surface,
            shape: CircleBorder(
              side: BorderSide(
                color: borderColor ??
                    (p.isDark ? p.border : p.border.withValues(alpha: 0.78)),
                width: p.isDark ? 1.0 : 0.75,
              ),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: visualSize,
                height: visualSize,
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
    if (label == null) return button;
    return Tooltip(message: label, child: button);
  }
}

/// Bespoke PBank Vault Monogram rendering the exact `PBankVaultHeroSvg` from `BespokeIcons.tsx`.
class PBankVaultMonogram extends StatelessWidget {
  const PBankVaultMonogram({
    super.key,
    this.size = 128,
    this.darkSurface = true,
  });

  final double size;
  final bool darkSurface;

  @override
  Widget build(BuildContext context) {
    return PBankVaultHeroSvg(size: size);
  }
}

/// Deterministic 25x25 Version-2 QR Code Matrix Painter with Quiet Luxury framing & PBank Khorasan Seal.
class PBankQrCodeGraphic extends StatelessWidget {
  const PBankQrCodeGraphic({
    super.key,
    required this.payload,
    this.size = 204,
  });

  final String payload;
  final double size;

  @override
  Widget build(BuildContext context) {
    final badgeSize = (size - 34) * (54 / 250);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFD5DFD3), width: 1.2),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x120E1711),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          CustomPaint(
            size: Size.square(size - 30),
            painter: _WebExactQrPainter(payload: payload),
          ),
          // Sculpted Khorasan Royal Seal in Center of QR
          Container(
            width: badgeSize + 8,
            height: badgeSize + 8,
            padding: const EdgeInsets.all(3.5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x180E1711),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    Color(0xFF19261D),
                    Color(0xFF0C130E),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF84D650), width: 1.2),
              ),
              alignment: Alignment.center,
              child: const Text(
                'پ',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFA8E66B),
                  height: 1.0,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WebExactQrPainter extends CustomPainter {
  _WebExactQrPainter({required this.payload});

  final String payload;
  static const int _grid = 25;

  bool _inFinderZone(int r, int c) {
    return (r <= 7 && c <= 7) || (r <= 7 && c >= _grid - 8) || (r >= _grid - 8 && c <= 7);
  }

  void _drawFinder(
    Canvas canvas,
    double unit,
    double x,
    double y,
    Paint outerStroke,
    Paint innerCoreFill,
    Paint innerRingStroke,
  ) {
    // Outer sculpted squircle ring
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x * unit, y * unit, 60 * unit, 60 * unit),
        Radius.circular(16 * unit),
      ),
      outerStroke,
    );
    // Subtle inner pistachio-emerald halo
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH((x + 9) * unit, (y + 9) * unit, 42 * unit, 42 * unit),
        Radius.circular(11 * unit),
      ),
      innerRingStroke,
    );
    // Deep emerald-obsidian jewel core
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH((x + 15) * unit, (y + 15) * unit, 30 * unit, 30 * unit),
        Radius.circular(8.5 * unit),
      ),
      innerCoreFill,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 250.0;
    final darkObsidianPaint = Paint()..color = const Color(0xFF0E1911);
    final emeraldDotPaint = Paint()..color = const Color(0xFF1F5D2B);
    final finderStroke = Paint()
      ..color = const Color(0xFF0E1911)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.5 * unit;
    final finderCoreFill = Paint()..color = const Color(0xFF1E5B2A);
    final finderInnerHalo = Paint()
      ..color = const Color(0x387FD547)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * unit;

    _drawFinder(canvas, unit, 5, 5, finderStroke, finderCoreFill, finderInnerHalo);
    _drawFinder(canvas, unit, 185, 5, finderStroke, finderCoreFill, finderInnerHalo);
    _drawFinder(canvas, unit, 5, 185, finderStroke, finderCoreFill, finderInnerHalo);

    // Exact FNV-1a + xorshift PRNG from `generateDynamicQrModules`
    var state = 2166136261;
    for (var i = 0; i < payload.length; i++) {
      state ^= payload.codeUnitAt(i);
      state = (state * 16777619) & 0xFFFFFFFF;
    }

    bool nextBit(int r, int c) {
      state ^= (state << 13) & 0xFFFFFFFF;
      state ^= state >>> 17;
      state ^= (state << 5) & 0xFFFFFFFF;
      final mixed = (state ^
              (((r + 3) * 2654435761) & 0xFFFFFFFF) ^
              (((c + 7) * 2246822519) & 0xFFFFFFFF)) &
          0xFFFFFFFF;
      return (mixed % 100) < 52;
    }

    for (var r = 0; r < _grid; r++) {
      for (var c = 0; c < _grid; c++) {
        if (_inFinderZone(r, c) || (r >= 9 && r <= 15 && c >= 9 && c <= 15)) {
          continue;
        }
        bool dark;
        final isAlignmentEye = r >= 16 && r <= 20 && c >= 16 && c <= 20;
        if (isAlignmentEye) {
          final maxD = math.max((r - 18).abs(), (c - 18).abs());
          dark = maxD == 2 || maxD == 0;
        } else if (r == 6 || c == 6) {
          dark = (r + c).isEven;
        } else if (r == _grid - 8 && c == 8) {
          dark = true;
        } else {
          dark = nextBit(r, c);
        }

        if (dark) {
          final distCenter = math.sqrt(math.pow(r - 12.0, 2) + math.pow(c - 12.0, 2));
          final useEmeraldAccent = isAlignmentEye || distCenter < 6.2;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH((c * 10 + 1.1) * unit, (r * 10 + 1.1) * unit, 7.8 * unit, 7.8 * unit),
              Radius.circular(3.3 * unit),
            ),
            useEmeraldAccent ? emeraldDotPaint : darkObsidianPaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WebExactQrPainter oldDelegate) => oldDelegate.payload != payload;
}

/// Concentric `3-1-4` Weekly Pulse Progress Rings.
class PBankPulse314Rings extends StatelessWidget {
  const PBankPulse314Rings({
    super.key,
    required this.actionsProgress,
    required this.habitProgress,
    required this.networkProgress,
    this.size = 96,
    this.onDarkSurface = false,
  });

  final double actionsProgress;
  final double habitProgress;
  final double networkProgress;
  final double size;
  final bool onDarkSurface;

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final useDarkStyle = onDarkSurface || p.isDark;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _Pulse314Painter(
          r1: actionsProgress.clamp(0.0, 1.0),
          r2: habitProgress.clamp(0.0, 1.0),
          r3: networkProgress.clamp(0.0, 1.0),
          trackColor: useDarkStyle ? const Color(0xFF2B352E) : p.subtle,
          ringColors: useDarkStyle
              ? const <Color>[
                  Color(0xFFA6EE76),
                  Color(0xFF63D16A),
                  Color(0xFF3E9455),
                ]
              : <Color>[
                  p.pistachioFill,
                  p.pistachioInk,
                  p.pistachioInk.withValues(alpha: 0.45),
                ],
        ),
        child: Center(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '۳.۱۴',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: (size * 0.16).clamp(10.5, 14.0),
                height: 1.0,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
                color: useDarkStyle ? const Color(0xFFF3F5F2) : p.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pulse314Painter extends CustomPainter {
  const _Pulse314Painter({
    required this.r1,
    required this.r2,
    required this.r3,
    required this.trackColor,
    required this.ringColors,
  });

  final double r1;
  final double r2;
  final double r3;
  final Color trackColor;
  final List<Color> ringColors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = (size.width * 0.064).clamp(3.6, 6.2);
    final ringPitch = stroke * 1.62;
    final outerRadius = (size.width / 2) - (stroke / 2) - 1.0;
    final radii = <double>[
      outerRadius,
      (outerRadius - ringPitch).clamp(6.0, outerRadius),
      (outerRadius - (ringPitch * 2)).clamp(6.0, outerRadius),
    ];
    final values = <double>[r1, r2, r3];

    for (var i = 0; i < 3; i++) {
      final trackPaint = Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      canvas.drawCircle(center, radii[i], trackPaint);

      if (values[i] > 0) {
        final arcPaint = Paint()
          ..color = ringColors[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radii[i]),
          -math.pi / 2,
          2 * math.pi * values[i],
          false,
          arcPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Pulse314Painter old) =>
      old.r1 != r1 || old.r2 != r2 || old.r3 != r3 || old.trackColor != trackColor;
}

/// Ergonomic Thumb-Zone 3x4 Banking Keypad (`OnboardingFlow.tsx` / `SendModal.tsx`).
class PBankNumericKeypad extends StatelessWidget {
  const PBankNumericKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.leftActionIcon,
    this.leftActionLabel,
    this.onLeftAction,
    this.usePersianLabels = false,
    this.frameless = false,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final IconData? leftActionIcon;
  final String? leftActionLabel;
  final VoidCallback? onLeftAction;
  final bool usePersianLabels;
  final bool frameless;

  static const Map<String, String> _faMap = <String, String>{
    '0': '۰',
    '1': '۱',
    '2': '۲',
    '3': '۳',
    '4': '۴',
    '5': '۵',
    '6': '۶',
    '7': '۷',
    '8': '۸',
    '9': '۹',
  };

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    const rows = <List<String>>[
      <String>['1', '2', '3'],
      <String>['4', '5', '6'],
      <String>['7', '8', '9'],
    ];

    Widget buildKey({required Widget child, VoidCallback? onTap}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Material(
            color: frameless ? Colors.transparent : p.subtle,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: SizedBox(
                height: 48,
                child: Center(child: child),
              ),
            ),
          ),
        ),
      );
    }

    String labelFor(String d) => usePersianLabels ? (_faMap[d] ?? d) : d;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final row in rows)
            Row(
              children: row
                  .map(
                    (String d) => buildKey(
                      onTap: () => onDigit(d),
                      child: Text(
                        labelFor(d),
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: usePersianLabels ? 23 : 20,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          Row(
            children: <Widget>[
              if (leftActionLabel != null && onLeftAction != null)
                buildKey(
                  onTap: onLeftAction,
                  child: Text(
                    leftActionLabel!,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                )
              else if (leftActionIcon != null && onLeftAction != null)
                buildKey(
                  onTap: onLeftAction,
                  child: Icon(leftActionIcon, color: p.pistachioInk, size: 22),
                )
              else
                const Expanded(child: SizedBox(height: 48)),
              buildKey(
                onTap: () => onDigit('0'),
                child: Text(
                  labelFor('0'),
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: usePersianLabels ? 23 : 20,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ),
              buildKey(
                onTap: onBackspace,
                child: Icon(Icons.backspace_outlined, color: p.textPrimary, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
