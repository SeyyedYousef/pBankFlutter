import '../../../entities/banking_models.dart';

/// Pure Dart Domain Rules for PBank Rewards (π-Cycle 3.14%, 3-1-4 Pulse, 164 AFN Cap & White-Hat Streak Shield).
/// Zero Flutter UI imports.
class EvaluateRewardsVaultUseCase {
  const EvaluateRewardsVaultUseCase();

  static const int season1MaxCapAfn = 164;

  bool isPulse314Complete(RewardsSnapshotEntity snapshot) {
    return snapshot.p2pDone >= 3 && snapshot.billsDone >= 1 && snapshot.activeDaysDone >= 4;
  }

  int remainingSeasonCapAfn(RewardsSnapshotEntity snapshot) {
    final rem = season1MaxCapAfn - (snapshot.season1ClaimedAfn + snapshot.claimableVaultAfn);
    return rem < 0 ? 0 : rem;
  }
}
