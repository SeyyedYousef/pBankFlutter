import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 1:1 Vector SVG Icons, Brand Badges, Avatars & `PremiumAvatarAura` ported directly from
/// `src/components/BespokeIcons.tsx` and `src/components/PremiumAvatarAura.tsx`.
class PBankVaultHeroSvg extends StatelessWidget {
  const PBankVaultHeroSvg({super.key, this.size = 128});

  final double size;

  static const String _svg = '''
<svg viewBox="0 0 160 160" fill="none" xmlns="http://www.w3.org/2000/svg">
  <defs>
    <linearGradient id="pbPlatinumOuter" x1="26" y1="22" x2="134" y2="138" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#2B322E" />
      <stop offset="55%" stop-color="#161A18" />
      <stop offset="100%" stop-color="#0C0F0D" />
    </linearGradient>
    <linearGradient id="pbPlatinumRim" x1="30" y1="26" x2="130" y2="134" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#E4E9E3" stop-opacity="0.48" />
      <stop offset="50%" stop-color="#9EA9A1" stop-opacity="0.14" />
      <stop offset="100%" stop-color="#A3E063" stop-opacity="0.38" />
    </linearGradient>
  </defs>
  <rect x="22" y="22" width="116" height="116" rx="36" fill="none" stroke="#A3E063" stroke-opacity="0.24" stroke-width="1.25" />
  <rect x="30" y="30" width="100" height="100" rx="30" fill="url(#pbPlatinumOuter)" stroke="url(#pbPlatinumRim)" stroke-width="1.5" />
  <rect x="39" y="39" width="82" height="82" rx="22" fill="none" stroke="#F3F5F2" stroke-opacity="0.09" stroke-width="1" />
  <path d="M62 54H83C92.9411 54 101 62.0589 101 72C101 81.9411 92.9411 90 83 90H73V107H62V54ZM73 64V80H83C87.4183 80 91 76.4183 91 72C91 67.5817 87.4183 64 83 64H73Z" fill="#F3F5F2" />
  <circle cx="107" cy="53" r="6.5" fill="#A3E063" />
</svg>
''';

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(_svg, width: size, height: size);
  }
}

class TelegramVerifiedBadgeSvg extends StatelessWidget {
  const TelegramVerifiedBadgeSvg({super.key, this.size = 16});

  final double size;

