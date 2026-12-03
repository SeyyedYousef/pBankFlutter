/// Standard Afghan Dari (`fa_AF`) Formatters, Number-to-Words, Calendar Converters & BiDi Helpers.
///
/// Enforces 100% Afghanistan Solar Hijri months (حمل تا حوت), Dari comma (،),
/// ZWNJ spacing, Zero-Mistake amount-in-words (`LANGUAGE.md`), and strict LTR isolation.
class AfghanDariFormatters {
  const AfghanDariFormatters._();

  static const List<String> solarHijriMonths = <String>[
    'حمل',
    'ثور',
    'جوزا',
    'سرطان',
    'اسد',
    'سنبله',
    'میزان',
    'عقرب',
    'قوس',
    'جدی',
    'دلو',
    'حوت',
  ];

  static const List<String> gregorianMonthsDari = <String>[
    'جنوری',
    'فبروری',
    'مارچ',
    'اپریل',
    'می',
    'جون',
    'جولای',
    'آگست',
    'سپتمبر',
    'اکتوبر',
    'نوامبر',
    'دسمبر',
  ];

  static const List<String> hijriQamariMonths = <String>[
    'محرم',
    'صفر',
    'ربیع‌الاول',
    'ربیع‌الثانی',
    'جمادی‌الاول',
    'جمادی‌الثانی',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذی‌القعده',
    'ذی‌الحجه',
  ];

  static const Map<String, String> _dariDigits = <String, String>{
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

  static const Map<String, String> _englishDigits = <String, String>{
    '۰': '0',
    '۱': '1',
    '۲': '2',
    '۳': '3',
    '۴': '4',
    '۵': '5',
    '۶': '6',
    '۷': '7',
    '۸': '8',
    '۹': '9',
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
  };

  static String toDariDigits(String input) {
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      buffer.write(_dariDigits[ch] ?? ch);
    }
    return buffer.toString();
  }

  static String toPersianDigits(String input) => toDariDigits(input);

