import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'bespoke_icons.dart';

export 'bespoke_icons.dart';

/// PBank Design System Tokens (`src/index.css` & `DESIGN.md` — Platinum Daylight, Obsidian Dark, True AMOLED).
class PBankColors {
  const PBankColors._();

  // Platinum Daylight (Light)
  static const Color lightCanvas = Color(0xFFF4F5F3);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceMuted = Color(0xFFECEEEB);
  static const Color lightBorder = Color(0xFFDCE0DA);
  static const Color lightTextPrimary = Color(0xFF111512);
  static const Color lightTextSecondary = Color(0xFF505A53);
  static const Color lightTextMuted = Color(0xFF66716A);

  // Obsidian Dark
  static const Color darkCanvas = Color(0xFF0B0D0C);
  static const Color darkSurface = Color(0xFF141816);
  static const Color darkSurfaceMuted = Color(0xFF1C221F);
  static const Color darkBorder = Color(0xFF272F2A);
  static const Color darkTextPrimary = Color(0xFFF3F5F2);
  static const Color darkTextSecondary = Color(0xFF9EA9A1);
  static const Color darkTextMuted = Color(0xFF7A867E);

  // True AMOLED (`html.amoled` in `src/index.css`)
  static const Color amoledCanvas = Color(0xFF000000);
  static const Color amoledSurface = Color(0xFF0C0F0D);

  // Two-Register Pistachio Accent
  static const Color pistachioFill = Color(0xFFA3E063);
  static const Color pistachioFillDark = Color(0xFFA8E66B);
  static const Color pistachioFillInk = Color(0xFF0E2412);
  static const Color pistachioInkLight = Color(0xFF215928);
  static const Color pistachioInkDark = Color(0xFFA8E66B);
  static const Color pistachioSoft = Color(0xFFEAF6DF);
  static const Color pistachioSoftDark = Color(0x24A8E66B);

  // Semantic Status
  static const Color dangerLight = Color(0xFFB91C1C);
  static const Color dangerSoftLight = Color(0xFFFEECEC);
  static const Color dangerDark = Color(0xFFF87171);
  static const Color dangerSoftDark = Color(0x24F87171);
  static const Color warningLight = Color(0xFF925400);
  static const Color warningSoftLight = Color(0xFFFEF4E4);
  static const Color warningDark = Color(0xFFFBBF24);
  static const Color warningSoftDark = Color(0x24FBBF24);

  // Brushed Metallic Platinum (`.pbank-platinum-card` in `src/index.css`)
  static const LinearGradient platinumCardGradient = LinearGradient(
    begin: Alignment(-0.82, -0.82),
    end: Alignment(0.82, 0.82),
    colors: <Color>[
      Color(0xFF252B27),
      Color(0xFF151917),
      Color(0xFF0E110F),
    ],
    stops: <double>[0.0, 0.52, 1.0],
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

/// `.pbank-surface-card` (`src/index.css`)
class PBankSurfaceCard extends StatelessWidget {
  const PBankSurfaceCard({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.padding,
    this.onTap,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final radius = BorderRadius.circular(borderRadius);
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: padding != null ? Padding(padding: padding!, child: child) : child,
            )
          : (padding != null ? Padding(padding: padding!, child: child) : child),
    );
  }
}

/// `.pbank-platinum-card` (`src/index.css`)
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
          color: borderColor ?? const Color(0x24EBF2EC),
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x730B0D0C),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );
    if (onTap == null) return box;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: box,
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
    this.height = 52,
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

    return SizedBox(
      height: height,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          disabledBackgroundColor: p.pistachioFill.withValues(alpha: 0.4),
          disabledForegroundColor: p.pistachioOnFill.withValues(alpha: 0.6),
          elevation: 0,
          side: usePistachio ? BorderSide.none : BorderSide(color: p.border),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          textStyle: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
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
              Icon(icon, size: 18),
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
    );
  }
}

