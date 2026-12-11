import 'dart:math' as math;

/// ============================================================================
/// AFGHANISTAN BANKING REGULATORY & AIB / DAB / FINTRACA COMPLIANCE ENGINE
/// ============================================================================
/// Pure Dart shared domain module (zero Flutter/feature imports).
/// Encodes statutory Afghanistan banking controls aligned with:
/// - Da Afghanistan Bank (DAB) Banking Law & Electronic Money Institution (EMI) Rules
/// - Afghanistan International Bank (AIB) Wolfsberg Group AML/CDD/EDD & Sanctions Framework
/// - FinTRACA AML-PC Law: 500,000 AFN Statutory LCTR, 3-Working-Day STR SLA, 10-Year Retention
/// - DAB National Shariah Governance Framework (AAOIFI / Zero-Riba Islamic Banking)

enum AfghanShariaContract {
  wadiah,
  wakalah,
  hawalah,
  hibah,
  qardHasan,
}

enum AfghanDueDiligenceLevel {
  simplifiedSdd,
  standardCdd,
  enhancedEdd,
}

enum SanctionsVerdict {
  clear,
  pepEnhancedReview,
  blockedSanctioned,
}

class SanctionsScreeningResult {
  const SanctionsScreeningResult({
    required this.verdict,
    required this.highestSimilarity,
    this.matchedList,
    this.matchedPattern,
    this.reasonDari,
  });

  final SanctionsVerdict verdict;
  final double highestSimilarity;
  final String? matchedList;
  final String? matchedPattern;
  final String? reasonDari;

  bool get isBlocked => verdict == SanctionsVerdict.blockedSanctioned;
  bool get requiresEdd => verdict == SanctionsVerdict.pepEnhancedReview;
}

class FintracaComplianceVerdict {
  const FintracaComplianceVerdict({
    required this.allowed,
    required this.requiresLctr,
    required this.requiresStr,
    required this.dueDiligenceLevel,
    required this.retentionYears,
    required this.retainUntilUtc,
    this.strFilingDeadlineUtc,
    this.riskFlags = const <String>[],
    this.reasonDari,
  });

  final bool allowed;
  final bool requiresLctr;
  final bool requiresStr;
  final AfghanDueDiligenceLevel dueDiligenceLevel;
  final int retentionYears;
  final DateTime retainUntilUtc;
  final DateTime? strFilingDeadlineUtc;
  final List<String> riskFlags;
  final String? reasonDari;
}

class ShariahAuditVerdict {
  const ShariahAuditVerdict({
    required this.compliant,
    required this.contract,
    this.violationCode,
    this.reasonDari,
  });

  final bool compliant;
  final AfghanShariaContract contract;
  final String? violationCode;
  final String? reasonDari;
}

class AfghanBankingComplianceEngine {
  const AfghanBankingComplianceEngine._();

  /// Statutory Large Cash Transaction Report (LCTR) threshold under Afghanistan AML-PC Law.
  static const int fintracaStatutoryLctrAfn = 500000;

  /// Sub-threshold high-velocity structuring alert band monitored alongside LCTR.
  static const int fintracaStructuringBandAfn = 100000;

  /// DAB Simplified Due Diligence (SDD) balance/transaction ceiling for low-risk retail tiers.
  static const int dabSddCeilingAfn = 200000;

  /// DAB Electronic Money Institution (EMI) mobile-money cross-border remittance cap.
  static const int dabEmiRemittanceCapAfn = 150000;

  /// Statutory FinTRACA & AIB immutable audit record retention period (years).
  static const int statutoryRecordRetentionYears = 10;

  /// Mandatory FinTRACA Suspicious Transaction Report (STR) filing SLA in working days.
  static const int fintracaStrSlaWorkingDays = 3;

  /// Representative UNSC / OFAC / EU / National designated test patterns & synthetic high-risk entries
  /// for deterministic offline pre-screening before core sanctions gateway settlement.
  static const List<({String listName, String canonicalName})> _sanctionsWatchlist =
      <({String listName, String canonicalName})>[
    (listName: 'UNSC-1988', canonicalName: 'haqqani network treasury'),
    (listName: 'OFAC-SDN', canonicalName: 'al qaida finance bureau'),
    (listName: 'OFAC-SDN', canonicalName: 'isis khorasan hawala'),
    (listName: 'EU-SANCTIONS', canonicalName: 'lazarus group treasury'),
    (listName: 'NATIONAL-FINTRACA', canonicalName: 'sanctioned shell exchange'),
  ];

