import 'package:flutter/material.dart';

/// PBank Design System Tokens (`DESIGN.md` — Platinum Daylight, Obsidian Dark, True AMOLED).
///
/// Strictly enforces:
/// - Two-Register Pistachio Accent (`#A3E063` fill + `#0E2412` ink; `#215928` text on light / `#A8E66B` on dark)
/// - Brushed Metallic Platinum card gradient (`145deg: #252B27 -> #151917 -> #0E110F`)
/// - Hairline borders (`1px`), generous breathing room, minimum 12px font size, zero raw emojis.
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

  // True AMOLED
  static const Color amoledCanvas = Color(0xFF000000);

  // Two-Register Pistachio Accent
  static const Color pistachioFill = Color(0xFFA3E063);
  static const Color pistachioFillInk = Color(0xFF0E2412);
  static const Color pistachioInkLight = Color(0xFF215928);
  static const Color pistachioInkDark = Color(0xFFA8E66B);
  static const Color pistachioSoft = Color(0xFFEAF6DF);

  // Brushed Metallic Platinum
  static const LinearGradient platinumCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      Color(0xFF252B27),
      Color(0xFF151917),
      Color(0xFF0E110F),
    ],
  );
}

/// Primary 52px Pill CTA adhering to Platinum Daylight / Two-Register Pistachio contrast law.
class PBankPrimaryPillButton extends StatelessWidget {
  const PBankPrimaryPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.usePistachio = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool usePistachio;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = usePistachio
        ? PBankColors.pistachioFill
        : (isDark ? PBankColors.darkTextPrimary : PBankColors.lightTextPrimary);
    final fgColor = usePistachio
        ? PBankColors.pistachioFillInk
        : (isDark ? PBankColors.darkCanvas : PBankColors.lightSurface);

    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: const TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 18),
              const SizedBox(width: 8),
            ],
            Text(label),
          ],
        ),
      ),
    );
  }
}