  static String toEnglishDigits(String input) {
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      buffer.write(_englishDigits[ch] ?? ch);
    }
    return buffer.toString();
  }

  /// Formats an integer AFN amount with Dari thousands separator (`٬`) and `افغانی` suffix.
  static String formatAfn(int amountAfn, {bool includeUnit = true, bool useDariDigits = true}) {
    final isNegative = amountAfn < 0;
    final digits = amountAfn.abs().toString();
    final grouped = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      if (i > 0 && remaining % 3 == 0) {
        grouped.write(useDariDigits ? '٬' : ',');
      }
      grouped.write(digits[i]);
    }
    final localized = useDariDigits ? toDariDigits(grouped.toString()) : grouped.toString();
    final signed = isNegative ? '−$localized' : localized;
    return includeUnit ? '$signed افغانی' : signed;
  }

  /// Exact mirror of `formatAFN(amount, persianDigits)` in `src/shared/lib/formatters.ts` (`۸,۶۵۶`).
  static String formatWebAfn(num amount, {bool persianDigits = true}) {
    final rounded = amount.round();
    final isNeg = rounded < 0;
    final digits = rounded.abs().toString();
    final grouped = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final rem = digits.length - i;
      if (i > 0 && rem % 3 == 0) {
        grouped.write(',');
      }
      grouped.write(digits[i]);
    }
    final raw = isNeg ? '-${grouped.toString()}' : grouped.toString();
    return persianDigits ? toDariDigits(raw) : raw;
  }

  /// Exact mirror of `groupDigitsLTR(value, groupSize)` in `src/shared/lib/formatters.ts`.
  static String groupDigitsLtr(String value, {int groupSize = 4, bool persianDigits = false}) {
    final clean = toEnglishDigits(value).replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return '';
    final chunks = <String>[];
    for (var i = 0; i < clean.length; i += groupSize) {
      final end = (i + groupSize).clamp(0, clean.length);
      chunks.add(clean.substring(i, end));
    }
    final joined = chunks.join(' ');
    return persianDigits ? toDariDigits(joined) : joined;
  }

  /// Converts an integer AFN amount into standard Afghan Dari words (`هشت هزار و شش‌صد و پنجاه و شش`).
  static String numberToDariWords(int value) {
    if (value == 0) return 'صفر';
    if (value < 0) return 'منفی ${numberToDariWords(value.abs())}';

    const ones = <String>[
      '',
      'یک',
      'دو',
      'سه',
      'چهار',
      'پنج',
      'شش',
      'هفت',
      'هشت',
      'نه',
      'ده',
      'یازده',
      'دوازده',
      'سیزده',
      'چهارده',
      'پانزده',
      'شانزده',
      'هفده',
      'هجده',
      'نوزده',
    ];
    const tens = <String>[
      '',
      '',
      'بیست',
      'سی',
      'چهل',
      'پنجاه',
      'شصت',
      'هفتاد',
      'هشتاد',
      'نود',
    ];
    const hundreds = <String>[
      '',
      'یک‌صد',
      'دوصد',
      'سه‌صد',
      'چهارصد',
      'پنج‌صد',
      'شش‌صد',
      'هفت‌صد',
      'هشت‌صد',
      'نه‌صد',
    ];
    const scales = <String>['', 'هزار', 'میلیون', 'میلیارد'];

    String threeDigitWords(int n) {
      final parts = <String>[];
      final h = n ~/ 100;
      final rem = n % 100;
      if (h > 0) parts.add(hundreds[h]);
      if (rem > 0) {
        if (rem < 20) {
          parts.add(ones[rem]);
        } else {
          final t = rem ~/ 10;
          final o = rem % 10;
          parts.add(tens[t]);
          if (o > 0) parts.add(ones[o]);
        }
      }
      return parts.join(' و ');
    }

    var remaining = value;
    var scaleIdx = 0;
    final chunks = <String>[];
    while (remaining > 0 && scaleIdx < scales.length) {
      final group = remaining % 1000;
      if (group > 0) {
        final w = threeDigitWords(group);
        final suffix = scales[scaleIdx];
        chunks.insert(0, suffix.isEmpty ? w : '$w $suffix');
      }
      remaining ~/= 1000;
      scaleIdx++;
    }
    return chunks.join(' و ');
  }

  /// Formats a Solar Hijri date using official Afghanistan month names (`حمل` to `حوت`).
  static String formatAfghanSolarDate({
    required int day,
    required int monthIndex1Based,
    required int year,
  }) {
    final clampedMonth = monthIndex1Based.clamp(1, 12);
    final monthName = solarHijriMonths[clampedMonth - 1];
    return '${toDariDigits(day.toString())} $monthName ${toDariDigits(year.toString())}';
  }

  /// Masks a 16-digit AfPay `9704` card number in strict LTR format.
  static String formatMaskedAfPayPan(String last4) {
    return '\u20669704 •••• •••• $last4\u2069';
  }

  /// Formats a 16-digit AfPay PAN as 4 vertical rows of 4 digits (`WhiteCardSection.tsx`).
  static List<String> formatVerticalFourByFourPan(String pan16, {required bool reveal}) {
    final digits = toEnglishDigits(pan16).replaceAll(RegExp(r'[^0-9]'), '');
    final padded = digits.padRight(16, '0').substring(0, 16);
    if (!reveal) {
      return <String>[
        padded.substring(0, 4),
        '••••',
        '••••',
        padded.substring(12, 16),
      ];
    }
    return <String>[
      padded.substring(0, 4),
      padded.substring(4, 8),
      padded.substring(8, 12),
      padded.substring(12, 16),
    ];
  }

  /// Masks an Afghan phone number when `hidePhoneInReceipts` privacy entitlement is active.
  static String formatPhoneForReceipt(String phone, {required bool hideForPrivacy}) {
    final clean = toEnglishDigits(phone).replaceAll(RegExp(r'[^0-9]'), '');
    final local = clean.startsWith('93')
        ? '0${clean.substring(2)}'
        : (clean.startsWith('0') ? clean : '0$clean');
    if (hideForPrivacy && local.length >= 4) {
      return '${toDariDigits(local.substring(0, 4))} ••• ••• (محرمانه پریمیوم)';
    }
    if (local.length == 10) {
      return toDariDigits(
        '${local.substring(0, 4)} ${local.substring(4, 7)} ${local.substring(7, 10)}',
      );
    }
    return toDariDigits(phone);
  }

  /// Wraps an Afghanistan `+93 7X XXX XXXX` phone or IBAN in Unicode LTR isolate markers.
  static String isolateLtr(String value) => '\u2066$value\u2069';

  /// Converts an Afghan Solar Hijri date (`year`, `month 1..12`, `day 1..31`) to Gregorian `DateTime`.
  static DateTime shamsiToGregorian(int shamsiYear, int shamsiMonth, int shamsiDay) {
    var dayOfYear = 0;
    for (var m = 1; m < shamsiMonth.clamp(1, 12); m++) {
      dayOfYear += m <= 6 ? 31 : 30;
    }
    dayOfYear += shamsiDay.clamp(1, 31) - 1;
    final nowruz = DateTime.utc(shamsiYear + 621, 3, 21);
    return nowruz.add(Duration(days: dayOfYear));
  }

  /// Approximates Hijri Qamari date anchored to `28 عقرب 1405 = 19 Nov 2026 = 9 جمادی‌الثانی 1448`.
  static String approximateHijriQamariLabel(DateTime utcDate) {
    final anchor = DateTime.utc(2026, 11, 19);
    final diffDays = utcDate.difference(anchor).inDays;
    const anchorTotalDays = 1448 * 354.367 + 5 * 29.53 + 9;
    final targetDays = anchorTotalDays + diffDays;
    final year = (targetDays / 354.367).floor();
    final rem = targetDays - year * 354.367;
    final monthIdx = (rem / 29.53).floor().clamp(0, 11);
    final day = (rem - monthIdx * 29.53).round().clamp(1, 30);
    return '${toDariDigits(day.toString())} ${hijriQamariMonths[monthIdx]} ${toDariDigits(year.toString())}';
  }
}