  /// Representative Politically Exposed Person (PEP) role/title markers triggering AIB EDD.
  static const List<String> _pepIndicators = <String>[
    'minister',
    'governor',
    'ambassador',
    'senator',
    'general',
    'deputy minister',
    'وزیر',
    'والی',
    'سفیر',
    'معین',
    'قوماندان',
  ];

  /// Normalizes Dari/Arabic/Latin strings (unifying ک/ك, ی/ي, stripping diacritics & punctuation).
  static String normalizeName(String raw) {
    final lower = raw
        .toLowerCase()
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
        .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return lower;
  }

  /// Jaro-Winkler string similarity in `[0.0, 1.0]` used by Wolfsberg/AIB fuzzy sanctions screening.
  static double jaroWinklerSimilarity(String s1, String s2) {
    final a = normalizeName(s1);
    final b = normalizeName(s2);
    if (a.isEmpty || b.isEmpty) return 0.0;
    if (a == b) return 1.0;

    final matchDistance = math.max(0, (math.max(a.length, b.length) ~/ 2) - 1);
    final aMatches = List<bool>.filled(a.length, false);
    final bMatches = List<bool>.filled(b.length, false);

    var matches = 0;
    for (var i = 0; i < a.length; i++) {
      final start = math.max(0, i - matchDistance);
      final end = math.min(i + matchDistance + 1, b.length);
      for (var j = start; j < end; j++) {
        if (bMatches[j]) continue;
        if (a.codeUnitAt(i) != b.codeUnitAt(j)) continue;
        aMatches[i] = true;
        bMatches[j] = true;
        matches += 1;
        break;
      }
    }
    if (matches == 0) return 0.0;

    var transpositions = 0;
    var k = 0;
    for (var i = 0; i < a.length; i++) {
      if (!aMatches[i]) continue;
      while (!bMatches[k]) {
        k += 1;
      }
      if (a.codeUnitAt(i) != b.codeUnitAt(k)) {
        transpositions += 1;
      }
      k += 1;
    }

    final m = matches.toDouble();
    final jaro = ((m / a.length) + (m / b.length) + ((m - transpositions / 2.0) / m)) / 3.0;

    var prefix = 0;
    final maxPrefix = math.min(4, math.min(a.length, b.length));
    for (var i = 0; i < maxPrefix; i++) {
      if (a.codeUnitAt(i) == b.codeUnitAt(i)) {
        prefix += 1;
      } else {
        break;
      }
    }
    return jaro + (prefix * 0.1 * (1.0 - jaro));
  }

  /// Screens a counterparty name/memo against UNSC/OFAC/EU/FinTRACA lists & PEP markers.
  static SanctionsScreeningResult screenCounterparty({
    required String counterpartyName,
    String counterpartyAlias = '',
    bool declaredPep = false,
  }) {
    final combined = normalizeName('$counterpartyName $counterpartyAlias');
    final normName = normalizeName(counterpartyName);

    var bestScore = 0.0;
    String? bestList;
    String? bestPattern;

    for (final entry in _sanctionsWatchlist) {
      final scoreName = jaroWinklerSimilarity(normName, entry.canonicalName);
      final containsExact = combined.contains(entry.canonicalName);
      final score = containsExact ? 1.0 : scoreName;
      if (score > bestScore) {
        bestScore = score;
        bestList = entry.listName;
        bestPattern = entry.canonicalName;
      }
    }

    if (bestScore >= 0.88) {
      return SanctionsScreeningResult(
        verdict: SanctionsVerdict.blockedSanctioned,
        highestSimilarity: bestScore,
        matchedList: bestList,
        matchedPattern: bestPattern,
        reasonDari:
            'این انتقال به دلیل تطابق با فهرست تحریم‌های بین‌المللی و مقررات فینتراکا مسدود شد.',
      );
    }

    final isPep = declaredPep ||
        _pepIndicators.any((String marker) => combined.contains(normalizeName(marker)));
    if (isPep) {
      return SanctionsScreeningResult(
        verdict: SanctionsVerdict.pepEnhancedReview,
        highestSimilarity: bestScore,
        reasonDari:
            'گیرنده در رده اشخاص دارای نفوذ سیاسی (PEP) است؛ بررسی تکمیلی (EDD) الزامی می‌باشد.',
      );
    }

    return SanctionsScreeningResult(
      verdict: SanctionsVerdict.clear,
      highestSimilarity: bestScore,
    );
  }

  /// Computes FinTRACA 3-working-day STR filing deadline (skipping Friday banking weekend in Afghanistan).
  static DateTime computeStrFilingDeadlineUtc(DateTime detectedAtUtc) {
    var cursor = detectedAtUtc.toUtc();
    var workingDaysAdded = 0;
    while (workingDaysAdded < fintracaStrSlaWorkingDays) {
      cursor = cursor.add(const Duration(days: 1));
      if (cursor.weekday != DateTime.friday) {
        workingDaysAdded += 1;
      }
    }
    return cursor;
  }

