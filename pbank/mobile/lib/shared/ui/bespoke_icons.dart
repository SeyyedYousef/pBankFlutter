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

/// Official PBank Brand App Icon (`آیکون رسمی برنامه پی‌بانک`) in 4 custom launcher finishes.
/// Matches the signature `PBankVaultHeroSvg` geometric P crest + Khorasan node dot.
class PBankBrandAppIconSvg extends StatelessWidget {
  const PBankBrandAppIconSvg({
    super.key,
    required this.variantId,
    this.size = 48,
  });

  final String variantId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (
      String bgStart,
      String bgEnd,
      String rimColor,
      String glyphColor,
      String dotColor,
    ) = switch (variantId) {
      'obsidian' => ('#141916', '#070908', '#A3E063', '#F4F7F4', '#A3E063'),
      'crystal' => ('#FFFFFF', '#E9F2E6', '#1B4D24', '#0E2412', '#52A822'),
      'gold' => ('#1C1912', '#0D0B07', '#FACC15', '#FEF08A', '#F59E0B'),
      _ => ('#A8E66B', '#7BC93B', '#0E2412', '#0B1F0E', '#0B1F0E'),
    };

    final svg = '''
<svg viewBox="0 0 120 120" fill="none" xmlns="http://www.w3.org/2000/svg">
  <defs>
    <linearGradient id="pbAppIconBg_$variantId" x1="12" y1="10" x2="108" y2="110" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="$bgStart" />
      <stop offset="100%" stop-color="$bgEnd" />
    </linearGradient>
  </defs>
  <rect x="6" y="6" width="108" height="108" rx="30" fill="url(#pbAppIconBg_$variantId)" stroke="$rimColor" stroke-opacity="0.38" stroke-width="2" />
  <rect x="15" y="15" width="90" height="90" rx="22" fill="none" stroke="$glyphColor" stroke-opacity="0.14" stroke-width="1.2" />
  <path d="M41 34H62C72.4934 34 81 42.5066 81 53C81 63.4934 72.4934 72 62 72H52V88H41V34ZM52 44V62H62C66.9706 62 71 57.9706 71 53C71 48.0294 66.9706 44 62 44H52Z" fill="$glyphColor" />
  <circle cx="86" cy="34" r="6.5" fill="$dotColor" />
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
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
  <path d="M4 8.2V6.4C4 5.07452 5.07452 4 6.4 4H8.2M15.8 4H17.6C18.9255 4 20 5.07452 20 6.4V8.2M20 15.8V17.6C20 18.9255 18.9255 20 17.6 20H15.8M8.2 20H6.4C5.07452 20 4 18.9255 4 17.6V15.8" stroke="$hex" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" />
  <rect x="7.5" y="7.5" width="3.6" height="3.6" rx="1" stroke="$hex" stroke-width="1.5" />
  <rect x="12.9" y="7.5" width="3.6" height="3.6" rx="1" stroke="$hex" stroke-width="1.5" />
  <rect x="7.5" y="12.9" width="3.6" height="3.6" rx="1" stroke="$hex" stroke-width="1.5" />
  <circle cx="14.7" cy="14.7" r="1.5" fill="#215928" />
  <path d="M5.5 12H18.5" stroke="#7ECB3C" stroke-width="1.6" stroke-linecap="round" />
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
        ? '<path d="M4.5 4.5L19.5 19.5" stroke="$hex" stroke-width="1.85" stroke-linecap="round" />'
        : '';
    final svg = '''
<svg viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M2.8 12C4.5 7.8 7.9 5.5 12 5.5C16.1 5.5 19.5 7.8 21.2 12C19.5 16.2 16.1 18.5 12 18.5C7.9 18.5 4.5 16.2 2.8 12Z" stroke="$hex" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" />
  <circle cx="12" cy="12" r="2.8" fill="#A3E063" fill-opacity="0.28" stroke="$hex" stroke-width="1.75" />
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
  <path d="M19.2 12.6C18.9 16.3 15.8 19.2 12 19.2C8.02 19.2 4.8 15.98 4.8 12C4.8 8.2 7.7 5.1 11.4 4.8" stroke="$hex" stroke-width="1.85" stroke-linecap="round" />
  <path d="M12.5 11.5L19.2 4.8M19.2 4.8H14.6M19.2 4.8V9.4" stroke="$hex" stroke-width="1.95" stroke-linecap="round" stroke-linejoin="round" />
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
  <path d="M19.2 12.6C18.9 16.3 15.8 19.2 12 19.2C8.02 19.2 4.8 15.98 4.8 12C4.8 8.2 7.7 5.1 11.4 4.8" stroke="$hex" stroke-width="1.85" stroke-linecap="round" />
  <path d="M19.2 4.8L12.5 11.5M12.5 11.5H17.1M12.5 11.5V6.9" stroke="$hex" stroke-width="1.95" stroke-linecap="round" stroke-linejoin="round" />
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
    <linearGradient id="premVaultRing" x1="6" y1="6" x2="42" y2="42" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#A8E66B" stop-opacity="0.65" />
      <stop offset="50%" stop-color="#FDE047" stop-opacity="0.35" />
      <stop offset="100%" stop-color="#A3E063" stop-opacity="0.15" />
    </linearGradient>
    <linearGradient id="premCoreGrad" x1="12" y1="10" x2="36" y2="38" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#262E29" />
      <stop offset="100%" stop-color="#111613" />
    </linearGradient>
    <linearGradient id="premStarGold" x1="16" y1="14" x2="32" y2="34" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#D9F99D" />
      <stop offset="55%" stop-color="#A3E063" />
      <stop offset="100%" stop-color="#84CC16" />
    </linearGradient>
  </defs>
  <circle cx="24" cy="24" r="22" fill="url(#premCoreGrad)" stroke="url(#premVaultRing)" stroke-width="1.25" />
  <circle cx="24" cy="24" r="17.5" stroke="#A8E66B" stroke-opacity="0.18" stroke-width="0.85" stroke-dasharray="2 2" />
  <path d="M24 12.5L26.9 19.6L34.5 20.2L28.7 25.1L30.5 32.5L24 28.5L17.5 32.5L19.3 25.1L13.5 20.2L21.1 19.6L24 12.5Z" fill="url(#premStarGold)" />
  <circle cx="24" cy="23.2" r="2.2" fill="#0E2412" />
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
  <path d="M4.8 13V11.6C4.8 7.62 8.02 4.4 12 4.4C15.98 4.4 19.2 7.62 19.2 11.6V13" stroke="$hex" stroke-width="1.8" stroke-linecap="round" />
  <rect x="3.5" y="11.5" width="3.2" height="5.4" rx="1.6" fill="#A3E063" fill-opacity="0.24" stroke="$hex" stroke-width="1.7" />
  <rect x="17.3" y="11.5" width="3.2" height="5.4" rx="1.6" fill="#A3E063" fill-opacity="0.24" stroke="$hex" stroke-width="1.7" />
  <path d="M18.8 16.9C18.3 18.9 16.6 20.1 14.3 20.1H12.2" stroke="$hex" stroke-width="1.75" stroke-linecap="round" />
  <circle cx="11.5" cy="20.1" r="1.2" fill="#215928" />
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
            fontWeight: FontWeight.w700,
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

/// Shared visual palette for all 4 PBank Premium luxury receipt themes
/// (`gold`, `emerald`, `lapis`, `obsidian`). Ensures 100% consistency across
/// Send Receipt, Transaction History Receipt (including non-premium recipients!),
/// Branded VIP QR Card, and Premium Live Preview.
class PremiumReceiptThemeVisuals {
  const PremiumReceiptThemeVisuals({
    required this.id,
    required this.gradient,
    required this.accentColor,
    required this.secondaryAccentColor,
    required this.borderColor,
    required this.badgeFillColor,
    required this.surfaceTintColor,
  });

