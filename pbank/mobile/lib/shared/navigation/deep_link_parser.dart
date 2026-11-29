/// Deep-Link & Universal QR Payment Parser (`pbank://` and `https://pay.pbank.af`).
///
/// Hardened against:
/// - Open-redirect / host-spoofing attacks (strictly whitelists `pbank://` and `pay.pbank.af`)
/// - Negative or overflow AFN amounts (strictly `1..=500,000 AFN`)
/// - Script/HTML injection in memo or `@alias` parameters
class ParsedPaymentDeepLink {
  const ParsedPaymentDeepLink({
    required this.recipientAliasOrPhone,
    this.amountAfn,
    this.memoDari,
  });

  final String recipientAliasOrPhone;
  final int? amountAfn;
  final String? memoDari;
}

class DeepLinkPaymentParser {
  const DeepLinkPaymentParser._();

  static const int maxQrTransferAfn = 500000;
  static final RegExp _safeAliasRegex = RegExp(r'^@[a-z0-9._]{3,20}$');
  static final RegExp _safePhoneRegex = RegExp(r'^\+937[0-9]{8}$');

  /// Parses and sanitizes a scanned QR URI or Universal Link (`https://pay.pbank.af/send?to=@ahmad&amount=2500`).
  /// Returns `null` if the URI is malformed, untrusted, or contains unsafe parameters.
  static ParsedPaymentDeepLink? tryParse(String rawUri) {
    final trimmed = rawUri.trim();
    if (trimmed.isEmpty || trimmed.length > 512) return null;

    final Uri uri;
    try {
      uri = Uri.parse(trimmed);
    } on FormatException {
      return null;
    }

    final isPBankScheme = uri.scheme == 'pbank' && (uri.host == 'send' || uri.path == '/send');
    final isVerifiedHttps =
        uri.scheme == 'https' && uri.host == 'pay.pbank.af' && uri.path == '/send';
    if (!isPBankScheme && !isVerifiedHttps) {
      return null;
    }

    final toRaw = uri.queryParameters['to']?.trim();
    if (toRaw == null || toRaw.isEmpty) return null;

    final normalizedTo = toRaw.startsWith('@') ? toRaw.toLowerCase() : toRaw;
    final isValidTarget =
        _safeAliasRegex.hasMatch(normalizedTo) || _safePhoneRegex.hasMatch(normalizedTo);
    if (!isValidTarget) {
      return null;
    }

    int? parsedAmount;
    final amountRaw = uri.queryParameters['amount'];
    if (amountRaw != null && amountRaw.isNotEmpty) {
      final val = int.tryParse(amountRaw);
      if (val == null || val <= 0 || val > maxQrTransferAfn) {
        return null;
      }
      parsedAmount = val;
    }

    String? cleanMemo;
    final memoRaw = uri.queryParameters['memo'];
    if (memoRaw != null && memoRaw.isNotEmpty) {
      // Strip angle brackets and control chars
      final sanitized = memoRaw.replaceAll(RegExp(r'[<>"\x00-\x1F]'), '').trim();
      if (sanitized.isNotEmpty) {
        cleanMemo = sanitized.length > 64 ? sanitized.substring(0, 64) : sanitized;
      }
    }

    return ParsedPaymentDeepLink(
      recipientAliasOrPhone: normalizedTo,
      amountAfn: parsedAmount,
      memoDari: cleanMemo,
    );
  }
}
