/// FSD Layer 3 (`entities/`): Core immutable domain models shared across features.
///
/// Imports ZERO feature files and ZERO app files.

enum DabKycTierEntity { tier1Basic, tier2Verified, tier3Platinum }

enum TransferPhaseStatus { pendingUndoWindow, posted, voidedByUndo }

enum AfghanTelecomCarrier { roshan, etisalat, atoma, awcc, salaam }

class WalletAccountEntity {
  const WalletAccountEntity({
    required this.accountId,
    required this.fullNameDari,
    required this.pbankAlias,
    required this.afghanIban,
    required this.balanceAfn,
    required this.kycTier,
    required this.isPremium,
  });

  final String accountId;
  final String fullNameDari;
  final String pbankAlias;
  final String afghanIban;
  final int balanceAfn;
  final DabKycTierEntity kycTier;
  final bool isPremium;
}

class TransactionRecordEntity {
  const TransactionRecordEntity({
    required this.id,
    required this.counterpartyName,
    required this.counterpartyAlias,
    required this.amountAfn,
    required this.isInbound,
    required this.status,
    required this.isSeenByRecipient,
    required this.isVerifiedRecipient,
    required this.solarDateLabel,
    this.undoRemainingSeconds = 0,
  });

  final String id;
  final String counterpartyName;
  final String counterpartyAlias;
  final int amountAfn;
  final bool isInbound;
  final TransferPhaseStatus status;
  final bool isSeenByRecipient;
  final bool isVerifiedRecipient;
  final String solarDateLabel;
  final int undoRemainingSeconds;
}

class RewardsSnapshotEntity {
  const RewardsSnapshotEntity({
    required this.tierNameDari,
    required this.cashbackPercentLabel,
    required this.claimableVaultAfn,
    required this.season1ClaimedAfn,
    required this.season1CapAfn,
    required this.streakDays,
    required this.streakShields,
    required this.p2pDone,
    required this.billsDone,
    required this.activeDaysDone,
  });

  final String tierNameDari;
  final String cashbackPercentLabel;
  final int claimableVaultAfn;
  final int season1ClaimedAfn;
  final int season1CapAfn;
  final int streakDays;
  final int streakShields;
  final int p2pDone;
  final int billsDone;
  final int activeDaysDone;
}
