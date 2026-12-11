/// FSD Layer 3 (`entities/`): Core immutable domain models shared across all 10 feature slices.
///
/// Imports ZERO feature files and ZERO app files.

enum DabKycTierEntity { tier1Basic, tier2Verified, tier3Platinum }

enum TransferPhaseStatus { pendingUndoWindow, posted, voidedByUndo }

enum AfghanTelecomCarrier { roshan, etisalat, atoma, awcc, salaam }

enum ShariaContractKind { hawala, wadiah, wakalah, hibah, tabarru }

extension ShariaContractKindLabel on ShariaContractKind {
  String get dariLabel => switch (this) {
        ShariaContractKind.hawala => 'انتقال فوری داخلی',
        ShariaContractKind.wadiah => 'افزودن مستقیم پول',
        ShariaContractKind.wakalah => 'خرید کریدت موبایل',
        ShariaContractKind.hibah => 'پاداش ماموریت',
        ShariaContractKind.tabarru => 'تبرع و زکات شرعی',
      };
}

class WalletAccountEntity {
  const WalletAccountEntity({
    required this.accountId,
    required this.fullNameDari,
    required this.pbankAlias,
    required this.afghanIban,
    required this.balanceAfn,
    required this.kycTier,
    required this.isPremium,
    this.phone = '0799 000 000',
    this.bioDari = '',
    this.birthDateDari = '۱۴۰۰/۰۱/۰۱',
    this.tazkiraNumber = '1400-0100-00001',
    this.fatherNameDari = 'ثبت‌شده در سامانه تذکره',
    this.avatarAsset = '',
    this.monthlySpentAfn = 0,
    this.kycStatus = 'verified',
    this.kycNfcChipVerified = true,
    this.kycLivenessVerified = true,
    this.kycVerifiedAtSolar = '۱۴۰۵/۰۹/۱۵',
    this.kycRejectionReasonDari = '',
    this.kycBranchBookingCode = '',
    this.kycBranchNameDari = '',
    this.kycBranchSlotDari = '',
    this.kycBranchHandoverPin = '',
  });

  final String accountId;
  final String fullNameDari;
  final String pbankAlias;
  final String afghanIban;
  final int balanceAfn;
  final DabKycTierEntity kycTier;
  final bool isPremium;
  final String phone;
  final String bioDari;
  final String birthDateDari;
  final String tazkiraNumber;
  final String fatherNameDari;
  final String avatarAsset;
  final int monthlySpentAfn;
  final String kycStatus;
  final bool kycNfcChipVerified;
  final bool kycLivenessVerified;
  final String kycVerifiedAtSolar;
  final String kycRejectionReasonDari;
  final String kycBranchBookingCode;
  final String kycBranchNameDari;
  final String kycBranchSlotDari;
  final String kycBranchHandoverPin;

  bool get isKycVerified => kycTier != DabKycTierEntity.tier1Basic && kycStatus == 'verified';

  bool get hasBranchAppointment => kycBranchBookingCode.isNotEmpty;

  String get displayNameDari =>
      isKycVerified ? fullNameDari : pbankAlias.replaceFirst(RegExp(r'^@'), '');