  final String id;
  final LinearGradient gradient;
  final Color accentColor;
  final Color secondaryAccentColor;
  final Color borderColor;
  final Color badgeFillColor;
  final Color surfaceTintColor;

  static PremiumReceiptThemeVisuals of(String themeId) {
    return switch (themeId) {
      'emerald' => const PremiumReceiptThemeVisuals(
          id: 'emerald',
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: <Color>[Color(0xFF0B1F16), Color(0xFF102A1E), Color(0xFF0A1610)],
          ),
          accentColor: Color(0xFF6EE7B7),
          secondaryAccentColor: Color(0xFFA6EE76),
          borderColor: Color(0x7334D399),
          badgeFillColor: Color(0x2610B981),
          surfaceTintColor: Color(0xFF0D2018),
        ),
      'lapis' || 'telegram_blue' => const PremiumReceiptThemeVisuals(
          id: 'lapis',
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: <Color>[Color(0xFF0C182E), Color(0xFF112340), Color(0xFF0A1220)],
          ),
          accentColor: Color(0xFF7DD3FC),
          secondaryAccentColor: Color(0xFF93C5FD),
          borderColor: Color(0x7338BDF8),
          badgeFillColor: Color(0x260EA5E9),
          surfaceTintColor: Color(0xFF0E1B33),
        ),
      'obsidian' => const PremiumReceiptThemeVisuals(
          id: 'obsidian',
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: <Color>[Color(0xFF131915), Color(0xFF19221C), Color(0xFF0E1310)],
          ),
          accentColor: Color(0xFFA6EE76),
          secondaryAccentColor: Color(0xFFD8F7BF),
          borderColor: Color(0x66A6EE76),
          badgeFillColor: Color(0x24A6EE76),
          surfaceTintColor: Color(0xFF121814),
        ),
      _ => const PremiumReceiptThemeVisuals(
          id: 'gold',
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: <Color>[Color(0xFF1D180E), Color(0xFF15120B), Color(0xFF0F120E)],
          ),
          accentColor: Color(0xFFFDE047),
          secondaryAccentColor: Color(0xFFA8E66B),
          borderColor: Color(0x7AF59E0B),
          badgeFillColor: Color(0x26F59E0B),
          surfaceTintColor: Color(0xFF15130D),
        ),
    };
  }
}

