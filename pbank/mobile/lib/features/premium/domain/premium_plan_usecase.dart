/// Pure Dart Domain Model & Decoy Pricing Rules for PBank Premium (6-Month 590 AFN Hero Anchor).
/// Zero Flutter UI imports.
enum PremiumTierPlan {
  monthly(priceAfn: 149, durationDays: 30, isRecommendedAnchor: false),
  sixMonth(priceAfn: 590, durationDays: 180, isRecommendedAnchor: true),
  annual(priceAfn: 990, durationDays: 365, isRecommendedAnchor: false);

  const PremiumTierPlan({
    required this.priceAfn,
    required this.durationDays,
    required this.isRecommendedAnchor,
  });

  final int priceAfn;
  final int durationDays;
  final bool isRecommendedAnchor;

  int get effectiveMonthlyAfn => (priceAfn * 30) ~/ durationDays;
}

class ValidateCustomPBankAliasUseCase {
  const ValidateCustomPBankAliasUseCase();

  bool isValidAlias(String rawAlias) {
    final clean = rawAlias.trim().replaceFirst(RegExp(r'^@'), '');
    return RegExp(r'^[a-z0-9._]{3,20}$').hasMatch(clean);
  }
}