/// 44x44 Circular Architectural Platinum Icon Button (`w-11 h-11 rounded-full` in `App.tsx` & `HomeTab.tsx`).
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
    final button = Material(
      color: backgroundColor ?? p.surface,
      shape: CircleBorder(
        side: BorderSide(color: borderColor ?? p.border),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(child: child),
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

/// Deterministic 25x25 Version-2 QR Code Matrix Painter matching `ReceiveModal.tsx` & `premiumUtils.ts`.
class PBankQrCodeGraphic extends StatelessWidget {
  const PBankQrCodeGraphic({
    super.key,
    required this.payload,
    this.size = 196,
  });

  final String payload;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xCCDCE0DA)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          CustomPaint(
            size: Size.square(size - 28),
            painter: _WebExactQrPainter(payload: payload),
          ),
          Container(
            width: (size - 28) * (48 / 250),
            height: (size - 28) * (48 / 250),
            decoration: BoxDecoration(
              color: const Color(0xFF111512),
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: const Text(
              'P',
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Color(0xFFA8E66B),
                height: 1.0,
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

  void _drawFinder(Canvas canvas, double unit, double x, double y, Paint stroke, Paint fill) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x * unit, y * unit, 60 * unit, 60 * unit),
        Radius.circular(14 * unit),
      ),
      stroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH((x + 15) * unit, (y + 15) * unit, 30 * unit, 30 * unit),
        Radius.circular(7 * unit),
      ),
      fill,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 250.0;
    final fillPaint = Paint()..color = const Color(0xFF111512);
    final finderStroke = Paint()
      ..color = const Color(0xFF111512)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10 * unit;

    _drawFinder(canvas, unit, 5, 5, finderStroke, fillPaint);
    _drawFinder(canvas, unit, 185, 5, finderStroke, fillPaint);
    _drawFinder(canvas, unit, 5, 185, finderStroke, fillPaint);

    // Exact FNV-1a + xorshift PRNG from `generateDynamicQrModules` in `src/utils/premiumUtils.ts`
    var state = 2166136261;
    for (var i = 0; i < payload.length; i++) {
      state ^= payload.codeUnitAt(i);
      state = (state * 16777619) & 0xFFFFFFFF;
    }

    bool nextBit(int r, int c) {
      state ^= (state << 13) & 0xFFFFFFFF;
      state ^= state >>> 17;
      state ^= (state << 5) & 0xFFFFFFFF;
      final mixed = (state ^ (((r + 3) * 2654435761) & 0xFFFFFFFF) ^ (((c + 7) * 2246822519) & 0xFFFFFFFF)) & 0xFFFFFFFF;
      return (mixed % 100) < 52;
    }

    for (var r = 0; r < _grid; r++) {
      for (var c = 0; c < _grid; c++) {
        if (_inFinderZone(r, c) || (r >= 10 && r <= 14 && c >= 10 && c <= 14)) {
          continue;
        }
        bool dark;
        if (r >= 16 && r <= 20 && c >= 16 && c <= 20) {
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
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH((c * 10 + 1) * unit, (r * 10 + 1) * unit, 8 * unit, 8 * unit),
              Radius.circular(2.4 * unit),
            ),
            fillPaint,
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
  });

  final double actionsProgress;
  final double habitProgress;
  final double networkProgress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _Pulse314Painter(
          r1: actionsProgress.clamp(0.0, 1.0),
          r2: habitProgress.clamp(0.0, 1.0),
          r3: networkProgress.clamp(0.0, 1.0),
          trackColor: p.subtle,
          primaryColor: p.pistachioFill,
          secondaryColor: p.pistachioInk,
        ),
        child: Center(
          child: Text(
            '۳·۱·۴',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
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
    required this.primaryColor,
    required this.secondaryColor,
  });

  final double r1;
  final double r2;
  final double r3;
  final Color trackColor;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 7.0;
    final radii = <double>[size.width / 2 - 5, size.width / 2 - 15, size.width / 2 - 25];
    final values = <double>[r1, r2, r3];
    final colors = <Color>[primaryColor, secondaryColor, primaryColor.withValues(alpha: 0.78)];

    for (var i = 0; i < 3; i++) {
      final trackPaint = Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      canvas.drawCircle(center, radii[i], trackPaint);

      if (values[i] > 0) {
        final arcPaint = Paint()
          ..color = colors[i]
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
                          fontWeight: FontWeight.w800,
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
                      fontWeight: FontWeight.w700,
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
                    fontWeight: FontWeight.w800,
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
