/// Standard Afghan Dari (`fa_AF`) Screen-Reader Accessibility (`Semantics`) Labels.
///
/// Ensures Android TalkBack and iOS VoiceOver announce every AFN currency amount,
/// verified pioneer badge, 10-second Undo button, and AfPay card action in clear Dari.
class PBankSemantics {
  const PBankSemantics._();

  static String balanceCardAnnouncement(String formattedAfn) {
    return 'موجودی قابل برداشت حساب شما: $formattedAfn';
  }

  static String transactionRowAnnouncement({
    required String counterpartyName,
    required bool isVerified,
    required bool isInbound,
    required String formattedAfn,
    required String solarDate,
    required bool isSeen,
  }) {
    final dir = isInbound ? 'دریافت از' : 'ارسال به';
    final badge = isVerified ? '، کاربر تأییدشده پی‌بانک' : '';
    final seen = (!isInbound && isSeen) ? '، دیده شد توسط گیرنده' : '';
    return '$dir $counterpartyName$badge، مبلغ $formattedAfn، تاریخ $solarDate$seen';
  }

  static String undoCountdownAnnouncement(int remainingSeconds) {
    return 'دکمه لغو فوری انتقال پول، $remainingSeconds ثانیه فرصت باقی مانده است';
  }

  static String rewardsVaultAnnouncement(String formattedAfn) {
    return 'گاوصندوق پاداش آماده انتقال فوری به موجودی: $formattedAfn';
  }
}