  static const String _svg = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M12 1.8L14.8 4L18.3 3.5L19.5 6.9L22.5 8.9L21.3 12.3L22.5 15.7L19.5 17.7L18.3 21.1L14.8 20.6L12 22.8L9.2 20.6L5.7 21.1L4.5 17.7L1.5 15.7L2.7 12.3L1.5 8.9L4.5 6.9L5.7 3.5L9.2 4L12 1.8Z" fill="#0EA5E9" />
  <path d="M8.4 12.4L10.8 14.8L15.9 9.7" stroke="#FFFFFF" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" />
</svg>
''';

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(_svg, width: size, height: size);
  }
}

class ScannerViewfinderIconSvg extends StatelessWidget {
  const ScannerViewfinderIconSvg({
    super.key,
    this.size = 20,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final svg = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M4 8V6.2C4 4.985 4.985 4 6.2 4H8M16 4H17.8C19.015 4 20 4.985 20 6.2V8M20 16V17.8C20 19.015 19.015 20 17.8 20H16M8 20H6.2C4.985 20 4 19.015 4 17.8V16" stroke="$hex" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" />
  <rect x="6.5" y="8.5" width="11" height="7" rx="2" fill="$hex" fill-opacity="0.12" />
  <path d="M6.5 12H17.5" stroke="#215928" stroke-width="2" stroke-linecap="round" />
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
  }
}

class BalancePrivacyEyeIconSvg extends StatelessWidget {
  const BalancePrivacyEyeIconSvg({
    super.key,
    required this.hidden,
    required this.color,
    this.size = 20,
  });

  final bool hidden;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final slash = hidden
        ? '<path d="M4.2 4.2L19.8 19.8" stroke="$hex" stroke-width="2" stroke-linecap="round" />'
        : '';
    final svg = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M2.5 12C4.3 7.6 7.8 5.2 12 5.2C16.2 5.2 19.7 7.6 21.5 12C19.7 16.4 16.2 18.8 12 18.8C7.8 18.8 4.3 16.4 2.5 12Z" fill="$hex" fill-opacity="0.08" stroke="$hex" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round" />
  <circle cx="12" cy="12" r="3" fill="#A3E063" fill-opacity="0.35" stroke="$hex" stroke-width="1.85" />
  $slash
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
  }
}

class RefTransferCircleIconSvg extends StatelessWidget {
  const RefTransferCircleIconSvg({super.key, required this.color, this.size = 20});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final svg = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M19.5 12C19.5 16.1421 16.1421 19.5 12 19.5C7.85786 19.5 4.5 16.1421 4.5 12C4.5 7.85786 7.85786 4.5 12 4.5" stroke="$hex" stroke-width="1.8" stroke-linecap="round" />
  <path d="M13 11L19.5 4.5M19.5 4.5H15M19.5 4.5V9" stroke="$hex" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" />
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
  }
}

class RefRequestCircleIconSvg extends StatelessWidget {
  const RefRequestCircleIconSvg({super.key, required this.color, this.size = 20});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final svg = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M19.5 12C19.5 16.1421 16.1421 19.5 12 19.5C7.85786 19.5 4.5 16.1421 4.5 12C4.5 7.85786 7.85786 4.5 12 4.5" stroke="$hex" stroke-width="1.8" stroke-linecap="round" />
  <path d="M19.5 4.5L13 11M13 11H17.5M13 11V6.5" stroke="$hex" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" />
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
  }
}

class RefGetPlanCrownBadgeSvg extends StatelessWidget {
  const RefGetPlanCrownBadgeSvg({super.key, this.size = 40});

  final double size;

  static const String _svg = '''
<svg viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
  <defs>
    <linearGradient id="premPlatinum" x1="6" y1="6" x2="42" y2="42" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#2A312C" />
      <stop offset="100%" stop-color="#111512" />
    </linearGradient>
  </defs>
  <circle cx="24" cy="24" r="22.5" fill="url(#premPlatinum)" stroke="#A3E063" stroke-opacity="0.45" stroke-width="1.2" />
  <circle cx="24" cy="24" r="13.5" fill="#A3E063" />
  <path d="M18.2 26.8L19.5 20.8L22.4 23.1L24 19.3L25.6 23.1L28.5 20.8L29.8 26.8H18.2Z" fill="#0E2412" />
  <rect x="19" y="27.8" width="10" height="1.5" rx="0.75" fill="#0E2412" />
</svg>
''';

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(_svg, width: size, height: size);
  }
}

class SupportHeadsetIconSvg extends StatelessWidget {
  const SupportHeadsetIconSvg({super.key, required this.color, this.size = 20});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final svg = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M4.5 12.5V11.5C4.5 7.358 7.858 4 12 4C16.142 4 19.5 7.358 19.5 11.5V12.5" stroke="$hex" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" />
  <rect x="3.2" y="11.2" width="3.6" height="6" rx="1.8" fill="#A3E063" fill-opacity="0.32" stroke="$hex" stroke-width="1.8" />
  <rect x="17.2" y="11.2" width="3.6" height="6" rx="1.8" fill="#A3E063" fill-opacity="0.32" stroke="$hex" stroke-width="1.8" />
  <path d="M19.2 17.2C18.8 19.4 17 20.8 14.6 20.8H13" stroke="$hex" stroke-width="1.85" stroke-linecap="round" />
  <rect x="10.2" y="19.6" width="3.2" height="2.2" rx="1.1" fill="#215928" />
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
  }
}

class AfghanistanFlagMiniSvg extends StatelessWidget {
  const AfghanistanFlagMiniSvg({super.key, this.width = 20, this.height = 14});

  final double width;
  final double height;

  static const String _svg = '''
<svg viewBox="0 0 24 16" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect x="0" y="0" width="8" height="16" fill="#18181B" />
  <rect x="8" y="0" width="8" height="16" fill="#DC2626" />
  <rect x="16" y="0" width="8" height="16" fill="#16A34A" />
  <circle cx="12" cy="8" r="2.1" fill="#FDE047" fill-opacity="0.92" />
</svg>
''';

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SvgPicture.string(_svg, width: width, height: height),
    );
  }
}

class RefTransactionBrandIconSvg extends StatelessWidget {
  const RefTransactionBrandIconSvg({
    super.key,
    required this.variant,
    this.size = 44,
  });

  /// `'roshan' | 'etisalat' | 'breshna' | 'incoming' | 'outgoing' | 'transfer'`
  final String variant;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fillColor = switch (variant) {
      'incoming' => '#A3E063',
      'roshan' => '#B91C1C',
      'etisalat' => '#215928',
      'breshna' => '#925400',
      _ => '#505A53',
    };
    final fillOpacity = variant == 'incoming' ? '0.22' : '0.10';
    final strokeColor = switch (variant) {
      'incoming' => '#215928',
      'roshan' => '#B91C1C',
      'etisalat' => '#215928',
      'breshna' => '#925400',
      _ => '#505A53',
    };

    final glyph = switch (variant) {
      'roshan' => '''
        <rect x="15" y="11.5" width="14" height="21" rx="3.5" stroke="#EF4444" stroke-width="2" />
        <circle cx="22" cy="28.5" r="1.2" fill="#EF4444" />
        <path d="M19 16.5C20.5 15 23.5 15 25 16.5" stroke="#EF4444" stroke-width="1.8" stroke-linecap="round" />
      ''',
      'etisalat' => '''
        <rect x="15" y="11.5" width="14" height="21" rx="3.5" stroke="#10B981" stroke-width="2" />
        <circle cx="22" cy="28.5" r="1.2" fill="#10B981" />
        <path d="M19 16.5H25M19 20H23" stroke="#10B981" stroke-width="1.8" stroke-linecap="round" />
      ''',
      'breshna' => '''
        <path d="M23.5 12L15.5 23H22L20.5 32L28.5 21H22L23.5 12Z" fill="#F59E0B" fill-opacity="0.25" stroke="#D97706" stroke-width="2" stroke-linejoin="round" />
      ''',
      'incoming' => '''
        <path d="M27.5 16.5L16.5 27.5M16.5 27.5H25.5M16.5 27.5V18.5" stroke="#215928" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round" />
      ''',
      _ => '''
        <path d="M16.5 27.5L27.5 16.5M27.5 16.5H18.5M27.5 16.5V25.5" stroke="#505A53" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round" />
      ''',
    };

    final svg = '''
<svg viewBox="0 0 44 44" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect x="0.5" y="0.5" width="43" height="43" rx="14.5" fill="$fillColor" fill-opacity="$fillOpacity" stroke="$strokeColor" stroke-opacity="0.22" />
  $glyph
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
  }
}

