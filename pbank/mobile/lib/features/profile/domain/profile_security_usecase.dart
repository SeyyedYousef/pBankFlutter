import '../../../entities/banking_models.dart';

/// Pure Dart Domain Rules for Profile & Security Center (DAB Tier Limits & Security Score).
/// Zero Flutter UI imports.
class SecurityPostureSummary {
  const SecurityPostureSummary({
    required this.scoreOutOf100,
    required this.dailyLimitAfn,
    required this.monthlyLimitAfn,
  });

  final int scoreOutOf100;
  final int dailyLimitAfn;
  final int monthlyLimitAfn;
}

class EvaluateSecurityPostureUseCase {
  const EvaluateSecurityPostureUseCase();

  SecurityPostureSummary execute({
    required DabKycTierEntity tier,
    required bool hardwareKeyBound,
    required bool biometricLockEnabled,
  }) {
    var score = 40;
    if (hardwareKeyBound) score += 35;
    if (biometricLockEnabled) score += 15;
    if (tier != DabKycTierEntity.tier1Basic) score += 10;

    final (daily, monthly) = switch (tier) {
      DabKycTierEntity.tier1Basic => (50000, 250000),
      DabKycTierEntity.tier2Verified => (250000, 2500000),
      DabKycTierEntity.tier3Platinum => (1000000, 10000000),
    };

    return SecurityPostureSummary(
      scoreOutOf100: score,
      dailyLimitAfn: daily,
      monthlyLimitAfn: monthly,
    );
  }
}
