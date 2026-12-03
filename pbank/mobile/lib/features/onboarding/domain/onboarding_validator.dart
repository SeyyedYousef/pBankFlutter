import '../../../entities/banking_models.dart';

/// Pure Dart Domain Validator for PBank Onboarding (Afghan MSISDN + 5/6-digit OTP + @username).
class OnboardingValidator {
  const OnboardingValidator();

  static const Set<String> _validPrefixes = <String>{
    '70',
    '71',
    '72',
    '73',
    '74',
    '76',
    '77',
    '78',
    '79',
  };

  static const Set<String> _reservedUsernames = <String>{
    'admin',
    'pbank',
    'pishgam',
    'support',
    'kabul',
    'wallet',
    'satoshi',
    'ahmad',
  };

  String normalizeNineDigitLocal(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0093')) return digits.substring(4);
    if (digits.startsWith('93') && digits.length >= 11) return digits.substring(2);
    if (digits.startsWith('0')) return digits.substring(1);
    return digits;
  }

  AfghanTelecomCarrier? detectCarrier(String raw) {
    final local = normalizeNineDigitLocal(raw);
    if (local.length < 2) return null;
    return switch (local.substring(0, 2)) {
      '79' || '72' => AfghanTelecomCarrier.roshan,
      '78' || '73' => AfghanTelecomCarrier.etisalat,
      '77' || '76' => AfghanTelecomCarrier.atoma,
      '70' || '71' => AfghanTelecomCarrier.awcc,
      '74' => AfghanTelecomCarrier.salaam,
      _ => null,
    };
  }

  String carrierNameDari(AfghanTelecomCarrier? carrier) {
    return switch (carrier) {
      AfghanTelecomCarrier.roshan => 'روشن',
      AfghanTelecomCarrier.etisalat => 'اتصالات',
      AfghanTelecomCarrier.atoma => 'اتوما',
      AfghanTelecomCarrier.awcc => 'افغان بیسیم',
      AfghanTelecomCarrier.salaam => 'سلام',
      null => 'تشخیص خودکار شبکه',
    };
  }

  String? validateAfghanPhone(String raw) {
    final local = normalizeNineDigitLocal(raw);
    if (local.length != 9 || !local.startsWith('7')) {
      return 'شماره موبایل افغانی باید ۹ رقم پس از +93 و با ۷ شروع شود';
    }
    if (!_validPrefixes.contains(local.substring(0, 2))) {
      return 'پیش‌شماره این شبکه مخابراتی در افغانستان معتبر نیست';
    }
    return null;
  }

  String? validateOtp(String otp) {
    if (!RegExp(r'^[0-9]{5,6}$').hasMatch(otp.trim())) {
      return 'کد تأیید پیام (اس‌ام‌اس) معتبر نیست';
    }
    return null;
  }

  String? validateSixDigitOtp(String otp) {
    if (!RegExp(r'^[0-9]{6}$').hasMatch(otp)) {
      return 'کد تأیید پیام (اس‌ام‌اس) باید دقیقاً ۶ رقم باشد';
    }
    return null;
  }

  String? validateUsername(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    if (!RegExp(r'^[a-z][a-z0-9_]{3,23}$').hasMatch(cleaned)) {
      return 'شناسه باید ۴ تا ۲۴ کاراکتر انگلیسی کوچک، عدد یا زیرخط باشد';
    }
    if (cleaned.contains('__') || cleaned.endsWith('_')) {
      return 'شناسه نمی‌تواند زیرخط تکراری یا پایانی داشته باشد';
    }
    if (_reservedUsernames.contains(cleaned)) {
      return 'این شناسه رزرو رسمی پی‌بانک است';
    }
    return null;
  }
}