/// 1:1 `UserAvatarRender` from `src/components/BespokeIcons.tsx`.
class UserAvatarRender extends StatelessWidget {
  const UserAvatarRender({
    super.key,
    this.avatarAsset,
    this.customPhotoAsset,
    required this.fallbackName,
    this.size = 44,
  });

  final String? avatarAsset;
  final String? customPhotoAsset;
  final String fallbackName;
  final double size;

  static String? normalizeAssetPath(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('/avatars/')) {
      return 'assets$raw';
    }
    if (raw.startsWith('assets/')) return raw;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final resolved = normalizeAssetPath(customPhotoAsset ?? avatarAsset);
    final rawName = fallbackName.trim().replaceFirst(RegExp(r'^@'), '');
    final firstLetter = (rawName.isNotEmpty ? rawName.characters.first : 'U').toUpperCase();
    final fontSize = size >= 80
        ? 30.0
        : size >= 56
            ? 22.0
            : size >= 44
                ? 17.0
                : 14.5;

    Widget monogram() {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFF2B322E),
              Color(0xFF171C19),
              Color(0xFF0D100E),
            ],
          ),
          border: Border.all(
            color: const Color(0x66DCE0DA),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          firstLetter,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            color: const Color(0xFFA3E063),
            height: 1.0,
          ),
        ),
      );
    }

    if (resolved != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: ClipOval(
          child: Image.asset(
            resolved,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => monogram(),
          ),
        ),
      );
    }

    return monogram();
  }
}

/// 1:1 `RefContactCharacterAvatarSvg` from `src/components/BespokeIcons.tsx`.
class RefContactCharacterAvatar extends StatelessWidget {
  const RefContactCharacterAvatar({
    super.key,
    required this.index,
    this.photoAsset,
    required this.fallbackName,
    this.size = 36,
  });

  final int index;
  final String? photoAsset;
  final String fallbackName;
  final double size;

  static const List<String> _defaultPhotos = <String>[
    'assets/avatars/contact-ahmad.jpg',
    'assets/avatars/contact-maryam.jpg',
    'assets/avatars/contact-nasir.jpg',
    'assets/avatars/contact-farhad.jpg',
    'assets/avatars/contact-sara.jpg',
    'assets/avatars/preset-2.jpg',
    'assets/avatars/preset-3.jpg',
    'assets/avatars/preset-4.jpg',
    'assets/avatars/preset-5.jpg',
  ];

