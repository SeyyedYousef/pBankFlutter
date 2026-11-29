import '../../../entities/banking_models.dart';

/// Pure Dart Domain Repository Interface & Overview Calculator for Home Feature Slice.
/// Zero Flutter UI imports.
abstract interface class HomeWalletRepository {
  Future<WalletAccountEntity> fetchWalletAccount();
  Future<List<TransactionRecordEntity>> fetchRecentTransactions();
}

class CalculateSpendableHeadroomUseCase {
  const CalculateSpendableHeadroomUseCase();

  int remainingDailyLimitAfn({
    required DabKycTierEntity tier,
    required int spentTodayAfn,
  }) {
    final cap = switch (tier) {
      DabKycTierEntity.tier1Basic => 50000,
      DabKycTierEntity.tier2Verified => 250000,
      DabKycTierEntity.tier3Platinum => 1000000,
    };
    final rem = cap - spentTodayAfn;
    return rem < 0 ? 0 : rem;
  }
}