  WalletAccountEntity copyWith({
    String? accountId,
    String? fullNameDari,
    String? pbankAlias,
    String? afghanIban,
    int? balanceAfn,
    DabKycTierEntity? kycTier,
    bool? isPremium,
    String? phone,
    String? bioDari,
    String? birthDateDari,
    String? tazkiraNumber,
    String? fatherNameDari,
    String? avatarAsset,
    int? monthlySpentAfn,
    String? kycStatus,
    bool? kycNfcChipVerified,
    bool? kycLivenessVerified,
    String? kycVerifiedAtSolar,
    String? kycRejectionReasonDari,
    String? kycBranchBookingCode,
    String? kycBranchNameDari,
    String? kycBranchSlotDari,
    String? kycBranchHandoverPin,
  }) {
    return WalletAccountEntity(
      accountId: accountId ?? this.accountId,
      fullNameDari: fullNameDari ?? this.fullNameDari,
      pbankAlias: pbankAlias ?? this.pbankAlias,
      afghanIban: afghanIban ?? this.afghanIban,
      balanceAfn: balanceAfn ?? this.balanceAfn,
      kycTier: kycTier ?? this.kycTier,
      isPremium: isPremium ?? this.isPremium,
      phone: phone ?? this.phone,
      bioDari: bioDari ?? this.bioDari,
      birthDateDari: birthDateDari ?? this.birthDateDari,
      tazkiraNumber: tazkiraNumber ?? this.tazkiraNumber,
      fatherNameDari: fatherNameDari ?? this.fatherNameDari,
      avatarAsset: avatarAsset ?? this.avatarAsset,
      monthlySpentAfn: monthlySpentAfn ?? this.monthlySpentAfn,
      kycStatus: kycStatus ?? this.kycStatus,
      kycNfcChipVerified: kycNfcChipVerified ?? this.kycNfcChipVerified,
      kycLivenessVerified: kycLivenessVerified ?? this.kycLivenessVerified,
      kycVerifiedAtSolar: kycVerifiedAtSolar ?? this.kycVerifiedAtSolar,
      kycRejectionReasonDari: kycRejectionReasonDari ?? this.kycRejectionReasonDari,
      kycBranchBookingCode: kycBranchBookingCode ?? this.kycBranchBookingCode,
      kycBranchNameDari: kycBranchNameDari ?? this.kycBranchNameDari,
      kycBranchSlotDari: kycBranchSlotDari ?? this.kycBranchSlotDari,
      kycBranchHandoverPin: kycBranchHandoverPin ?? this.kycBranchHandoverPin,
    );
  }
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
    this.referenceCode = 'PB-849201',
    this.memoDari = '',
    this.category = 'p2p_transfer',
    this.shariaContract = ShariaContractKind.hawala,
    this.shariaLabelDari = '',
    this.readTimeDari = '۱۴:۲۲',
    this.feeAfn = 0,
    this.issuerIsPremium = false,
    this.issuerReceiptThemeId = '',
    this.issuerAuraColorId = '',
    this.giftEnvelopeId,
    this.giftNoteDari,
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
  final String referenceCode;
  final String memoDari;
  final String category;
  final ShariaContractKind shariaContract;
  final String shariaLabelDari;
  final String readTimeDari;
  final int feeAfn;
  final bool issuerIsPremium;
  final String issuerReceiptThemeId;
  final String issuerAuraColorId;
  final String? giftEnvelopeId;
  final String? giftNoteDari;

  String get effectiveShariaLabel =>
      shariaLabelDari.isNotEmpty ? shariaLabelDari : shariaContract.dariLabel;

  TransactionRecordEntity copyWith({
    TransferPhaseStatus? status,
    bool? isSeenByRecipient,
    int? undoRemainingSeconds,
    bool? issuerIsPremium,
    String? issuerReceiptThemeId,
    String? issuerAuraColorId,
    String? giftEnvelopeId,
    String? giftNoteDari,
  }) {
    return TransactionRecordEntity(
      id: id,
      counterpartyName: counterpartyName,
      counterpartyAlias: counterpartyAlias,
      amountAfn: amountAfn,
      isInbound: isInbound,
      status: status ?? this.status,
      isSeenByRecipient: isSeenByRecipient ?? this.isSeenByRecipient,
      isVerifiedRecipient: isVerifiedRecipient,
      solarDateLabel: solarDateLabel,
      undoRemainingSeconds: undoRemainingSeconds ?? this.undoRemainingSeconds,
      referenceCode: referenceCode,
      memoDari: memoDari,
      category: category,
      shariaContract: shariaContract,
      shariaLabelDari: shariaLabelDari,
      readTimeDari: readTimeDari,
      feeAfn: feeAfn,
      issuerIsPremium: issuerIsPremium ?? this.issuerIsPremium,
      issuerReceiptThemeId: issuerReceiptThemeId ?? this.issuerReceiptThemeId,
      issuerAuraColorId: issuerAuraColorId ?? this.issuerAuraColorId,
      giftEnvelopeId: giftEnvelopeId ?? this.giftEnvelopeId,
      giftNoteDari: giftNoteDari ?? this.giftNoteDari,
    );
  }
}