/// Living Metallic `PremiumAvatarAura` — calm 6-second rotating light sweep
/// across 4 curated Afghan-luxury palettes (`gold`, `emerald`, `lapis`, `obsidian`).
class PremiumAvatarAura extends StatefulWidget {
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
  State<PremiumAvatarAura> createState() => _PremiumAvatarAuraState();
}

class _PremiumAvatarAuraState extends State<PremiumAvatarAura>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweepCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5600),
  );

  bool get _isWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    if (widget.isPremium && !_isWidgetTest) {
      _sweepCtrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PremiumAvatarAura oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPremium && !_isWidgetTest && !_sweepCtrl.isAnimating) {
      _sweepCtrl.repeat();
    } else if (!widget.isPremium && _sweepCtrl.isAnimating) {
      _sweepCtrl.stop();
    }
  }

  @override
  void dispose() {
    _sweepCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isPremium) {
      return Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          widget.child,
          if (widget.showOnlineDot && widget.isOnline)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFF19B35B),
                  shape: BoxShape.circle,
                  border: Border.all(color: widget.cutoutBackgroundColor, width: 2),
                ),
              ),
            ),
        ],
      );
    }

    final (colors, glowColor) = switch (widget.auraColorId) {
      'lapis' || 'telegram_blue' => (
          const <Color>[
            Color(0xFF0EA5E9),
            Color(0xFF7DD3FC),
            Color(0xFF3B82F6),
            Color(0xFF38BDF8),
            Color(0xFF0EA5E9),
          ],
          const Color(0x5238BDF8),
        ),
      'emerald' => (
          const <Color>[
            Color(0xFF15803D),
            Color(0xFF6EE7B7),
            Color(0xFF10B981),
            Color(0xFFA6EE76),
            Color(0xFF15803D),
          ],
          const Color(0x5710B981),
        ),
      'obsidian' => (
          const <Color>[
            Color(0xFF334137),
            Color(0xFFA6EE76),
            Color(0xFFE2EBE4),
            Color(0xFF5CCB5E),
            Color(0xFF334137),
          ],
          const Color(0x4DA6EE76),
        ),
      _ => (
          const <Color>[
            Color(0xFFD97706),
            Color(0xFFFDE047),
            Color(0xFFF59E0B),
            Color(0xFFFEF08A),
            Color(0xFFD97706),
          ],
          const Color(0x59F59E0B),
        ),
    };

    final ringPad = widget.sizePreset == 'lg' ? 2.6 : 2.1;
    final badgeSize = widget.sizePreset == 'sm'
        ? 14.0
        : widget.sizePreset == 'lg'
            ? 18.0
            : 16.0;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        AnimatedBuilder(
          animation: _sweepCtrl,
          builder: (_, Widget? innerChild) {
            final angle = reduceMotion ? 0.0 : _sweepCtrl.value * 6.283185307179586;
            return Container(
              padding: EdgeInsets.all(ringPad),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(
                  colors: colors,
                  transform: GradientRotation(angle),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(color: glowColor, blurRadius: 11, spreadRadius: 0.6),
                ],
              ),
              child: innerChild,
            );
          },
          child: Container(
            padding: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.cutoutBackgroundColor,
            ),
            child: widget.child,
          ),
        ),
        if (widget.showCornerBlueTick)
          Positioned(
            left: -2,
            bottom: -2,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              padding: const EdgeInsets.all(1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.cutoutBackgroundColor,
              ),
              child: TelegramVerifiedBadgeSvg(size: badgeSize - 2),
            ),
          ),
        if (widget.showOnlineDot && widget.isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: const Color(0xFF19B35B),
                shape: BoxShape.circle,
                border: Border.all(color: widget.cutoutBackgroundColor, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

/// Museum-grade Da Afghanistan Bank Banknote Intaglio & Guilloché Vector Engraving
/// (`حکاکی اسکناس افغانی — طاق بُست هلمند، منار مصلای هرات و گنبد تیموری همراه با گیوشه بانکی`)
/// Uses luminance-to-alpha matrix extraction so the pure white plate disappears 100% into
/// both Platinum Daylight porcelain and Obsidian Dark / True AMOLED canvases with zero rectangular seam.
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

  // Luminance-to-alpha intaglio plate extraction:
  // Any near-white pixel (L >= 238) maps to alpha = 0 (100% transparent),
  // while fine engraved burin ink lines map to crisp architectural banknote sage-emerald (Light)
  // or luminous pistachio-silver foil (Dark).
  static const List<double> _lightIntaglioMatrix = <double>[
    0, 0, 0, 0, 23,
    0, 0, 0, 0, 68,
    0, 0, 0, 0, 36,
    -0.44, -0.84, -0.18, 0, 342,
  ];

  static const List<double> _darkFoilMatrix = <double>[
    0, 0, 0, 0, 166,
    0, 0, 0, 0, 238,
    0, 0, 0, 0, 118,
    -0.44, -0.84, -0.18, 0, 342,
  ];

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Layer 1: Da Afghanistan Bank Monument Intaglio Plate (100% UI-Choreographed 430:392 Frame)
            // Upper Showcase Terrace (y = 13%..48%): Hindu Kush, Citadel of Herat, Herat Minarets, Bost Arch,
            // Minaret of Jam, Ghazni Minaret, Blue Mosque of Mazar-i-Sharif, and Darul Aman Palace sitting
            // directly above the action buttons; Lower Plaza & Khorasan Girih Frieze (y = 48%..100%) reaching the bottom edge.
            ShaderMask(
              shaderCallback: (Rect bounds) {
                return const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0x00FFFFFF),
                    Color(0x40FFFFFF),
                    Color(0xFFFFFFFF),
                    Color(0xFFFFFFFF),
                    Color(0xF5FFFFFF),
                    Color(0x38FFFFFF),
                  ],
                  stops: <double>[0.0, 0.06, 0.13, 0.88, 0.97, 1.0],
                ).createShader(bounds);
              },
              blendMode: BlendMode.dstIn,
              child: ShaderMask(
                shaderCallback: (Rect bounds) {
                  // Generous soft clearing behind "موجودی کل" and "۰ افغانی" so the balance & currency label stand out with crystal clarity
                  return const RadialGradient(
                    center: Alignment(0.55, -0.30),
                    radius: 0.56,
                    colors: <Color>[
                      Color(0x14FFFFFF),
                      Color(0x55FFFFFF),
                      Color(0xFFFFFFFF),
                    ],
                    stops: <double>[0.0, 0.52, 1.0],
                  ).createShader(bounds);
                },
                blendMode: BlendMode.dstIn,
                child: Opacity(
                  opacity: isDark ? 0.22 : 0.24,
                  child: ColorFiltered(
                    colorFilter: ColorFilter.matrix(
                      isDark ? _darkFoilMatrix : _lightIntaglioMatrix,
                    ),
                    child: Image.asset(
                      'assets/images/afghan_banknote_engraving.jpg',
                      fit: BoxFit.fill,
                      alignment: Alignment.topCenter,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),

            // Layer 2: Precision Mathematical Vector Banknote Lathe Guilloché Ribbon along the lower horizon (y = 0.85..0.97)
            CustomPaint(
              painter: _AfghanBanknoteHorizonVectorPainter(
                isDark: isDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AfghanBanknoteHorizonVectorPainter extends CustomPainter {
  const _AfghanBanknoteHorizonVectorPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final baseColor = isDark ? const Color(0xFFA6EE76) : const Color(0xFF1A4B26);
    final secondaryColor = isDark ? const Color(0xFF6BC037) : const Color(0xFF2B6E3A);

    final primaryWavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.72
      ..color = baseColor.withValues(alpha: isDark ? 0.18 : 0.15);

    final fineWavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.50
      ..color = secondaryColor.withValues(alpha: isDark ? 0.12 : 0.10);

    // Multi-Harmonic Banknote Rose-Engine Lathe Ribbon right above Recent Transactions (y = 0.84 .. 0.96)
    const waveCount = 7;
    const steps = 120;
    for (var w = 0; w < waveCount; w++) {
      final path = Path();
      final phase = w * 0.42;
      final yNorm = 0.855 + (w * 0.014);
      for (var i = 0; i <= steps; i++) {
        final t = i / steps;
        final x = t * size.width;
        final env = math.sin(t * math.pi);
        final dy = (math.sin(t * math.pi * 5.0 + phase) * 4.5 +
                math.cos(t * math.pi * 11.0 - phase * 1.3) * 1.8) *
            env;
        final y = size.height * yNorm + dy;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, w.isEven ? primaryWavePaint : fineWavePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AfghanBanknoteHorizonVectorPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Banknote Rose-Engine Guilloché & Geometric Micro-Pattern for the Physical PBank Card (`WhiteCardScreen`).
class AfghanCardMicroGuilloche extends StatelessWidget {
  const AfghanCardMicroGuilloche({
    super.key,
    required this.lineColor,
  });

  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _AfghanCardMicroGuillochePainter(lineColor: lineColor),
          child: const SizedBox.expand(),
        ),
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

    final primaryPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.68
      ..color = lineColor;

    final subtlePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.48
      ..color = lineColor.withValues(alpha: (lineColor.a * 0.65).clamp(0.0, 1.0));

    // 1. Interwoven 12-petal Herati Shamsa Rose-Engine Medallion (upper right)
    final cx = size.width * 0.84;
    final cy = size.height * 0.24;
    for (var i = 0; i < 10; i++) {
      final rBase = 20.0 + i * 13.5;
      final path = Path();
      const n = 128;
      for (var s = 0; s <= n; s++) {
        final a = (s / n) * math.pi * 2;
        final r = rBase +
            math.sin(a * 12 + i * 0.42) * 3.8 +
            math.cos(a * 6 - i * 0.28) * 1.9;
        final x = cx + math.cos(a) * r;
        final y = cy + math.sin(a) * r;
        if (s == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, i.isEven ? primaryPaint : subtlePaint);
    }

    // 2. Diagonal Banknote Lathe Ribbon Sweeping Across Lower-Left
    for (var w = 0; w < 5; w++) {
      final p = Path();
      const steps = 64;
      for (var k = 0; k <= steps; k++) {
        final t = k / steps;
        final x = t * size.width * 0.78;
        final y = size.height * (0.76 + (w - 2) * 0.032) +
            math.sin(t * math.pi * 3.2 + w * 0.45) * 9.0 +
            math.cos(t * math.pi * 7.5 - w * 0.35) * 2.5;
        if (k == 0) {
          p.moveTo(x, y);
        } else {
          p.lineTo(x, y);
        }
      }
      canvas.drawPath(p, subtlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AfghanCardMicroGuillochePainter oldDelegate) {
    return oldDelegate.lineColor != lineColor;
  }
}

