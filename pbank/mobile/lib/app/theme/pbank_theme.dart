import 'package:flutter/material.dart';

import '../../shared/ui/pbank_tokens.dart';

/// PBank Multi-Theme Engine (`Platinum Daylight`, `Obsidian Dark`, `True AMOLED`).
enum PBankThemeMode { platinumDaylight, obsidianDark, trueAmoled }

class PBankTheme {
  const PBankTheme._();

  static ThemeData build(PBankThemeMode mode, {double fontScale = 1.0}) {
    final palette = switch (mode) {
      PBankThemeMode.platinumDaylight => PBankPalette.platinumDaylight,
      PBankThemeMode.obsidianDark => PBankPalette.obsidianDark,
      PBankThemeMode.trueAmoled => PBankPalette.trueAmoled,
    };

    final brightness = palette.isDark ? Brightness.dark : Brightness.light;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Vazirmatn',
      scaffoldBackgroundColor: palette.canvas,
      dividerColor: palette.border,
      extensions: <ThemeExtension<dynamic>>[palette],
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: palette.pistachioFill,
        onPrimary: palette.pistachioOnFill,
        secondary: palette.pistachioInk,
        onSecondary: palette.surface,
        error: palette.danger,
        onError: Colors.white,
        surface: palette.surface,
        onSurface: palette.textPrimary,
        outline: palette.border,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.canvas,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 18 * fontScale,
          fontWeight: FontWeight.w700,
          color: palette.textPrimary,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.pistachioSoft,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? palette.pistachioInk : palette.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? palette.pistachioInk : palette.textSecondary,
          );
        }),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        modalBarrierColor: const Color(0x9E0B0D0C),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.subtle,
        labelStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 13.5,
          color: palette.textSecondary,
        ),
        hintStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 13.5,
          color: palette.textTertiary,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.pistachioInk, width: 1.5),
        ),
      ),
    );
  }
}