  /// Evaluates a transaction against DAB, AIB (Wolfsberg), and FinTRACA AML-PC statutory rules.
  static FintracaComplianceVerdict evaluateTransactionCompliance({
    required int amountAfn,
    required int kycTierLevel,
    required String counterpartyName,
    String counterpartyAlias = '',
    bool isInternationalRemittance = false,
    bool declaredPep = false,
    bool eddApproved = false,
    List<({int amountAfn, DateTime timestamp})> recent24hOutbound =
        const <({int amountAfn, DateTime timestamp})>[],
    DateTime? nowUtc,
  }) {
    final ts = (nowUtc ?? DateTime.now()).toUtc();
    final retainUntil = DateTime.utc(
      ts.year + statutoryRecordRetentionYears,
      ts.month,
      ts.day,
      ts.hour,
      ts.minute,
      ts.second,
    );
    final flags = <String>[];

    // 1. UNSC / OFAC / EU / FinTRACA Sanctions & PEP screening
    final sanctions = screenCounterparty(
      counterpartyName: counterpartyName,
      counterpartyAlias: counterpartyAlias,
      declaredPep: declaredPep,
    );
    if (sanctions.isBlocked) {
      flags.add('SANCTIONS_MATCH:${sanctions.matchedList ?? 'WATCHLIST'}');
      return FintracaComplianceVerdict(
        allowed: false,
        requiresLctr: amountAfn >= fintracaStatutoryLctrAfn,
        requiresStr: true,
        dueDiligenceLevel: AfghanDueDiligenceLevel.enhancedEdd,
        retentionYears: statutoryRecordRetentionYears,
        retainUntilUtc: retainUntil,
        strFilingDeadlineUtc: computeStrFilingDeadlineUtc(ts),
        riskFlags: flags,
        reasonDari: sanctions.reasonDari,
      );
    }

    // 2. DAB EMI International Mobile-Money Remittance Cap (150,000 AFN)
    if (isInternationalRemittance && amountAfn > dabEmiRemittanceCapAfn) {
      flags.add('DAB_EMI_REMITTANCE_CAP_EXCEEDED');
      return FintracaComplianceVerdict(
        allowed: false,
        requiresLctr: amountAfn >= fintracaStatutoryLctrAfn,
        requiresStr: false,
        dueDiligenceLevel: AfghanDueDiligenceLevel.enhancedEdd,
        retentionYears: statutoryRecordRetentionYears,
        retainUntilUtc: retainUntil,
        riskFlags: flags,
        reasonDari:
            'سقف حواله بین‌المللی پول موبایلی طبق مقررات د افغانستان بانک ۱۵۰٬۰۰۰ افغانی است.',
      );
    }

    // 3. DAB SDD Ceiling (<= 200,000 AFN for Tier 1 SDD accounts)
    if (kycTierLevel <= 1 && amountAfn > dabSddCeilingAfn) {
      flags.add('DAB_SDD_CEILING_EXCEEDED');
      return FintracaComplianceVerdict(
        allowed: false,
        requiresLctr: amountAfn >= fintracaStatutoryLctrAfn,
        requiresStr: false,
        dueDiligenceLevel: AfghanDueDiligenceLevel.simplifiedSdd,
        retentionYears: statutoryRecordRetentionYears,
        retainUntilUtc: retainUntil,
        riskFlags: flags,
        reasonDari:
            'مبلغ از سقف احراز هویت ساده (۲۰۰٬۰۰۰ افغانی) بیشتر است؛ ارتقا به سطح دو یا سه الزامی می‌باشد.',
      );
    }

    // 4. PEP Enhanced Due Diligence gate (AIB / Wolfsberg standard)
    if (sanctions.requiresEdd && !eddApproved) {
      flags.add('PEP_EDD_REQUIRED');
      return FintracaComplianceVerdict(
        allowed: false,
        requiresLctr: amountAfn >= fintracaStatutoryLctrAfn,
        requiresStr: false,
        dueDiligenceLevel: AfghanDueDiligenceLevel.enhancedEdd,
        retentionYears: statutoryRecordRetentionYears,
        retainUntilUtc: retainUntil,
        riskFlags: flags,
        reasonDari: sanctions.reasonDari,
      );
    }

    // 5. Rolling 24h structuring check (both 500k statutory LCTR evasion & 100k sub-threshold smurfing)
    var sum24h = amountAfn;
    var count24h = 1;
    for (final tx in recent24hOutbound) {
      if (ts.difference(tx.timestamp).abs() <= const Duration(hours: 24) && tx.amountAfn > 0) {
        sum24h += tx.amountAfn;
        count24h += 1;
      }
    }

    final requiresLctr = amountAfn >= fintracaStatutoryLctrAfn || sum24h >= fintracaStatutoryLctrAfn;
    if (requiresLctr) {
      flags.add('FINTRACA_LCTR_500K');
    }

    final evadingLctr =
        count24h >= 2 && amountAfn < fintracaStatutoryLctrAfn && sum24h >= fintracaStatutoryLctrAfn;
    final smurfingSubBand = count24h >= 3 &&
        amountAfn < fintracaStructuringBandAfn &&
        sum24h >= fintracaStructuringBandAfn;
    final requiresStr = evadingLctr || smurfingSubBand;

    if (evadingLctr) {
      flags.add('FINTRACA_LCTR_STRUCTURING_STR');
    } else if (smurfingSubBand) {
      flags.add('FINTRACA_SUBTHRESHOLD_SMURFING_STR');
    }

    final ddLevel = (requiresLctr || sanctions.requiresEdd || kycTierLevel >= 3)
        ? AfghanDueDiligenceLevel.enhancedEdd
        : (amountAfn <= dabSddCeilingAfn && kycTierLevel <= 1)
            ? AfghanDueDiligenceLevel.simplifiedSdd
            : AfghanDueDiligenceLevel.standardCdd;

    return FintracaComplianceVerdict(
      allowed: true,
      requiresLctr: requiresLctr,
      requiresStr: requiresStr,
      dueDiligenceLevel: ddLevel,
      retentionYears: statutoryRecordRetentionYears,
      retainUntilUtc: retainUntil,
      strFilingDeadlineUtc: requiresStr ? computeStrFilingDeadlineUtc(ts) : null,
      riskFlags: flags,
    );
  }

