import 'package:flutter/material.dart';

import '../../shared/ui/pbank_tokens.dart';

/// PBank Multi-Theme Engine (`Platinum Daylight`, `Obsidian Dark`, `True AMOLED`).
enum PBankThemeMode { platinumDaylight, obsidianDark, trueAmoled }

class PBankTheme {
  const PBankTheme._();

  static ThemeData build(PBankThemeMode mode) {
    switch (mode) {
      case PBankThemeMode.platinumDaylight:
        return ThemeData(
          useMaterial3: true,
          brightness: Brightness.light,
          fontFamily: 'Vazirmatn',
          scaffoldBackgroundColor: PBankColors.lightCanvas,
          colorScheme: const ColorScheme.light(
            primary: PBankColors.pistachioFill,
            onPrimary: PBankColors.pistachioFillInk,
            surface: PBankColors.lightSurface,
            onSurface: PBankColors.lightTextPrimary,
            outline: PBankColors.lightBorder,
          ),
        );
      case PBankThemeMode.obsidianDark:
        return ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          fontFamily: 'Vazirmatn',
          scaffoldBackgroundColor: PBankColors.darkCanvas,
          colorScheme: const ColorScheme.dark(
            primary: PBankColors.pistachioFill,
            onPrimary: PBankColors.pistachioFillInk,
            surface: PBankColors.darkSurface,
            onSurface: PBankColors.darkTextPrimary,
            outline: PBankColors.darkBorder,
          ),
        );
      case PBankThemeMode.trueAmoled:
        return ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          fontFamily: 'Vazirmatn',
          scaffoldBackgroundColor: PBankColors.amoledCanvas,
          colorScheme: const ColorScheme.dark(
            primary: PBankColors.pistachioFill,
            onPrimary: PBankColors.pistachioFillInk,
            surface: PBankColors.amoledCanvas,
            onSurface: PBankColors.darkTextPrimary,
            outline: PBankColors.darkBorder,
          ),
        );
    }
  }
}
