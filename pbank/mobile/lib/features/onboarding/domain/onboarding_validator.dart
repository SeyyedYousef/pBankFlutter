/// Pure Dart Domain Validator for PBank Onboarding (Afghan MSISDN + 6-digit OTP + 4-digit Passcode).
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

  String? validateAfghanPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final local = digits.startsWith('93')
        ? digits.substring(2)
        : (digits.startsWith('0') ? digits.substring(1) : digits);

    if (local.length != 9 || !local.startsWith('7')) {
      return 'شماره موبایل افغانی باید ۹ رقم و با ۷ شروع شود';
    }
    if (!_validPrefixes.contains(local.substring(0, 2))) {
      return 'پیش‌شماره این شبکه مخابراتی در افغانستان معتبر نیست';
    }
    return null;
  }

  String? validateSixDigitOtp(String otp) {
    if (!RegExp(r'^[0-9]{6}$').hasMatch(otp)) {
      return 'کد تأیید پیام (اس‌ام‌اس) باید دقیقاً ۶ رقم باشد';
    }
    return null;
  }
}