  /// Validates zero-riba Islamic banking rules under DAB National Shariah Governance Framework.
  static ShariahAuditVerdict auditShariahCompliance({
    required AfghanShariaContract contract,
    required int principalAfn,
    int flatServiceFeeAfn = 0,
    int interestRateBps = 0,
    bool hasCompoundingLatePenalty = false,
    bool guaranteesFixedReturnOnCustody = false,
  }) {
    if (principalAfn <= 0) {
      return ShariahAuditVerdict(
        compliant: false,
        contract: contract,
        violationCode: 'INVALID_PRINCIPAL',
        reasonDari: 'مبلغ اصل تراکنش باید بزرگ‌تر از صفر باشد.',
      );
    }
    if (interestRateBps != 0) {
      return ShariahAuditVerdict(
        compliant: false,
        contract: contract,
        violationCode: 'RIBA_INTEREST_FORBIDDEN',
        reasonDari:
            'اعمال هرگونه بهره یا سود درصدی (ربا) خلاف چارچوب بانکداری اسلامی د افغانستان بانک است.',
      );
    }
    if (hasCompoundingLatePenalty) {
      return ShariahAuditVerdict(
        compliant: false,
        contract: contract,
        violationCode: 'COMPOUNDING_PENALTY_FORBIDDEN',
        reasonDari: 'جریمه مرکب تأخیر در قراردادهای اسلامی مجاز نیست.',
      );
    }
    if (guaranteesFixedReturnOnCustody &&
        (contract == AfghanShariaContract.wadiah || contract == AfghanShariaContract.qardHasan)) {
      return ShariahAuditVerdict(
        compliant: false,
        contract: contract,
        violationCode: 'GUARANTEED_RETURN_ON_WADIAH_FORBIDDEN',
        reasonDari: 'شرط سود ثابت بر امانت (ودیعه) یا قرض‌الحسنه از نظر شرعی مجاز نیست.',
      );
    }
    if (flatServiceFeeAfn < 0) {
      return ShariahAuditVerdict(
        compliant: false,
        contract: contract,
        violationCode: 'NEGATIVE_FEE_FORBIDDEN',
        reasonDari: 'اجرت خدمات نمی‌تواند منفی باشد.',
      );
    }
    if (flatServiceFeeAfn > 0 &&
        (contract == AfghanShariaContract.hibah || contract == AfghanShariaContract.qardHasan)) {
      return ShariahAuditVerdict(
        compliant: false,
        contract: contract,
        violationCode: 'FEE_ON_HIBAH_OR_QARD_FORBIDDEN',
        reasonDari: 'دریافت کارمزد بر هبه یا قرض‌الحسنه مجاز نیست.',
      );
    }
    return ShariahAuditVerdict(compliant: true, contract: contract);
  }
}
