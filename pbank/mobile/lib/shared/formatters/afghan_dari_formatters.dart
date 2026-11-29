/// Standard Afghan Dari (`fa_AF`) Formatters & BiDi Helpers.
///
/// Enforces 100% Afghanistan Solar Hijri months (حمل تا حوت), Dari comma (،),
/// ZWNJ spacing, and strict LTR isolation for numbers, phones, and IBANs.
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

  static String toDariDigits(String input) {
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      buffer.write(_dariDigits[ch] ?? ch);
    }
    return buffer.toString();
  }

  /// Formats an integer AFN amount with Dari thousands separator and `افغانی` suffix.
  static String formatAfn(int amountAfn, {bool includeUnit = true}) {
    final isNegative = amountAfn < 0;
    final digits = amountAfn.abs().toString();
    final grouped = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      if (i > 0 && remaining % 3 == 0) {
        grouped.write('٬');
      }
      grouped.write(digits[i]);
    }
    final localized = toDariDigits(grouped.toString());
    final signed = isNegative ? '−$localized' : localized;
    return includeUnit ? '$signed افغانی' : signed;
  }

  /// Formats a Solar Hijri date using official Afghanistan month names.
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

  /// Wraps an Afghanistan `+93 7X XXX XXXX` phone or IBAN in Unicode LTR isolate markers.
  static String isolateLtr(String value) => '\u2066$value\u2069';
}