  @override
  Widget build(BuildContext context) {
    final path = UserAvatarRender.normalizeAssetPath(photoAsset) ??
        _defaultPhotos[index % _defaultPhotos.length];
    return UserAvatarRender(
      avatarAsset: path,
      fallbackName: fallbackName,
      size: size,
    );
  }
}

/// 1:1 `PremiumAvatarAura` from `src/components/PremiumAvatarAura.tsx`.
class PremiumAvatarAura extends StatelessWidget {
  const PremiumAvatarAura({
    super.key,
    required this.isPremium,
    this.auraColorId = 'gold',
    this.sizePreset = 'md',
    this.showCornerBlueTick = true,
    this.isOnline = false,
    this.showOnlineDot = false,
    required this.cutoutBackgroundColor,
    required this.child,
  });

  final bool isPremium;
  final String auraColorId;
  final String sizePreset;
  final bool showCornerBlueTick;
  final bool isOnline;
  final bool showOnlineDot;
  final Color cutoutBackgroundColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isPremium) {
      return Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          child,
          if (showOnlineDot && isOnline)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFF19B35B),
                  shape: BoxShape.circle,
                  border: Border.all(color: cutoutBackgroundColor, width: 2),
                ),
              ),
            ),
        ],
      );
    }

    final (colors, glowColor) = switch (auraColorId) {
      'telegram_blue' => (
          const <Color>[
            Color(0xFF0EA5E9),
            Color(0xFF38BDF8),
            Color(0xFF6366F1),
            Color(0xFF38BDF8),
            Color(0xFF0EA5E9),
          ],
          const Color(0x610EA5E9),
        ),
      'emerald' => (
          const <Color>[
            Color(0xFF215928),
            Color(0xFFA3E063),
            Color(0xFF10B981),
            Color(0xFFA8E66B),
            Color(0xFF215928),
          ],
          const Color(0x6BA3E063),
        ),
      _ => (
          const <Color>[
            Color(0xFFF59E0B),
            Color(0xFFFDE047),
            Color(0xFF38BDF8),
            Color(0xFFFDE047),
            Color(0xFFF59E0B),
          ],
          const Color(0x61F59E0B),
        ),
    };

    final ringPad = sizePreset == 'lg' ? 2.5 : 2.0;
    final badgeSize = sizePreset == 'sm'
        ? 14.0
        : sizePreset == 'lg'
            ? 18.0
            : 16.0;

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Container(
          padding: EdgeInsets.all(ringPad),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(colors: colors),
            boxShadow: <BoxShadow>[
              BoxShadow(color: glowColor, blurRadius: 10, spreadRadius: 1),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cutoutBackgroundColor,
            ),
            child: child,
          ),
        ),
        if (showCornerBlueTick)
          Positioned(
            left: -2,
            bottom: -2,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              padding: const EdgeInsets.all(1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cutoutBackgroundColor,
              ),
              child: TelegramVerifiedBadgeSvg(size: badgeSize - 2),
            ),
          ),
        if (showOnlineDot && isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: const Color(0xFF19B35B),
                shape: BoxShape.circle,
                border: Border.all(color: cutoutBackgroundColor, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

/// Museum-grade Da Afghanistan Bank Banknote Intaglio & Guilloché Vector Engraving
/// (`حکاکی خطی اسکناس افغانی — طاق بُست هلمند و طاق ظفر پغمان همراه با موج‌های امنیتی گیوشه`)
/// rendered subtly behind the Home `موجودی کل` and `پرداخت / ارسال` & `دریافت پول` hero zone.
class AfghanBanknoteLandmarkEngraving extends StatelessWidget {
  const AfghanBanknoteLandmarkEngraving({
    super.key,
    required this.isDark,
    required this.inkColor,
    required this.accentColor,
  });

  final bool isDark;
  final Color inkColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: ShaderMask(
          shaderCallback: (Rect bounds) {
            return const RadialGradient(
              center: Alignment(-0.15, 0.05),
              radius: 1.05,
              colors: <Color>[
                Colors.white,
                Color(0xD9FFFFFF),
                Color(0x00FFFFFF),
              ],
              stops: <double>[0.0, 0.72, 1.0],
            ).createShader(bounds);
          },
          blendMode: BlendMode.dstIn,
          child: CustomPaint(
            painter: _AfghanBanknoteLandmarkPainter(
              isDark: isDark,
              inkColor: inkColor,
              accentColor: accentColor,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _AfghanBanknoteLandmarkPainter extends CustomPainter {
  const _AfghanBanknoteLandmarkPainter({
    required this.isDark,
    required this.inkColor,
    required this.accentColor,
  });

  final bool isDark;
  final Color inkColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final baseAlpha = isDark ? 0.14 : 0.11;
    final accentAlpha = isDark ? 0.19 : 0.15;

    // 1. Flowing Multi-Harmonic Banknote Guilloché Ribbon Waves across the hero band
    const waveCount = 13;
    for (var i = 0; i < waveCount; i++) {
      final t = i / (waveCount - 1);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (i == 6) ? 1.05 : 0.72
        ..color = Color.lerp(
          inkColor.withValues(alpha: baseAlpha * 0.72),
          accentColor.withValues(alpha: accentAlpha * 0.90),
          t,
        )!;

      final path = Path();
      final yCenter = size.height * (0.34 + (t - 0.5) * 0.52);
      final phase = i * 0.29;
      const steps = 64;
      for (var s = 0; s <= steps; s++) {
        final nx = s / steps;
        final x = nx * size.width;
        final primaryWave = math.sin(nx * math.pi * 2.35 + phase) * (15.0 + i * 0.85);
        final secondaryWave = math.cos(nx * math.pi * 5.1 - phase * 1.4) * 5.5;
        final y = yCenter + primaryWave + secondaryWave;
        if (s == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }

    // 2. Concentric 8-Pointed Herati Shamsa Guilloché Rosette Halo (Left-Center Focal Zone)
    final archCx = size.width * 0.34;
    final archBaseY = size.height * 0.87;
    final archHeight = (size.height * 0.72).clamp(112.0, 178.0);
    final archWidth = (archHeight * 0.86).clamp(96.0, 156.0);
    final haloCy = archBaseY - archHeight * 0.56;

    final rosettePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75
      ..color = accentColor.withValues(alpha: accentAlpha * 0.78);

    for (var ring = 0; ring < 3; ring++) {
      final rBase = archWidth * (0.44 + ring * 0.13);
      final shamsa = Path();
      const pts = 120;
      for (var k = 0; k <= pts; k++) {
        final theta = (k / pts) * math.pi * 2;
        final r = rBase + math.cos(theta * 8 + ring * 0.4) * (4.5 - ring * 0.9);
        final px = archCx + math.cos(theta) * r;
        final py = haloCy + math.sin(theta) * r;
        if (k == 0) {
          shamsa.moveTo(px, py);
        } else {
          shamsa.lineTo(px, py);
        }
      }
      canvas.drawPath(shamsa, rosettePaint);
    }

    // 3. Intaglio Engraving of Qala-e-Bost Grand Arch & Taq-e Zafar Monument (`طاق بُست و طاق ظفر`)
    final monumentStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = inkColor.withValues(alpha: isDark ? 0.22 : 0.17);

    final fineHatchStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.70
      ..strokeCap = StrokeCap.round
      ..color = accentColor.withValues(alpha: isDark ? 0.22 : 0.18);

    final halfW = archWidth * 0.5;
    final topY = archBaseY - archHeight;

    // Stepped Monumental Plinth Base (3 banknote engraving steps)
    canvas.drawLine(
      Offset(archCx - halfW * 1.24, archBaseY),
      Offset(archCx + halfW * 1.24, archBaseY),
      monumentStroke,
    );
    canvas.drawLine(
      Offset(archCx - halfW * 1.12, archBaseY - 4.5),
      Offset(archCx + halfW * 1.12, archBaseY - 4.5),
      fineHatchStroke,
    );

    // Outer Monumental Pishtaq Frame & Crown Cornice (Taq-e Zafar / Qala-e-Bost silhouette)
    final outerRect = Rect.fromLTRB(
      archCx - halfW,
      topY + archHeight * 0.10,
      archCx + halfW,
      archBaseY - 4.5,
    );
    canvas.drawRect(outerRect, monumentStroke);

    // Upper Crown Cornice & Stepped Merlons (کنگره‌های سنتی معماری افغانستان)
    final corniceTop = topY + archHeight * 0.04;
    canvas.drawRect(
      Rect.fromLTRB(
        archCx - halfW * 1.06,
        corniceTop,
        archCx + halfW * 1.06,
        topY + archHeight * 0.10,
      ),
      monumentStroke,
    );

    // Central Crown Crest Arch
    final crestPath = Path()
      ..moveTo(archCx - halfW * 0.42, corniceTop)
      ..quadraticBezierTo(archCx, topY - 4, archCx + halfW * 0.42, corniceTop);
    canvas.drawPath(crestPath, monumentStroke);

    // Inner Frame Border (Geometric Kufic Band)
    final innerFrame = outerRect.deflate(6.5);
    canvas.drawRect(innerRectClamp(innerFrame), fineHatchStroke);

    // Pointed Ghaznavid/Ghurid Islamic Arch of Qala-e-Bost (3 nested pointed ribs!)
    for (var rib = 0; rib < 3; rib++) {
      final inset = rib * 5.2;
      final spanHalf = (halfW * 0.62) - inset;
      final springY = archBaseY - archHeight * 0.48;
      final apexY = topY + archHeight * 0.20 + inset * 1.15;

      final archPath = Path()
        ..moveTo(archCx - spanHalf, archBaseY - 4.5)
        ..lineTo(archCx - spanHalf, springY)
        ..cubicTo(
          archCx - spanHalf,
          springY - archHeight * 0.18,
          archCx - spanHalf * 0.46,
          apexY + archHeight * 0.05,
          archCx,
          apexY,
        )
        ..cubicTo(
          archCx + spanHalf * 0.46,
          apexY + archHeight * 0.05,
          archCx + spanHalf,
          springY - archHeight * 0.18,
          archCx + spanHalf,
          springY,
        )
        ..lineTo(archCx + spanHalf, archBaseY - 4.5);

      canvas.drawPath(archPath, rib == 0 ? monumentStroke : fineHatchStroke);
    }

    // Fine Intaglio Horizontal Brickwork Engraving Lines on Left & Right Pilasters
    final pilasterW = halfW * 0.30;
    for (var row = 1; row <= 11; row++) {
      final y = outerRect.top + (outerRect.height / 12.0) * row;
      // Left pilaster intaglio lines
      canvas.drawLine(
        Offset(outerRect.left + 3, y),
        Offset(outerRect.left + pilasterW, y),
        fineHatchStroke,
      );
      // Right pilaster intaglio lines
      canvas.drawLine(
        Offset(outerRect.right - pilasterW, y),
        Offset(outerRect.right - 3, y),
        fineHatchStroke,
      );
    }

    // Twin Spandrel Rosettes (گلجام‌های دو طرف طاق بُست روی اسکناس ۱۰۰ افغانی)
    final spandrelY = topY + archHeight * 0.24;
    final spandrelOffsetX = halfW * 0.70;
    for (final sign in const <double>[-1.0, 1.0]) {
      final cx = archCx + sign * spandrelOffsetX;
      canvas.drawCircle(Offset(cx, spandrelY), 5.2, monumentStroke);
      canvas.drawCircle(Offset(cx, spandrelY), 2.4, fineHatchStroke);
    }

    // Subtle Perspective Horizon Lines inside the Archway (giving depth like real banknote intaglio)
    for (var d = 1; d <= 4; d++) {
      final y = archBaseY - 6.0 - d * 5.5;
      final w = halfW * (0.46 - d * 0.06);
      canvas.drawLine(Offset(archCx - w, y), Offset(archCx + w, y), fineHatchStroke);
    }
  }

  Rect innerRectClamp(Rect r) {
    if (r.width <= 0 || r.height <= 0) return Rect.zero;
    return r;
  }

  @override
  bool shouldRepaint(covariant _AfghanBanknoteLandmarkPainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.inkColor != inkColor ||
        oldDelegate.accentColor != accentColor;
  }
}

/// Subtle Banknote Guilloché & Geometric Micro-Pattern for the Physical PBank Card (`WhiteCardScreen`).
class AfghanCardMicroGuilloche extends StatelessWidget {
  const AfghanCardMicroGuilloche({
    super.key,
    required this.lineColor,
  });

  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _AfghanCardMicroGuillochePainter(lineColor: lineColor),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _AfghanCardMicroGuillochePainter extends CustomPainter {
  const _AfghanCardMicroGuillochePainter({required this.lineColor});

  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = lineColor;

    final cx = size.width * 0.85;
    final cy = size.height * 0.22;
    for (var i = 0; i < 9; i++) {
      final rBase = 26.0 + i * 15.0;
      final path = Path();
      const n = 96;
      for (var s = 0; s <= n; s++) {
        final a = (s / n) * math.pi * 2;
        final r = rBase + math.sin(a * 8 + i * 0.35) * 4.2;
        final x = cx + math.cos(a) * r;
        final y = cy + math.sin(a) * r;
        if (s == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AfghanCardMicroGuillochePainter oldDelegate) {
    return oldDelegate.lineColor != lineColor;
  }
}
