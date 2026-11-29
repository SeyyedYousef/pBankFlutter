/// Pure Dart Domain Validator for AfPay `9704` BIN White Card linking & factory color detection.
enum WhiteCardFinish { platinumObsidian, pistachioGlow, kabulIvory }

class WhiteCardValidationResult {
  const WhiteCardValidationResult({
    required this.isValid,
    this.last4,
    this.finish,
    this.errorDari,
  });

  final bool isValid;
  final String? last4;
  final WhiteCardFinish? finish;
  final String? errorDari;
}

class WhiteCardValidator {
  const WhiteCardValidator();

  WhiteCardValidationResult validatePan(String panRaw) {
    final digits = panRaw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != 16 || !digits.startsWith('9704')) {
      return const WhiteCardValidationResult(
        isValid: false,
        errorDari: 'شماره کارت باید ۱۶ رقم و با پیش‌شماره ۹۷۰۴ (AfPay) شروع شود',
      );
    }

    var sum = 0;
    for (var i = 0; i < digits.length; i++) {
      var d = int.parse(digits[digits.length - 1 - i]);
      if (i.isOdd) {
        d *= 2;
        if (d > 9) d -= 9;
      }
      sum += d;
    }
    if (sum % 10 != 0) {
      return const WhiteCardValidationResult(
        isValid: false,
        errorDari: 'شماره کارت واردشده معتبر نیست',
      );
    }

    final batch = digits.substring(4, 6);
    final finish = switch (batch) {
      '10' || '11' => WhiteCardFinish.pistachioGlow,
      '20' || '21' => WhiteCardFinish.kabulIvory,
      _ => WhiteCardFinish.platinumObsidian,
    };

    return WhiteCardValidationResult(
      isValid: true,
      last4: digits.substring(12, 16),
      finish: finish,
    );
  }
}
