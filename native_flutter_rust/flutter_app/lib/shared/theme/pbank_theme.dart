// FSD Layer: shared/config/theme
// Flutter 3.29 Impeller Engine — Tonkeeper-Inspired AMOLED Dark & Light Theme Tokens (Chapter 9)

import 'package:flutter/material.dart';

class PBankColors {
  // AMOLED Dark Mode Tokens
  static const Color bgPrimaryDark = Color(0xFF0E0B18);
  static const Color bgCardDark = Color(0xFF17132A);
  static const Color bgElevatedDark = Color(0xFF211C38);
  static const Color textPrimaryDark = Color(0xFFF7F5FF);
  static const Color textSecondaryDark = Color(0xFF9E96B8);

  // Light Mode Tokens
  static const Color bgPrimaryLight = Color(0xFFF8F7FC);
  static const Color bgCardLight = Color(0xFFFFFFFF);
  static const Color textPrimaryLight = Color(0xFF141124);

  // Brand & Semantic Tokens
  static const Color accentPurple = Color(0xFF6E37F7);
  static const Color accentSuccess = Color(0xFF00D4A0);
  static const Color accentWarning = Color(0xFFFFB800);
  static const Color accentDanger = Color(0xFFFF4D6D);
}

class PBankTheme {
  static ThemeData get amoledDark {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: PBankColors.bgPrimaryDark,
      fontFamily: 'Vazirmatn',
      colorScheme: const ColorScheme.dark(
        primary: PBankColors.accentPurple,
        secondary: PBankColors.accentSuccess,
        surface: PBankColors.bgCardDark,
        error: PBankColors.accentDanger,
      ),
      cardTheme: CardTheme(
        color: PBankColors.bgCardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
        ),
      ),
    );
  }
}