class BeneficiaryEntity {
  const BeneficiaryEntity({
    required this.id,
    required this.nameDari,
    required this.phone,
    required this.cityDari,
    required this.isPBankMember,
    this.username,
    this.avatarAsset,
    this.interactionScore = 0,
    this.lastInteractionAt = 0,
    this.isFavorite = false,
    this.isOnline = false,
    this.lastSeenDari = 'آخرین بازدید: به‌تازگی',
  });

  final String id;
  final String nameDari;
  final String? username;
  final String phone;
  final String cityDari;
  final bool isPBankMember;
  final String? avatarAsset;
  final int interactionScore;
  final int lastInteractionAt;
  final bool isFavorite;
  final bool isOnline;
  final String lastSeenDari;

  BeneficiaryEntity copyWith({
    int? interactionScore,
    int? lastInteractionAt,
    bool? isFavorite,
  }) {
    return BeneficiaryEntity(
      id: id,
      nameDari: nameDari,
      username: username,
      phone: phone,
      cityDari: cityDari,
      isPBankMember: isPBankMember,
      avatarAsset: avatarAsset,
      interactionScore: interactionScore ?? this.interactionScore,
      lastInteractionAt: lastInteractionAt ?? this.lastInteractionAt,
      isFavorite: isFavorite ?? this.isFavorite,
      isOnline: isOnline,
      lastSeenDari: lastSeenDari,
    );
  }
}

class BreshnaMeterEntity {
  const BreshnaMeterEntity({
    required this.id,
    required this.nicknameDari,
    required this.subscriptionNo,
    required this.meterNo,
    required this.billNo,
    required this.customerNameDari,
    required this.addressDari,
    required this.cycleDari,
    required this.previousKwh,
    required this.currentKwh,
    required this.payableAfn,
    this.fatherNameDari = 'مرزا حسین',
    this.dueDateDari = '۱۴۰۵-۰۳-۲۸',
    this.junctionDari = 'جنکشن-6',
    this.miscAfn = 25,
    this.isPaid = false,
    this.autoMonthlyFetch = true,
  });

  final String id;
  final String nicknameDari;
  final String subscriptionNo;
  final String meterNo;
  final String billNo;
  final String customerNameDari;
  final String fatherNameDari;
  final String addressDari;
  final String cycleDari;
  final String dueDateDari;
  final String junctionDari;
  final int previousKwh;
  final int currentKwh;
  final int miscAfn;
  final int payableAfn;
  final bool isPaid;
  final bool autoMonthlyFetch;

  int get consumedKwh => (currentKwh - previousKwh).clamp(0, 999999);

  BreshnaMeterEntity copyWith({bool? isPaid, bool? autoMonthlyFetch}) {
    return BreshnaMeterEntity(
      id: id,
      nicknameDari: nicknameDari,
      subscriptionNo: subscriptionNo,
      meterNo: meterNo,
      billNo: billNo,
      customerNameDari: customerNameDari,
      fatherNameDari: fatherNameDari,
      addressDari: addressDari,
      cycleDari: cycleDari,
      dueDateDari: dueDateDari,
      junctionDari: junctionDari,
      previousKwh: previousKwh,
      currentKwh: currentKwh,
      miscAfn: miscAfn,
      payableAfn: payableAfn,
      isPaid: isPaid ?? this.isPaid,
      autoMonthlyFetch: autoMonthlyFetch ?? this.autoMonthlyFetch,
    );
  }
}

class TelecomBundleEntity {
  const TelecomBundleEntity({
    required this.id,
    required this.carrier,
    required this.carrierNameDari,
    required this.titleDari,
    required this.validityDari,
    required this.priceAfn,
  });

  final String id;
  final AfghanTelecomCarrier carrier;
  final String carrierNameDari;
  final String titleDari;
  final String validityDari;
  final int priceAfn;
}

