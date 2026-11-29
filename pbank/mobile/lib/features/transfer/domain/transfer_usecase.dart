import '../../../entities/banking_models.dart';

/// Pure Dart Domain UseCase for P2P AFN Transfer Validation & 10-Second Universal Undo.
/// Zero Flutter UI imports.
class TransferValidationResult {
  const TransferValidationResult._({required this.isValid, this.errorDari});

  const TransferValidationResult.valid() : this._(isValid: true);
  const TransferValidationResult.invalid(String messageDari)
      : this._(isValid: false, errorDari: messageDari);

  final bool isValid;
  final String? errorDari;
}

class ValidateP2PTransferUseCase {
  const ValidateP2PTransferUseCase();

  static const int universalUndoWindowSeconds = 10;

  int singleTxLimitAfn(DabKycTierEntity tier) {
    switch (tier) {
      case DabKycTierEntity.tier1Basic:
        return 25000;
      case DabKycTierEntity.tier2Verified:
        return 150000;
      case DabKycTierEntity.tier3Platinum:
        return 500000;
    }
  }

  TransferValidationResult execute({
    required WalletAccountEntity sender,
    required String recipientHandleOrPhone,
    required int amountAfn,
  }) {
    if (recipientHandleOrPhone.trim().length < 3) {
      return const TransferValidationResult.invalid('شناسه پی‌بانک یا شماره موبایل گیرنده را وارد کنید');
    }
    if (amountAfn <= 0) {
      return const TransferValidationResult.invalid('مبلغ انتقال باید بزرگ‌تر از صفر افغانی باشد');
    }
    if (amountAfn > sender.balanceAfn) {
      return const TransferValidationResult.invalid('موجودی حساب برای این انتقال پول کافی نیست');
    }
    final cap = singleTxLimitAfn(sender.kycTier);
    if (amountAfn > cap) {
      return TransferValidationResult.invalid(
        'سقف هر انتقال در سطح فعلی حساب $cap افغانی است',
      );
    }
    return const TransferValidationResult.valid();
  }
}