class BankingMissionEntity {
  const BankingMissionEntity({
    required this.id,
    required this.titleDari,
    required this.subtitleDari,
    required this.rewardAfn,
    required this.xpPoints,
    required this.isCompleted,
    required this.isClaimed,
    this.category = 'utility',
  });

  final String id;
  final String titleDari;
  final String subtitleDari;
  final int rewardAfn;
  final int xpPoints;
  final bool isCompleted;
  final bool isClaimed;
  final String category;

  BankingMissionEntity copyWith({bool? isCompleted, bool? isClaimed}) {
    return BankingMissionEntity(
      id: id,
      titleDari: titleDari,
      subtitleDari: subtitleDari,
      rewardAfn: rewardAfn,
      xpPoints: xpPoints,
      isCompleted: isCompleted ?? this.isCompleted,
      isClaimed: isClaimed ?? this.isClaimed,
      category: category,
    );
  }
}

class ReferralFriendEntity {
  const ReferralFriendEntity({
    required this.id,
    required this.nameDari,
    required this.handle,
    required this.status,
    this.rewardAfn = 15,
  });

  final String id;
  final String nameDari;
  final String handle;
  /// `'rewarded' | 'ready' | 'invited'`
  final String status;
  final int rewardAfn;

  ReferralFriendEntity copyWith({String? status}) {
    return ReferralFriendEntity(
      id: id,
      nameDari: nameDari,
      handle: handle,
      status: status ?? this.status,
      rewardAfn: rewardAfn,
    );
  }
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
    this.pioneerPoints = 56,
    this.activeReferrals = 2,
    this.checkedInToday = false,
    this.streakClaimedAfn = 6,
    this.questBonusClaimed = false,
    this.referralMilestoneClaimed = false,
    this.missions = const <BankingMissionEntity>[],
    this.referrals = const <ReferralFriendEntity>[],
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
  final int pioneerPoints;
  final int activeReferrals;
  final bool checkedInToday;
  final int streakClaimedAfn;
  final bool questBonusClaimed;
  final bool referralMilestoneClaimed;
  final List<BankingMissionEntity> missions;
  final List<ReferralFriendEntity> referrals;

  RewardsSnapshotEntity copyWith({
    String? tierNameDari,
    String? cashbackPercentLabel,
    int? claimableVaultAfn,
    int? season1ClaimedAfn,
    int? streakDays,
    int? streakShields,
    int? p2pDone,
    int? billsDone,
    int? activeDaysDone,
    int? pioneerPoints,
    int? activeReferrals,
    bool? checkedInToday,
    int? streakClaimedAfn,
    bool? questBonusClaimed,
    bool? referralMilestoneClaimed,
    List<BankingMissionEntity>? missions,
    List<ReferralFriendEntity>? referrals,
  }) {
    return RewardsSnapshotEntity(
      tierNameDari: tierNameDari ?? this.tierNameDari,
      cashbackPercentLabel: cashbackPercentLabel ?? this.cashbackPercentLabel,
      claimableVaultAfn: claimableVaultAfn ?? this.claimableVaultAfn,
      season1ClaimedAfn: season1ClaimedAfn ?? this.season1ClaimedAfn,
      season1CapAfn: season1CapAfn,
      streakDays: streakDays ?? this.streakDays,
      streakShields: streakShields ?? this.streakShields,
      p2pDone: p2pDone ?? this.p2pDone,
      billsDone: billsDone ?? this.billsDone,
      activeDaysDone: activeDaysDone ?? this.activeDaysDone,
      pioneerPoints: pioneerPoints ?? this.pioneerPoints,
      activeReferrals: activeReferrals ?? this.activeReferrals,
      checkedInToday: checkedInToday ?? this.checkedInToday,
      streakClaimedAfn: streakClaimedAfn ?? this.streakClaimedAfn,
      questBonusClaimed: questBonusClaimed ?? this.questBonusClaimed,
      referralMilestoneClaimed: referralMilestoneClaimed ?? this.referralMilestoneClaimed,
      missions: missions ?? this.missions,
      referrals: referrals ?? this.referrals,
    );
  }
}

class PremiumSettingsEntity {
  const PremiumSettingsEntity({
    this.activePlanId = 'semiannual',
    this.auraColorId = 'gold',
    this.receiptThemeId = 'gold',
    this.stealthGhostMode = false,
    this.readReceiptsEnabled = true,
    this.goldenReceiptEnabled = true,
    this.hidePhoneInReceipts = false,
    this.dariVoiceAnnouncer = false,
    this.businessProfileEnabled = false,
    this.shopNameDari = '',
    this.shopLocationDari = '',
    this.shopHoursDari = '',
    this.premiumContactIds = const <String>[],
    this.contactAuraColors = const <String, String>{},
  });

  final String activePlanId;
  final String auraColorId;
  final String receiptThemeId;
  final bool stealthGhostMode;
  final bool readReceiptsEnabled;
  final bool goldenReceiptEnabled;
  final bool hidePhoneInReceipts;
  final bool dariVoiceAnnouncer;
  final bool businessProfileEnabled;
  final String shopNameDari;
  final String shopLocationDari;
  final String shopHoursDari;
  final List<String> premiumContactIds;
  final Map<String, String> contactAuraColors;

  String auraForContact(String contactId) => contactAuraColors[contactId] ?? 'gold';

  PremiumSettingsEntity copyWith({
    String? activePlanId,
    String? auraColorId,
    String? receiptThemeId,
    bool? stealthGhostMode,
    bool? readReceiptsEnabled,
    bool? goldenReceiptEnabled,
    bool? hidePhoneInReceipts,
    bool? dariVoiceAnnouncer,
    bool? businessProfileEnabled,
    String? shopNameDari,
    String? shopLocationDari,
    String? shopHoursDari,
    List<String>? premiumContactIds,
    Map<String, String>? contactAuraColors,
  }) {
    return PremiumSettingsEntity(
      activePlanId: activePlanId ?? this.activePlanId,
      auraColorId: auraColorId ?? this.auraColorId,
      receiptThemeId: receiptThemeId ?? this.receiptThemeId,
      stealthGhostMode: stealthGhostMode ?? this.stealthGhostMode,
      readReceiptsEnabled: readReceiptsEnabled ?? this.readReceiptsEnabled,
      goldenReceiptEnabled: goldenReceiptEnabled ?? this.goldenReceiptEnabled,
      hidePhoneInReceipts: hidePhoneInReceipts ?? this.hidePhoneInReceipts,
      dariVoiceAnnouncer: dariVoiceAnnouncer ?? this.dariVoiceAnnouncer,
      businessProfileEnabled: businessProfileEnabled ?? this.businessProfileEnabled,
      shopNameDari: shopNameDari ?? this.shopNameDari,
      shopLocationDari: shopLocationDari ?? this.shopLocationDari,
      shopHoursDari: shopHoursDari ?? this.shopHoursDari,
      premiumContactIds: premiumContactIds ?? this.premiumContactIds,
      contactAuraColors: contactAuraColors ?? this.contactAuraColors,
    );
  }
}

class ActiveDeviceSessionEntity {
  const ActiveDeviceSessionEntity({
    required this.id,
    required this.deviceName,
    required this.platformLabel,
    required this.cityDari,
    required this.lastActiveDari,
    required this.isCurrent,
    this.ipAddress = '103.215.44.12',
    this.canTransferMoney = true,
  });

  final String id;
  final String deviceName;
  final String platformLabel;
  final String cityDari;
  final String lastActiveDari;
  final bool isCurrent;
  final String ipAddress;
  final bool canTransferMoney;

  String get platformDari => platformLabel;

  ActiveDeviceSessionEntity copyWith({bool? canTransferMoney}) {
    return ActiveDeviceSessionEntity(
      id: id,
      deviceName: deviceName,
      platformLabel: platformLabel,
      cityDari: cityDari,
      lastActiveDari: lastActiveDari,
      isCurrent: isCurrent,
      ipAddress: ipAddress,
      canTransferMoney: canTransferMoney ?? this.canTransferMoney,
    );
  }
}
