import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/algorithms/fintech_innovations_2026.dart';
import '../../../shared/database/encrypted_db.dart';
import '../../../shared/network/api_client.dart';
import '../../../shared/network/offline_sync_engine.dart';
import '../../../shared/security/afghan_banking_compliance.dart';
import '../../../shared/security/banking_security_guard.dart';
import '../../../shared/security/certificate_pinning_interceptor.dart';
import '../../../shared/security/threat_defense_2026.dart';
import '../../transfer/domain/transfer_usecase.dart';

/// Production Reactive State for PBank Mobile (`AFN` Core Ledger, Real Contacts, Meters & Physical Card).
class PBankWalletState {
  const PBankWalletState({
    required this.wallet,
    required this.transactions,
    required this.beneficiaries,
    required this.breshnaMeters,
    required this.bundles,
    required this.rewards,
    required this.premium,
    required this.activeDevices,
    this.balanceHidden = false,
    this.twoFactorEnabled = true,
    this.biometricUnlockEnabled = true,
    this.screenshotProtectionEnabled = true,
    this.isCardLinked = false,
    this.cardStatus = 'not_issued',
    this.cardColor = 'pistachio',
    this.cardSerial = '',
    this.cardNumber = '',
    this.cardFrozen = false,
    this.cardAtmEnabled = true,
    this.cardPosNfcEnabled = true,
    this.cardNfcTapEnabled = true,
    this.cardOnlineEnabled = true,
    this.cardAtmLimitK = 50,
    this.cardPosLimitK = 150,
    this.cardOnlineLimitK = 100,
    this.cardPinBlockHex = '',
    this.cardPinWrongTries = 0,
    this.cardAtc = 1,
    this.cardDeliveryAddress = '',
    this.cardOrderTrackingCode = '',
    this.cardOrderHandoverPin = '',
    this.hasVirtualCard = false,
    this.cardIssuedCount = 0,
    this.cardAtmSpentTodayAfn = 0,
    this.cardPosSpentTodayAfn = 0,
    this.cardOnlineSpentTodayAfn = 0,
    this.consumedCardQrTokens = const <String>[],
    this.disputedCardTxIds = const <String>[],
  });

  final WalletAccountEntity wallet;
  final List<TransactionRecordEntity> transactions;
  final List<BeneficiaryEntity> beneficiaries;
  final List<BreshnaMeterEntity> breshnaMeters;
  final List<TelecomBundleEntity> bundles;
  final RewardsSnapshotEntity rewards;
  final PremiumSettingsEntity premium;
  final List<ActiveDeviceSessionEntity> activeDevices;
  final bool balanceHidden;
  final bool twoFactorEnabled;
  final bool biometricUnlockEnabled;
  final bool screenshotProtectionEnabled;

  // Persisted Physical PBank White Card Lifecycle State
  final bool isCardLinked;
  final String cardStatus;
  final String cardColor;
  final String cardSerial;
  final String cardNumber;
  final bool cardFrozen;
  final bool cardAtmEnabled;
  final bool cardPosNfcEnabled;
  final bool cardNfcTapEnabled;
  final bool cardOnlineEnabled;
  final int cardAtmLimitK;
  final int cardPosLimitK;
  final int cardOnlineLimitK;
  final String cardPinBlockHex;
  final int cardPinWrongTries;
  final int cardAtc;
  final String cardDeliveryAddress;
  final String cardOrderTrackingCode;
  final String cardOrderHandoverPin;
  final bool hasVirtualCard;
  final int cardIssuedCount;
  final int cardAtmSpentTodayAfn;
  final int cardPosSpentTodayAfn;
  final int cardOnlineSpentTodayAfn;
  final List<String> consumedCardQrTokens;
  final List<String> disputedCardTxIds;

  PBankWalletState copyWith({
    WalletAccountEntity? wallet,
    List<TransactionRecordEntity>? transactions,
    List<BeneficiaryEntity>? beneficiaries,
    List<BreshnaMeterEntity>? breshnaMeters,
    List<TelecomBundleEntity>? bundles,
    RewardsSnapshotEntity? rewards,
    PremiumSettingsEntity? premium,
    List<ActiveDeviceSessionEntity>? activeDevices,
    bool? balanceHidden,
    bool? twoFactorEnabled,
    bool? biometricUnlockEnabled,
    bool? screenshotProtectionEnabled,
    bool? isCardLinked,
    String? cardStatus,
    String? cardColor,
    String? cardSerial,
    String? cardNumber,
    bool? cardFrozen,
    bool? cardAtmEnabled,
    bool? cardPosNfcEnabled,
    bool? cardNfcTapEnabled,
    bool? cardOnlineEnabled,
    int? cardAtmLimitK,
    int? cardPosLimitK,
    int? cardOnlineLimitK,
    String? cardPinBlockHex,
    int? cardPinWrongTries,
    int? cardAtc,
    String? cardDeliveryAddress,
    String? cardOrderTrackingCode,
    String? cardOrderHandoverPin,
    bool? hasVirtualCard,
    int? cardIssuedCount,
    int? cardAtmSpentTodayAfn,
    int? cardPosSpentTodayAfn,
    int? cardOnlineSpentTodayAfn,
    List<String>? consumedCardQrTokens,
    List<String>? disputedCardTxIds,
  }) {
    return PBankWalletState(
      wallet: wallet ?? this.wallet,
      transactions: transactions ?? this.transactions,
      beneficiaries: beneficiaries ?? this.beneficiaries,
      breshnaMeters: breshnaMeters ?? this.breshnaMeters,
      bundles: bundles ?? this.bundles,
      rewards: rewards ?? this.rewards,
      premium: premium ?? this.premium,
      activeDevices: activeDevices ?? this.activeDevices,
      balanceHidden: balanceHidden ?? this.balanceHidden,
      twoFactorEnabled: twoFactorEnabled ?? this.twoFactorEnabled,
      biometricUnlockEnabled: biometricUnlockEnabled ?? this.biometricUnlockEnabled,
      screenshotProtectionEnabled:
          screenshotProtectionEnabled ?? this.screenshotProtectionEnabled,
      isCardLinked: isCardLinked ?? this.isCardLinked,
      cardStatus: cardStatus ?? this.cardStatus,
      cardColor: cardColor ?? this.cardColor,
      cardSerial: cardSerial ?? this.cardSerial,
      cardNumber: cardNumber ?? this.cardNumber,
      cardFrozen: cardFrozen ?? this.cardFrozen,
      cardAtmEnabled: cardAtmEnabled ?? this.cardAtmEnabled,
      cardPosNfcEnabled: cardPosNfcEnabled ?? this.cardPosNfcEnabled,
      cardNfcTapEnabled: cardNfcTapEnabled ?? this.cardNfcTapEnabled,
      cardOnlineEnabled: cardOnlineEnabled ?? this.cardOnlineEnabled,
      cardAtmLimitK: cardAtmLimitK ?? this.cardAtmLimitK,
      cardPosLimitK: cardPosLimitK ?? this.cardPosLimitK,
      cardOnlineLimitK: cardOnlineLimitK ?? this.cardOnlineLimitK,
      cardPinBlockHex: cardPinBlockHex ?? this.cardPinBlockHex,
      cardPinWrongTries: cardPinWrongTries ?? this.cardPinWrongTries,
      cardAtc: cardAtc ?? this.cardAtc,
      cardDeliveryAddress: cardDeliveryAddress ?? this.cardDeliveryAddress,
      cardOrderTrackingCode: cardOrderTrackingCode ?? this.cardOrderTrackingCode,
      cardOrderHandoverPin: cardOrderHandoverPin ?? this.cardOrderHandoverPin,
      hasVirtualCard: hasVirtualCard ?? this.hasVirtualCard,
      cardIssuedCount: cardIssuedCount ?? this.cardIssuedCount,
      cardAtmSpentTodayAfn: cardAtmSpentTodayAfn ?? this.cardAtmSpentTodayAfn,
      cardPosSpentTodayAfn: cardPosSpentTodayAfn ?? this.cardPosSpentTodayAfn,
      cardOnlineSpentTodayAfn: cardOnlineSpentTodayAfn ?? this.cardOnlineSpentTodayAfn,
      consumedCardQrTokens: consumedCardQrTokens ?? this.consumedCardQrTokens,
      disputedCardTxIds: disputedCardTxIds ?? this.disputedCardTxIds,
    );
  }
}

class PBankWalletController extends Notifier<PBankWalletState> {
  static const int _maxSingleDepositAfn = 50000000;
  static const ValidateP2PTransferUseCase _transferValidator = ValidateP2PTransferUseCase();

  Timer? _undoTicker;
  PBankLocalDatabase? _localDb;
  int _txSequence = 0;
  String? _firstSendAttributedTxId;
  final AntiDoubleSpendIdempotencyGuard _idempotencyGuard = AntiDoubleSpendIdempotencyGuard();
  final CredentialVelocityLimiter _credentialVelocityLimiter = CredentialVelocityLimiter();
  final List<({int amountAfn, DateTime timestampUtc})> _recentInboundLedger =
      <({int amountAfn, DateTime timestampUtc})>[];
  final List<({int amountAfn, DateTime timestampUtc})> _recentOutboundLedger =
      <({int amountAfn, DateTime timestampUtc})>[];
  DateTime? _simSwapOrNewDeviceAtUtc;
  int _spentDuringCoolingOffAfn = 0;
  bool _duressSessionActive = false;
  String? _lastSecurityWarningDari;

  String? get lastSecurityWarningDari => _lastSecurityWarningDari;
  bool get isDuressSessionActive => _duressSessionActive;
  CredentialVelocityLimiter get credentialVelocityLimiter => _credentialVelocityLimiter;

  void registerNewDeviceOrSimSwap({DateTime? atUtc}) {
    _simSwapOrNewDeviceAtUtc = (atUtc ?? DateTime.now()).toUtc();
    _spentDuringCoolingOffAfn = 0;
  }

  void clearNewDeviceCoolingOff() {
    _simSwapOrNewDeviceAtUtc = null;
    _spentDuringCoolingOffAfn = 0;
  }

  void setDuressSessionActive(bool active) {
    _duressSessionActive = active;
  }

  ClipboardIntegrityVerdict verifyPastedTransferTarget({
    required String pastedText,
    String? expectedCopyDigest,
  }) {
    final verdict = ThreatDefense2026Engine.verifyClipboardPaste(
      pastedText: pastedText,
      expectedCopyDigest: expectedCopyDigest,
    );
    if (!verdict.safe) {
      _lastSecurityWarningDari = verdict.warningDari;
    }
    return verdict;
  }

  ({
    bool allowed,
    bool requiresStepUp,
    FintracaComplianceVerdict compliance,
    RuntimeThreatVerdict runtime,
    MuleAndCoolingOffVerdict mule,
    ShariahAuditVerdict shariah,
    String? messageDari,
  }) evaluateTransferPreFlight({
    required int amountAfn,
    required String recipientName,
    required String recipientAlias,
    bool recipientIsNew = false,
    bool isInternationalRemittance = false,
    bool eddApproved = false,
    DeviceRuntimeTelemetry telemetry = const DeviceRuntimeTelemetry(),
    DateTime? nowUtc,
  }) {
    final ts = (nowUtc ?? DateTime.now()).toUtc();
    final tierLevel = switch (state.wallet.kycTier) {
      DabKycTierEntity.tier1Basic => 1,
      DabKycTierEntity.tier2Verified => 2,
      DabKycTierEntity.tier3Platinum => 3,
    };
    final recent24h = _recentOutboundLedger
        .map((({int amountAfn, DateTime timestampUtc}) e) =>
            (amountAfn: e.amountAfn, timestamp: e.timestampUtc))
        .toList();
    final compliance = AfghanBankingComplianceEngine.evaluateTransactionCompliance(
      amountAfn: amountAfn,
      kycTierLevel: tierLevel,
      counterpartyName: recipientName,
      counterpartyAlias: recipientAlias,
      isInternationalRemittance: isInternationalRemittance,
      eddApproved: eddApproved,
      recent24hOutbound: recent24h,
      nowUtc: ts,
    );
    final shariah = AfghanBankingComplianceEngine.auditShariahCompliance(
      contract: AfghanShariaContract.hawalah,
      principalAfn: amountAfn,
    );
    final runtime = ThreatDefense2026Engine.evaluateDeviceRuntime(
      telemetry: telemetry,
      amountAfn: amountAfn,
      recipientIsNew: recipientIsNew,
    );
    final burstCutoff = ts.subtract(ThreatDefense2026Engine.muleBurstWindow);
    final recentOutBurst = _recentOutboundLedger
        .where((e) => !e.timestampUtc.isBefore(burstCutoff))
        .fold<int>(0, (int s, e) => s + e.amountAfn);
    final mule = ThreatDefense2026Engine.evaluateMuleAndCoolingOff(
      amountAfn: amountAfn,
      recipientIsNew: recipientIsNew,
      nowUtc: ts,
      simSwapOrNewDeviceBoundAtUtc: _simSwapOrNewDeviceAtUtc,
      spentSinceNewDeviceAfn: _spentDuringCoolingOffAfn,
      recentInbounds: _recentInboundLedger,
      recentOutboundInBurstWindowAfn: recentOutBurst,
    );

    if (!shariah.compliant) {
      return (
        allowed: false,
        requiresStepUp: false,
        compliance: compliance,
        runtime: runtime,
        mule: mule,
        shariah: shariah,
        messageDari: shariah.reasonDari,
      );
    }
    if (!compliance.allowed) {
      return (
        allowed: false,
        requiresStepUp: false,
        compliance: compliance,
        runtime: runtime,
        mule: mule,
        shariah: shariah,
        messageDari: compliance.reasonDari,
      );
    }
    if (runtime.isBlocked) {
      return (
        allowed: false,
        requiresStepUp: false,
        compliance: compliance,
        runtime: runtime,
        mule: mule,
        shariah: shariah,
        messageDari: runtime.warningDari,
      );
    }
    if (mule.isBlocked) {
      return (
        allowed: false,
        requiresStepUp: false,
        compliance: compliance,
        runtime: runtime,
        mule: mule,
        shariah: shariah,
        messageDari: mule.reasonDari,
      );
    }
    if (_duressSessionActive && amountAfn > ThreatDefense2026Engine.duressSilentOutflowCapAfn) {
      return (
        allowed: false,
        requiresStepUp: false,
        compliance: compliance,
        runtime: runtime,
        mule: mule,
        shariah: shariah,
        messageDari: 'سقف تراکنش این نشست برای حفاظت از موجودی شما محدود شده است.',
      );
    }
    final historicalOutAmounts = _recentOutboundLedger
        .map((({int amountAfn, DateTime timestampUtc}) e) => e.amountAfn)
        .toList();
    final madVerdict = ModifiedZScoreMadFraudEngine.evaluateAmountAnomaly(
      candidateAmountAfn: amountAfn,
      historicalOutboundAfn: historicalOutAmounts,
    );
    final stepUp = runtime.requiresStepUp ||
        mule.action == ThreatDecisionAction.stepUpBiometricWithWarning ||
        madVerdict.isAnomalousSpike;
    return (
      allowed: true,
      requiresStepUp: stepUp,
      compliance: compliance,
      runtime: runtime,
      mule: mule,
      shariah: shariah,
      messageDari: runtime.warningDari ??
          mule.reasonDari ??
          (madVerdict.isAnomalousSpike ? madVerdict.labelDari : null),
    );
  }

  String _nextUniqueId(String prefix, int nowMs) {
    _txSequence += 1;
    return '$prefix-$nowMs-$_txSequence';
  }

  String _nextVerhoeffRefCode(int nowMs) {
    return VerhoeffD5CheckDigitEngine.formatVerhoeffReceiptCode(nowMs + _txSequence);
  }

  static const String _envApiBaseUrl = String.fromEnvironment(
    'PBANK_API_BASE_URL',
    defaultValue: 'https://api.pbank.af',
  );
  static const String _envPrimarySpkiPin = String.fromEnvironment(
    'PBANK_PRIMARY_SPKI_PIN',
    defaultValue: '',
  );
  static const String _envBackupSpkiPin = String.fromEnvironment(
    'PBANK_BACKUP_SPKI_PIN',
    defaultValue: '',
  );

  late final PBankApiClient _apiClient = PBankApiClient(
    baseUrl: _envApiBaseUrl,
    pinnedSpkiSha256Base64: <String>{
      _envPrimarySpkiPin.isNotEmpty
          ? _envPrimarySpkiPin
          : SpkiPinningConfig.productionPBank2026.primarySpkiSha256Base64,
      _envBackupSpkiPin.isNotEmpty
          ? _envBackupSpkiPin
          : SpkiPinningConfig.productionPBank2026.backupSpkiSha256Base64,
    },
  );
  late final OfflineSyncEngine _syncEngine = OfflineSyncEngine(
    transport: (String endpoint, String idemKey, Map<String, Object?> payload) async {
      try {
        final tsSecs = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
        await _apiClient.client.post<Map<String, Object?>>(
          endpoint,
          data: payload,
          options: Options(
            headers: <String, Object>{
              'Idempotency-Key': idemKey,
              'X-PBank-Timestamp': tsSecs.toString(),
            },
          ),
        );
        return true;
      } catch (_) {
        return false;
      }
    },
  );

  PBankApiClient get apiClient => _apiClient;
  int get pendingOfflineCount => _syncEngine.pendingCount;

  String _currentClockDari() {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    const digits = <String>['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    String conv(String s) => s.replaceAllMapped(
          RegExp(r'\d'),
          (Match m) => digits[int.parse(m.group(0)!)],
        );
    return '${conv(hh)}:${conv(mm)}';
  }

  void _persistSnapshot(PBankWalletState next) {
    try {
      _localDb?.setPreference(
        'wallet_snapshot_v2',
        jsonEncode(<String, Object?>{
          'balanceAfn': next.wallet.balanceAfn,
          'fullNameDari': next.wallet.fullNameDari,
          'pbankAlias': next.wallet.pbankAlias,
          'phone': next.wallet.phone,
          'bioDari': next.wallet.bioDari,
          'kycTier': next.wallet.kycTier.name,
          'kycStatus': next.wallet.kycStatus,
          'kycNfcChipVerified': next.wallet.kycNfcChipVerified,
          'kycLivenessVerified': next.wallet.kycLivenessVerified,
          'kycVerifiedAtSolar': next.wallet.kycVerifiedAtSolar,
          'kycBranchBookingCode': next.wallet.kycBranchBookingCode,
          'kycBranchNameDari': next.wallet.kycBranchNameDari,
          'kycBranchSlotDari': next.wallet.kycBranchSlotDari,
          'kycBranchHandoverPin': next.wallet.kycBranchHandoverPin,
          'isCardLinked': next.isCardLinked,
          'cardStatus': next.cardStatus,
          'cardColor': next.cardColor,
          'cardSerial': next.cardSerial,
          'cardNumber': next.cardNumber,
          'cardFrozen': next.cardFrozen,
          'cardOnlineEnabled': next.cardOnlineEnabled,
          'cardNfcTapEnabled': next.cardNfcTapEnabled,
          'cardAtmLimitK': next.cardAtmLimitK,
          'cardPosLimitK': next.cardPosLimitK,
          'cardOnlineLimitK': next.cardOnlineLimitK,
          'cardPinWrongTries': next.cardPinWrongTries,
          'cardAtc': next.cardAtc,
          'cardDeliveryAddress': next.cardDeliveryAddress,
          'cardOrderTrackingCode': next.cardOrderTrackingCode,
          'cardOrderHandoverPin': next.cardOrderHandoverPin,
          'hasVirtualCard': next.hasVirtualCard,
          'cardIssuedCount': next.cardIssuedCount,
          'cardAtmSpentTodayAfn': next.cardAtmSpentTodayAfn,
          'cardPosSpentTodayAfn': next.cardPosSpentTodayAfn,
          'cardOnlineSpentTodayAfn': next.cardOnlineSpentTodayAfn,
          'consumedCardQrTokens': next.consumedCardQrTokens,
        }),
      );
    } catch (_) {
      // Non-fatal in test/headless environments.
    }
  }

  @override
  PBankWalletState build() {
    try {
      _localDb = PBankLocalDatabase.openInMemory();
    } catch (_) {
      _localDb = null;
    }
    ref.onDispose(() {
      _undoTicker?.cancel();
      _localDb?.close();
    });

    const missions = <BankingMissionEntity>[
      BankingMissionEntity(
        id: 'kyc_verify',
        titleDari: 'تأیید تذکره الکترونیکی',
        subtitleDari: 'ارتقای امنیت و سقف برداشت حساب',
        rewardAfn: 10,
        xpPoints: 20,
        isCompleted: true,
        isClaimed: false,
        category: 'security',
      ),
      BankingMissionEntity(
        id: 'first_send',
        titleDari: 'اولین انتقال فوری',
        subtitleDari: 'ارسال رایگان با نام کاربری یا شماره موبایل',
        rewardAfn: 5,
        xpPoints: 15,
        isCompleted: false,
        isClaimed: false,
        category: 'transfer',
      ),
      BankingMissionEntity(
        id: 'mobile_topup',
        titleDari: 'خرید کریدت موبایل',
        subtitleDari: 'شارژ مستقیم تمام شبکه‌های مخابراتی',
        rewardAfn: 5,
        xpPoints: 12,
        isCompleted: false,
        isClaimed: false,
        category: 'utility',
      ),
      BankingMissionEntity(
        id: 'breshna_bill',
        titleDari: 'پرداخت بل برق برشنا',
        subtitleDari: 'تسویه فوری با شماره اشتراک یا میتر',
        rewardAfn: 5,
        xpPoints: 15,
        isCompleted: false,
        isClaimed: false,
        category: 'utility',
      ),
      BankingMissionEntity(
        id: 'qr_payment',
        titleDari: 'پرداخت یا دریافت با کد QR',
        subtitleDari: 'تسویه فوری فروشگاهی و فردبه‌فرد',
        rewardAfn: 5,
        xpPoints: 12,
        isCompleted: false,
        isClaimed: false,
        category: 'qr',
      ),
    ];

    return const PBankWalletState(
      wallet: WalletAccountEntity(
        accountId: '0195f1b2-7b4c-7000-8000-000000000001',
        fullNameDari: 'پیشگام پی‌بانک',
        pbankAlias: '@pioneer_af',
        afghanIban: 'AF93 0012 0000 4821 9040',
        balanceAfn: 0,
        kycTier: DabKycTierEntity.tier2Verified,
        isPremium: false,
        phone: '0799 000 000',
        bioDari: '',
        birthDateDari: '۱۴۰۰/۰۱/۰۱',
        tazkiraNumber: '1400-0100-00001',
        fatherNameDari: 'ثبت‌شده در سامانه تذکره',
        avatarAsset: '',
        monthlySpentAfn: 0,
        kycStatus: 'verified',
      ),
      transactions: <TransactionRecordEntity>[],
      beneficiaries: <BeneficiaryEntity>[
        BeneficiaryEntity(
          id: 'ben-phonebook-1',
          nameDari: 'احمد ولی قاسمی',
          username: 'ahmad_qasemi',
          phone: '0799 241 890',
          cityDari: 'کابل',
          isPBankMember: true,
          interactionScore: 240,
          lastInteractionAt: 1740000005000,
          isFavorite: true,
          isOnline: true,
          lastSeenDari: 'عضو پی‌بانک',
          avatarAsset: 'assets/avatars/contact-ahmad.jpg',
        ),
        BeneficiaryEntity(
          id: 'ben-phonebook-2',
          nameDari: 'مریم رحیمی',
          username: 'maryam_rahimi',
          phone: '0788 412 055',
          cityDari: 'هرات',
          isPBankMember: true,
          interactionScore: 220,
          lastInteractionAt: 1740000004000,
          isFavorite: true,
          isOnline: true,
          lastSeenDari: 'عضو پی‌بانک',
          avatarAsset: 'assets/avatars/contact-maryam.jpg',
        ),
        BeneficiaryEntity(
          id: 'ben-phonebook-3',
          nameDari: 'نصیر احمدی',
          username: 'nasir_ahmadi',
          phone: '0700 631 420',
          cityDari: 'مزارشریف',
          isPBankMember: true,
          interactionScore: 200,
          lastInteractionAt: 1740000003000,
          isFavorite: true,
          isOnline: false,
          lastSeenDari: 'عضو پی‌بانک',
          avatarAsset: 'assets/avatars/contact-nasir.jpg',
        ),
        BeneficiaryEntity(
          id: 'ben-phonebook-4',
          nameDari: 'فرهاد نادری',
          username: 'farhad_naderi',
          phone: '0774 190 822',
          cityDari: 'کابل',
          isPBankMember: true,
          interactionScore: 185,
          lastInteractionAt: 1740000002000,
          isFavorite: true,
          isOnline: true,
          lastSeenDari: 'عضو پی‌بانک',
          avatarAsset: 'assets/avatars/contact-farhad.jpg',
        ),
        BeneficiaryEntity(
          id: 'ben-phonebook-5',
          nameDari: 'سارا حسینی',
          username: 'sara_hosseini',
          phone: '0744 318 900',
          cityDari: 'هرات',
          isPBankMember: true,
          interactionScore: 170,
          lastInteractionAt: 1740000001000,
          isFavorite: false,
          isOnline: true,
          lastSeenDari: 'عضو پی‌بانک',
          avatarAsset: 'assets/avatars/contact-sara.jpg',
        ),
        BeneficiaryEntity(
          id: 'ben-phonebook-6',
          nameDari: 'حامد بارکزی',
          username: null,
          phone: '0798 512 340',
          cityDari: 'قندهار',
          isPBankMember: false,
          interactionScore: 60,
          lastInteractionAt: 1739000000000,
          isFavorite: false,
          isOnline: false,
          lastSeenDari: 'در پی‌بانک نیست',
        ),
        BeneficiaryEntity(
          id: 'ben-phonebook-7',
          nameDari: 'زینب نوری',
          username: null,
          phone: '0786 304 119',
          cityDari: 'کابل',
          isPBankMember: false,
          interactionScore: 50,
          lastInteractionAt: 1738000000000,
          isFavorite: false,
          isOnline: false,
          lastSeenDari: 'در پی‌بانک نیست',
        ),
        BeneficiaryEntity(
          id: 'ben-phonebook-8',
          nameDari: 'تمیم صافی',
          username: null,
          phone: '0707 842 610',
          cityDari: 'ننگرهار',
          isPBankMember: false,
          interactionScore: 40,
          lastInteractionAt: 1737000000000,
          isFavorite: false,
          isOnline: false,
          lastSeenDari: 'در پی‌بانک نیست',
        ),
      ],
      breshnaMeters: <BreshnaMeterEntity>[],
      bundles: <TelecomBundleEntity>[
        TelecomBundleEntity(
          id: 'pkg-1',
          carrier: AfghanTelecomCarrier.roshan,
          carrierNameDari: 'روشن',
          titleDari: 'بسته ۱۰ گیگابایت اینترنت نسل ۴',
          validityDari: '۳۰ روزه',
          priceAfn: 250,
        ),
        TelecomBundleEntity(
          id: 'pkg-2',
          carrier: AfghanTelecomCarrier.etisalat,
          carrierNameDari: 'اتصالات',
          titleDari: 'بسته ۱۵ گیگابایت اینترنت پرسرعت',
          validityDari: '۳۰ روزه',
          priceAfn: 320,
        ),
        TelecomBundleEntity(
          id: 'pkg-3',
          carrier: AfghanTelecomCarrier.salaam,
          carrierNameDari: 'سلام',
          titleDari: 'بسته ۵ گیگابایت هفتگی اقتصادی',
          validityDari: '۷ روزه',
          priceAfn: 95,
        ),
        TelecomBundleEntity(
          id: 'pkg-4',
          carrier: AfghanTelecomCarrier.atoma,
          carrierNameDari: 'اتوما',
          titleDari: 'بسته ترکیبی ۸ گیگابایت + مکالمه',
          validityDari: '۳۰ روزه',
          priceAfn: 280,
        ),
      ],
      rewards: RewardsSnapshotEntity(
        tierNameDari: 'پیشگام پایه',
        cashbackPercentLabel: '۱.۰٪',
        claimableVaultAfn: 12,
        season1ClaimedAfn: 0,
        season1CapAfn: 164,
        streakDays: 0,
        streakShields: 1,
        p2pDone: 0,
        billsDone: 0,
        activeDaysDone: 1,
        pioneerPoints: 20,
        activeReferrals: 0,
        checkedInToday: false,
        streakClaimedAfn: 0,
        missions: missions,
        referrals: <ReferralFriendEntity>[],
      ),
      premium: PremiumSettingsEntity(),
      activeDevices: <ActiveDeviceSessionEntity>[
        ActiveDeviceSessionEntity(
          id: 'dev-current',
          deviceName: 'این دستگاه',
          platformLabel: 'اپلیکیشن رسمی پی‌بانک · نشست امن فعلی',
          cityDari: 'کابل، افغانستان',
          lastActiveDari: 'آنلاین · نشست فعلی',
          ipAddress: 'اتصال رمزنگاری‌شده TLS 1.3',
          isCurrent: true,
        ),
      ],
    );
  }

  void toggleBalanceHidden() {
    final next = !state.balanceHidden;
    _localDb?.setPreference('balance_hidden', next.toString());
    state = state.copyWith(balanceHidden: next);
  }

  /// Real Account Top-Up (`افزایش موجودی حساب`) via AfPay Card or Direct Bank Transfer.
  void topUpAccount({
    required int amountAfn,
    String methodTitleDari = 'شارژ مستقیم با کارت AfPay',
    String sourceMask = 'AfPay ••••',
  }) {
    if (amountAfn <= 0 || amountAfn > _maxSingleDepositAfn) return;
    if (state.wallet.balanceAfn > 900000000 - amountAfn) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final refCode = _nextVerhoeffRefCode(nowMs);
    final cleanMethod = sanitizeBankingText(methodTitleDari, maxLength: 64);
    final cleanMask = sanitizeBankingText(sourceMask, maxLength: 40);

    final payload = <String, Object?>{
      'amount_afn': amountAfn,
      'method': cleanMethod,
      'source': cleanMask,
    };
    final idem = _syncEngine.enqueue(endpoint: '/v1/ledger/topup', payload: payload);
    _localDb?.enqueueOfflineMutation(
      idempotencyKey: idem,
      endpoint: '/v1/ledger/topup',
      payload: payload,
    );

    final tx = TransactionRecordEntity(
      id: _nextUniqueId('tx-topup-acc', nowMs),
      counterpartyName: cleanMethod.isEmpty ? 'شارژ مستقیم حساب' : cleanMethod,
      counterpartyAlias: cleanMask,
      amountAfn: amountAfn,
      isInbound: true,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · $clock',
      referenceCode: refCode,
      memoDari: 'افزایش موجودی حساب افغانی',
      category: 'deposit',
      shariaContract: ShariaContractKind.wadiah,
      shariaLabelDari: 'افزایش موجودی',
      readTimeDari: clock,
    );

    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn + amountAfn,
      ),
      transactions: <TransactionRecordEntity>[tx, ...state.transactions],
    );
    _recentInboundLedger.add((amountAfn: amountAfn, timestampUtc: DateTime.now().toUtc()));
    state = nextState;
    _persistSnapshot(nextState);
  }

  void boostBeneficiaryToFirst(String beneficiaryId) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final next = state.beneficiaries.map((BeneficiaryEntity b) {
      if (b.id == beneficiaryId) {
        return b.copyWith(
          isFavorite: true,
          interactionScore: b.interactionScore + 15,
          lastInteractionAt: nowMs,
        );
      }
      return b;
    }).toList();
    state = state.copyWith(beneficiaries: next);
  }

  String submitTransferWithUndo(
    int amountAfn, {
    String recipientName = 'گیرنده پی‌بانک',
    String recipientAlias = '@pioneer',
    String memoDari = '',
    String? idempotencyKey,
    DeviceRuntimeTelemetry telemetry = const DeviceRuntimeTelemetry(),
    bool isInternationalRemittance = false,
    bool eddApproved = false,
    String? giftEnvelopeId,
    String? giftNoteDari,
  }) {
    _lastSecurityWarningDari = null;
    final validation = _transferValidator.execute(
      sender: state.wallet,
      recipientHandleOrPhone: recipientAlias,
      amountAfn: amountAfn,
      memoDari: memoDari,
    );
    if (!validation.isValid) {
      _lastSecurityWarningDari = validation.errorDari;
      return '';
    }

    final cleanName = sanitizeBankingText(recipientName, maxLength: 64);
    final cleanAlias = sanitizeBankingText(recipientAlias, maxLength: 48);
    final cleanMemo = sanitizeBankingText(memoDari, maxLength: 140);

    final preFlight = evaluateTransferPreFlight(
      amountAfn: amountAfn,
      recipientName: cleanName,
      recipientAlias: cleanAlias,
      isInternationalRemittance: isInternationalRemittance,
      eddApproved: eddApproved,
      telemetry: telemetry,
    );
    if (!preFlight.allowed) {
      _lastSecurityWarningDari = preFlight.messageDari;
      return '';
    }
    if (preFlight.requiresStepUp) {
      _lastSecurityWarningDari = preFlight.messageDari;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final effectiveKey = idempotencyKey ?? _nextUniqueId('idem-tr', nowMs);
    final fingerprint = AntiDoubleSpendIdempotencyGuard.computeFingerprint(
      action: 'p2p_transfer',
      target: cleanAlias,
      amountAfn: amountAfn,
      extra: cleanMemo,
    );
    final gate = _idempotencyGuard.tryAcquire(
      idempotencyKey: effectiveKey,
      fingerprint: fingerprint,
    );
    if (!gate.isAllowed) {
      return gate.existingTransactionId ?? '';
    }

    final clock = _currentClockDari();
    final txId = _nextUniqueId('tx', nowMs);
    final refCode = _nextVerhoeffRefCode(nowMs);
    final payload = <String, Object?>{
      'recipient_alias': cleanAlias,
      'amount_afn': amountAfn,
      'memo': cleanMemo,
    };
    final idem = _syncEngine.enqueue(
      endpoint: '/v1/transfers',
      payload: payload,
      explicitIdempotencyKey: effectiveKey,
    );
    _localDb?.enqueueOfflineMutation(
      idempotencyKey: idem,
      endpoint: '/v1/transfers',
      payload: payload,
    );

    var matchedExisting = false;
    final updatedBeneficiaries = state.beneficiaries.map((BeneficiaryEntity b) {
      if (b.username == cleanAlias ||
          b.phone == cleanAlias ||
          b.nameDari == cleanName) {
        matchedExisting = true;
        return b.copyWith(
          isFavorite: true,
          interactionScore: b.interactionScore + 15,
          lastInteractionAt: nowMs,
        );
      }
      return b;
    }).toList();

    if (!matchedExisting && cleanName.isNotEmpty) {
      final isHandle = cleanAlias.startsWith('@');
      updatedBeneficiaries.insert(
        0,
        BeneficiaryEntity(
          id: _nextUniqueId('ben', nowMs),
          nameDari: cleanName,
          username: isHandle ? cleanAlias.substring(1) : null,
          phone: isHandle ? '' : cleanAlias,
          cityDari: 'پی‌بانک',
          isPBankMember: true,
          interactionScore: 100,
          lastInteractionAt: nowMs,
          isFavorite: true,
          isOnline: true,
          lastSeenDari: 'عضو پی‌بانک',
        ),
      );
    }

    var completedFirstSendHere = false;
    final updatedMissions = state.rewards.missions.map((BankingMissionEntity m) {
      if (m.id == 'first_send' && !m.isCompleted) {
        completedFirstSendHere = true;
        return m.copyWith(isCompleted: true);
      }
      return m;
    }).toList();
    if (completedFirstSendHere) {
      _firstSendAttributedTxId = txId;
    }

    final isSenderPremium =
        state.wallet.isPremium && state.premium.goldenReceiptEnabled;
    final cleanGiftNote = giftNoteDari == null
        ? null
        : sanitizeBankingText(giftNoteDari, maxLength: 120);

    final newTx = TransactionRecordEntity(
      id: txId,
      counterpartyName: cleanName.isEmpty ? 'گیرنده پی‌بانک' : cleanName,
      counterpartyAlias: cleanAlias,
      amountAfn: amountAfn,
      isInbound: false,
      status: TransferPhaseStatus.pendingUndoWindow,
      isSeenByRecipient: false,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز — $clock',
      undoRemainingSeconds: 10,
      referenceCode: refCode,
      memoDari: cleanMemo.isEmpty ? 'انتقال فوری پول بدون کارمزد' : cleanMemo,
      shariaContract: ShariaContractKind.hawala,
      shariaLabelDari: 'انتقال فوری داخلی',
      readTimeDari: clock,
      issuerIsPremium: isSenderPremium,
      issuerReceiptThemeId: isSenderPremium ? state.premium.receiptThemeId : '',
      issuerAuraColorId: isSenderPremium ? state.premium.auraColorId : '',
      giftEnvelopeId: isSenderPremium ? giftEnvelopeId : null,
      giftNoteDari: isSenderPremium ? cleanGiftNote : null,
    );

    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn - amountAfn,
        monthlySpentAfn: state.wallet.monthlySpentAfn + amountAfn,
      ),
      beneficiaries: updatedBeneficiaries,
      transactions: <TransactionRecordEntity>[newTx, ...state.transactions],
      rewards: state.rewards.copyWith(
        p2pDone: state.rewards.p2pDone + 1,
        missions: updatedMissions,
      ),
    );
    _idempotencyGuard.commit(
      idempotencyKey: effectiveKey,
      fingerprint: fingerprint,
      transactionId: txId,
    );
    _recentOutboundLedger.add((amountAfn: amountAfn, timestampUtc: DateTime.now().toUtc()));
    if (_simSwapOrNewDeviceAtUtc != null) {
      _spentDuringCoolingOffAfn += amountAfn;
    }
    state = nextState;
    _persistSnapshot(nextState);
    _ensureUndoTickerRunning();
    return txId;
  }

  void undoTransfer(String txId) {
    final idx = state.transactions.indexWhere(
      (TransactionRecordEntity t) => t.id == txId || t.referenceCode == txId,
    );
    if (idx < 0) return;
    final target = state.transactions[idx];
    if (target.status != TransferPhaseStatus.pendingUndoWindow) return;

    final nextList = List<TransactionRecordEntity>.from(state.transactions)..removeAt(idx);
    // Roll back p2pDone & un-complete `first_send` mission if attributed to this undone transfer
    // (eliminates Send -> Undo -> Claim reward-farming exploit)
    final shouldRollbackFirstSend = _firstSendAttributedTxId == target.id;
    if (shouldRollbackFirstSend) {
      _firstSendAttributedTxId = null;
    }
    final rolledBackMissions = state.rewards.missions.map((BankingMissionEntity m) {
      if (shouldRollbackFirstSend && m.id == 'first_send' && !m.isClaimed) {
        return m.copyWith(isCompleted: false);
      }
      return m;
    }).toList();

    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn + target.amountAfn,
        monthlySpentAfn: (state.wallet.monthlySpentAfn - target.amountAfn).clamp(0, 999999999),
      ),
      transactions: nextList,
      rewards: state.rewards.copyWith(
        p2pDone: (state.rewards.p2pDone - 1).clamp(0, 999999),
        missions: rolledBackMissions,
      ),
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  void receiveInstantPayment({
    required int amountAfn,
    String senderName = 'دریافت پول با کد QR',
    String senderAlias = '@pbank.qr',
    String memoDari = 'واریز مستقیم به حساب افغانی',
    String shariaLabelDari = 'دریافت فوری QR',
  }) {
    if (amountAfn <= 0 || amountAfn > _maxSingleDepositAfn) return;
    if (state.wallet.balanceAfn > 900000000 - amountAfn) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final newTx = TransactionRecordEntity(
      id: _nextUniqueId('tx-in', nowMs),
      counterpartyName: sanitizeBankingText(senderName, maxLength: 64),
      counterpartyAlias: sanitizeBankingText(senderAlias, maxLength: 48),
      amountAfn: amountAfn,
      isInbound: true,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · $clock',
      referenceCode: _nextVerhoeffRefCode(nowMs),
      memoDari: sanitizeBankingText(memoDari, maxLength: 140),
      shariaContract: ShariaContractKind.wadiah,
      shariaLabelDari: shariaLabelDari,
      readTimeDari: clock,
    );
    final updatedMissions = state.rewards.missions.map((BankingMissionEntity m) {
      if (m.id == 'qr_payment' && !m.isCompleted) {
        return m.copyWith(isCompleted: true);
      }
      return m;
    }).toList();
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(balanceAfn: state.wallet.balanceAfn + amountAfn),
      transactions: <TransactionRecordEntity>[newTx, ...state.transactions],
      rewards: state.rewards.copyWith(missions: updatedMissions),
    );
    _recentInboundLedger.add((amountAfn: amountAfn, timestampUtc: DateTime.now().toUtc()));
    state = nextState;
    _persistSnapshot(nextState);
  }

  bool payMobileTopUp({
    required String phone,
    required String carrierNameDari,
    required int amountAfn,
    String? bundleTitleDari,
  }) {
    if (amountAfn <= 0 || amountAfn > state.wallet.balanceAfn) return false;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final tx = TransactionRecordEntity(
      id: 'tx-topup-$nowMs',
      counterpartyName: 'کریدت موبایل $carrierNameDari',
      counterpartyAlias: phone,
      amountAfn: amountAfn,
      isInbound: false,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: false,
      solarDateLabel: 'امروز · $clock',
      referenceCode: _nextVerhoeffRefCode(nowMs),
      memoDari: bundleTitleDari ?? 'خرید کریدت مستقیم $carrierNameDari',
      category: 'mobile_topup',
      shariaContract: ShariaContractKind.wakalah,
      shariaLabelDari: 'خرید کریدت موبایل',
      readTimeDari: clock,
    );
    final updatedMissions = state.rewards.missions.map((BankingMissionEntity m) {
      if (m.id == 'mobile_topup' && !m.isCompleted) {
        return m.copyWith(isCompleted: true);
      }
      return m;
    }).toList();
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn - amountAfn,
        monthlySpentAfn: state.wallet.monthlySpentAfn + amountAfn,
      ),
      transactions: <TransactionRecordEntity>[tx, ...state.transactions],
      rewards: state.rewards.copyWith(missions: updatedMissions),
    );
    state = nextState;
    _persistSnapshot(nextState);
    return true;
  }

  bool payBreshnaBill(BreshnaMeterEntity meter) {
    final authoritativeIdx = state.breshnaMeters.indexWhere(
      (BreshnaMeterEntity m) => m.id == meter.id,
    );
    final effectiveMeter = authoritativeIdx >= 0 ? state.breshnaMeters[authoritativeIdx] : meter;
    // Prevent double-payment of an already settled electricity bill
    if (effectiveMeter.isPaid) return false;

    final total = effectiveMeter.payableAfn;
    if (total <= 0 || total > state.wallet.balanceAfn) return false;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final tx = TransactionRecordEntity(
      id: _nextUniqueId('tx-dabs', nowMs),
      counterpartyName: 'برشنا (${effectiveMeter.nicknameDari})',
      counterpartyAlias: effectiveMeter.subscriptionNo,
      amountAfn: total,
      isInbound: false,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: false,
      solarDateLabel: 'امروز · $clock',
      referenceCode: _nextVerhoeffRefCode(nowMs),
      memoDari: 'تسویه بل برق دوره · میتر ${effectiveMeter.meterNo}',
      category: 'breshna_bill',
      shariaContract: ShariaContractKind.wakalah,
      shariaLabelDari: 'پرداخت بل برق برشنا',
      readTimeDari: clock,
    );
    final updatedMeters = state.breshnaMeters
        .map((BreshnaMeterEntity m) => m.id == effectiveMeter.id ? m.copyWith(isPaid: true) : m)
        .toList();
    final updatedMissions = state.rewards.missions.map((BankingMissionEntity m) {
      if (m.id == 'breshna_bill' && !m.isCompleted) {
        return m.copyWith(isCompleted: true);
      }
      return m;
    }).toList();
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn - total,
        monthlySpentAfn: state.wallet.monthlySpentAfn + total,
      ),
      breshnaMeters: updatedMeters,
      transactions: <TransactionRecordEntity>[tx, ...state.transactions],
      rewards: state.rewards.copyWith(
        billsDone: state.rewards.billsDone + 1,
        missions: updatedMissions,
      ),
    );
    state = nextState;
    _persistSnapshot(nextState);
    return true;
  }

  void toggleBreshnaAutoMonthly(String meterId) {
    final next = state.breshnaMeters
        .map(
          (BreshnaMeterEntity m) =>
              m.id == meterId ? m.copyWith(autoMonthlyFetch: !m.autoMonthlyFetch) : m,
        )
        .toList();
    state = state.copyWith(breshnaMeters: next);
  }

  void addBreshnaMeter({required String nicknameDari, required String meterDigits}) {
    final clean = meterDigits.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.length < 5) return;
    final subCode = clean.length >= 6 ? clean.substring(0, 6) : clean;
    final tail = int.tryParse(subCode.substring(subCode.length - 2)) ?? 4;
    final dynamicTotal = 680 + (tail % 9) * 45;
    final added = BreshnaMeterEntity(
      id: 'meter-${DateTime.now().millisecondsSinceEpoch}',
      nicknameDari: nicknameDari.trim().isEmpty ? 'اشتراک $subCode' : nicknameDari.trim(),
      subscriptionNo: subCode,
      meterNo: clean,
      billNo: '۱۰۱۶۱۱۹۱۴۰۵۰۲$subCode',
      customerNameDari: state.wallet.fullNameDari,
      fatherNameDari: 'مشترک رسمی برشنا',
      addressDari: 'شبکه توزیع د افغانستان برشنا شرکت',
      cycleDari: 'دوره جاری ۱۴۰۵',
      dueDateDari: '۱۴۰۵/۰۹/۳۰',
      junctionDari: 'جنکشن مرکزی',
      previousKwh: 10200,
      currentKwh: 10410,
      miscAfn: 22,
      payableAfn: dynamicTotal,
    );
    state = state.copyWith(breshnaMeters: <BreshnaMeterEntity>[added, ...state.breshnaMeters]);
  }

  void claimRewardAmount(int amountAfn, String labelDari) {
    if (amountAfn <= 0) return;
    final remainingCap = (state.rewards.season1CapAfn - state.rewards.season1ClaimedAfn)
        .clamp(0, state.rewards.season1CapAfn);
    final safeGrant = amountAfn.clamp(0, remainingCap);
    if (safeGrant <= 0) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final rewardTx = TransactionRecordEntity(
      id: _nextUniqueId('tx-rew', nowMs),
      counterpartyName: sanitizeBankingText(labelDari, maxLength: 64),
      counterpartyAlias: '@pbank.rewards',
      amountAfn: safeGrant,
      isInbound: true,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · $clock',
      referenceCode: _nextVerhoeffRefCode(nowMs),
      memoDari: 'افزودن فوری پاداش ماموریت پی‌بانک',
      category: 'deposit',
      shariaContract: ShariaContractKind.hibah,
      shariaLabelDari: 'پاداش ماموریت',
      readTimeDari: clock,
    );
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(balanceAfn: state.wallet.balanceAfn + safeGrant),
      rewards: state.rewards.copyWith(
        season1ClaimedAfn:
            (state.rewards.season1ClaimedAfn + safeGrant).clamp(0, state.rewards.season1CapAfn),
      ),
      transactions: <TransactionRecordEntity>[rewardTx, ...state.transactions],
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  void claimRewardsVault() {
    final r = state.rewards;
    final readyMissionSum = r.missions
        .where((BankingMissionEntity m) => m.isCompleted && !m.isClaimed)
        .fold<int>(0, (int s, BankingMissionEntity m) => s + m.rewardAfn);
    final readyRefSum = r.referrals
        .where((ReferralFriendEntity f) => f.status == 'ready')
        .fold<int>(0, (int s, ReferralFriendEntity f) => s + f.rewardAfn);
    final dailyCheckIn = r.checkedInToday ? 0 : 2;
    final rawTotal = readyMissionSum + readyRefSum + dailyCheckIn;
    final remainingCap = (r.season1CapAfn - r.season1ClaimedAfn).clamp(0, r.season1CapAfn);
    final total = rawTotal.clamp(0, remainingCap);
    if (total <= 0) return;

    final nextMissions = r.missions
        .map((BankingMissionEntity m) => m.isCompleted ? m.copyWith(isClaimed: true) : m)
        .toList();
    final nextRefs = r.referrals
        .map((ReferralFriendEntity f) => f.status == 'ready' ? f.copyWith(status: 'rewarded') : f)
        .toList();

    claimRewardAmount(total, 'پاداش ماموریت‌های پی‌بانک');
    state = state.copyWith(
      rewards: state.rewards.copyWith(
        claimableVaultAfn: 0,
        checkedInToday: true,
        streakDays: r.checkedInToday ? r.streakDays : (r.streakDays + 1).clamp(1, 7),
        streakClaimedAfn: r.checkedInToday ? r.streakClaimedAfn : r.streakClaimedAfn + 2,
        missions: nextMissions,
        referrals: nextRefs,
      ),
    );
  }

  void updateRewardsSnapshot(RewardsSnapshotEntity next) {
    state = state.copyWith(rewards: next);
  }

  bool activatePremiumPlan({required String planId, required int priceAfn, String? titleDari}) {
    if (priceAfn <= 0 || priceAfn > state.wallet.balanceAfn) {
      return false;
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final tx = TransactionRecordEntity(
      id: _nextUniqueId('tx-prem', nowMs),
      counterpartyName: titleDari ?? 'اشتراک پی‌بانک پریمیوم',
      counterpartyAlias: '@pbank.premium',
      amountAfn: priceAfn,
      isInbound: false,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · $clock',
      referenceCode: 'PB-${((nowMs + _txSequence) % 900000) + 100000}',
      memoDari: 'فعال‌سازی تیک آبی، هاله نورانی و امکانات ویژه پیشگامان',
      category: 'premium',
      shariaContract: ShariaContractKind.wakalah,
      shariaLabelDari: 'اشتراک پریمیوم',
      readTimeDari: clock,
    );
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn - priceAfn,
        monthlySpentAfn: state.wallet.monthlySpentAfn + priceAfn,
        isPremium: true,
      ),
      premium: state.premium.copyWith(activePlanId: planId),
      transactions: <TransactionRecordEntity>[tx, ...state.transactions],
    );
    state = nextState;
    _persistSnapshot(nextState);
    return true;
  }

  /// Records an inbound transfer originated by a verified PBank Premium member.
  /// Even if the current user is on a standard (non-premium) account, the receipt
  /// carries the sender's luxury theme, authenticity seal, and optional gift envelope.
  void recordInboundPremiumTransfer({
    required int amountAfn,
    required String senderName,
    String senderAlias = '@premium_member',
    String issuerReceiptThemeId = 'gold',
    String issuerAuraColorId = 'gold',
    String memoDari = 'واریز فوری از عضو پی‌بانک پریمیوم',
    String? giftEnvelopeId,
    String? giftNoteDari,
  }) {
    if (amountAfn <= 0) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final tx = TransactionRecordEntity(
      id: _nextUniqueId('tx-in-prem', nowMs),
      counterpartyName: sanitizeBankingText(senderName, maxLength: 64),
      counterpartyAlias: sanitizeBankingText(senderAlias, maxLength: 48),
      amountAfn: amountAfn,
      isInbound: true,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز — $clock',
      referenceCode: 'PB-${((nowMs + _txSequence) % 900000) + 100000}',
      memoDari: sanitizeBankingText(memoDari, maxLength: 140),
      shariaContract: ShariaContractKind.hawala,
      shariaLabelDari: 'دریافت فوری داخلی',
      readTimeDari: clock,
      issuerIsPremium: true,
      issuerReceiptThemeId: issuerReceiptThemeId,
      issuerAuraColorId: issuerAuraColorId,
      giftEnvelopeId: giftEnvelopeId,
      giftNoteDari: giftNoteDari == null
          ? null
          : sanitizeBankingText(giftNoteDari, maxLength: 120),
    );
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(balanceAfn: state.wallet.balanceAfn + amountAfn),
      transactions: <TransactionRecordEntity>[tx, ...state.transactions],
    );
    _recentInboundLedger.add((amountAfn: amountAfn, timestampUtc: DateTime.now().toUtc()));
    state = nextState;
    _persistSnapshot(nextState);
  }

  bool giftPremiumToContact(BeneficiaryEntity contact, int priceAfn) {
    if (priceAfn <= 0 || priceAfn > state.wallet.balanceAfn) {
      return false;
    }
    final existing = state.premium.premiumContactIds;
    final nextIds = existing.contains(contact.id)
        ? existing
        : <String>[...existing, contact.id];
    const paletteCycle = <String>['gold', 'emerald', 'lapis', 'obsidian'];
    final nextContactAuras = Map<String, String>.from(state.premium.contactAuraColors);
    nextContactAuras.putIfAbsent(
      contact.id,
      () => paletteCycle[nextIds.length % paletteCycle.length],
    );
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final giftTx = TransactionRecordEntity(
      id: _nextUniqueId('tx-gift', nowMs),
      counterpartyName: 'هدیه پریمیوم به ${contact.nameDari}',
      counterpartyAlias: contact.username ?? contact.phone,
      amountAfn: priceAfn,
      isInbound: false,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز — $clock',
      referenceCode: 'PB-${((nowMs + _txSequence) % 900000) + 100000}',
      memoDari: 'فعال‌سازی تیک آبی و هاله نورانی برای ${contact.nameDari}',
      category: 'premium',
      shariaContract: ShariaContractKind.wakalah,
      shariaLabelDari: 'هدیه اشتراک پریمیوم',
      readTimeDari: clock,
      issuerIsPremium: state.wallet.isPremium,
      issuerReceiptThemeId: state.wallet.isPremium ? state.premium.receiptThemeId : '',
      issuerAuraColorId: state.wallet.isPremium ? state.premium.auraColorId : '',
    );
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn - priceAfn,
        monthlySpentAfn: state.wallet.monthlySpentAfn + priceAfn,
      ),
      premium: state.premium.copyWith(
        premiumContactIds: nextIds,
        contactAuraColors: nextContactAuras,
      ),
      transactions: <TransactionRecordEntity>[giftTx, ...state.transactions],
    );
    state = nextState;
    _persistSnapshot(nextState);
    return true;
  }

  void updatePremiumSettings(PremiumSettingsEntity updated) {
    final nextState = state.copyWith(premium: updated);
    state = nextState;
    _persistSnapshot(nextState);
  }

  void updateProfileDetails({
    String? fullNameDari,
    String? pbankAlias,
    String? bioDari,
    String? phone,
    String? avatarAsset,
    DabKycTierEntity? kycTier,
    String? kycStatus,
    String? tazkiraNumber,
    String? birthDateDari,
    bool? kycNfcChipVerified,
    bool? kycLivenessVerified,
    String? kycVerifiedAtSolar,
    String? kycRejectionReasonDari,
    String? kycBranchBookingCode,
    String? kycBranchNameDari,
    String? kycBranchSlotDari,
    String? kycBranchHandoverPin,
  }) {
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        fullNameDari: fullNameDari,
        pbankAlias: pbankAlias,
        bioDari: bioDari,
        phone: phone,
        avatarAsset: avatarAsset,
        kycTier: kycTier,
        kycStatus: kycStatus,
        tazkiraNumber: tazkiraNumber,
        birthDateDari: birthDateDari,
        kycNfcChipVerified: kycNfcChipVerified,
        kycLivenessVerified: kycLivenessVerified,
        kycVerifiedAtSolar: kycVerifiedAtSolar,
        kycRejectionReasonDari: kycRejectionReasonDari,
        kycBranchBookingCode: kycBranchBookingCode,
        kycBranchNameDari: kycBranchNameDari,
        kycBranchSlotDari: kycBranchSlotDari,
        kycBranchHandoverPin: kycBranchHandoverPin,
      ),
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  void completeNfcTier2Verification({
    required String tazkiraNumber,
    required String fullNameDari,
    required String sodSignatureHex,
  }) {
    final promotedTier = state.wallet.kycTier == DabKycTierEntity.tier3Platinum
        ? DabKycTierEntity.tier3Platinum
        : DabKycTierEntity.tier2Verified;
    final updatedMissions = state.rewards.missions.map((BankingMissionEntity m) {
      if (m.id == 'kyc_verify' && !m.isCompleted) {
        return m.copyWith(isCompleted: true);
      }
      return m;
    }).toList();
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        fullNameDari: fullNameDari.trim().isEmpty ? state.wallet.fullNameDari : fullNameDari.trim(),
        tazkiraNumber: tazkiraNumber,
        kycTier: promotedTier,
        kycStatus: 'verified',
        kycNfcChipVerified: true,
        kycLivenessVerified: true,
        kycVerifiedAtSolar: '۱۴۰۵/۰۹/۱۸',
        kycRejectionReasonDari: '',
      ),
      rewards: state.rewards.copyWith(missions: updatedMissions),
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  void bookTier3BranchAppointment({
    required String bookingCode,
    required String branchNameDari,
    required String slotLabelDari,
    required String handoverPin,
  }) {
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        kycBranchBookingCode: bookingCode,
        kycBranchNameDari: branchNameDari,
        kycBranchSlotDari: slotLabelDari,
        kycBranchHandoverPin: handoverPin,
      ),
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  void cancelTier3BranchAppointment() {
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        kycBranchBookingCode: '',
        kycBranchNameDari: '',
        kycBranchSlotDari: '',
        kycBranchHandoverPin: '',
      ),
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  void completeTier3InPersonVerification() {
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        kycTier: DabKycTierEntity.tier3Platinum,
        kycStatus: 'verified',
        kycNfcChipVerified: true,
        kycLivenessVerified: true,
        kycVerifiedAtSolar: '۱۴۰۵/۰۹/۱۸',
        kycRejectionReasonDari: '',
        kycBranchBookingCode: '',
        kycBranchNameDari: '',
        kycBranchSlotDari: '',
        kycBranchHandoverPin: '',
      ),
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  void updatePhysicalCardState({
    bool? isCardLinked,
    String? cardStatus,
    String? cardColor,
    String? cardSerial,
    String? cardNumber,
    bool? cardFrozen,
    bool? cardAtmEnabled,
    bool? cardPosNfcEnabled,
    bool? cardNfcTapEnabled,
    bool? cardOnlineEnabled,
    int? cardAtmLimitK,
    int? cardPosLimitK,
    int? cardOnlineLimitK,
    String? cardPinBlockHex,
    int? cardPinWrongTries,
    int? cardAtc,
    String? cardDeliveryAddress,
    String? cardOrderTrackingCode,
    String? cardOrderHandoverPin,
    bool? hasVirtualCard,
    int? cardIssuedCount,
    List<String>? consumedCardQrTokens,
  }) {
    final nextState = state.copyWith(
      isCardLinked: isCardLinked,
      cardStatus: cardStatus,
      cardColor: cardColor,
      cardSerial: cardSerial,
      cardNumber: cardNumber,
      cardFrozen: cardFrozen,
      cardAtmEnabled: cardAtmEnabled,
      cardPosNfcEnabled: cardPosNfcEnabled,
      cardNfcTapEnabled: cardNfcTapEnabled,
      cardOnlineEnabled: cardOnlineEnabled,
      cardAtmLimitK: cardAtmLimitK,
      cardPosLimitK: cardPosLimitK,
      cardOnlineLimitK: cardOnlineLimitK,
      cardPinBlockHex: cardPinBlockHex,
      cardPinWrongTries: cardPinWrongTries,
      cardAtc: cardAtc,
      cardDeliveryAddress: cardDeliveryAddress,
      cardOrderTrackingCode: cardOrderTrackingCode,
      cardOrderHandoverPin: cardOrderHandoverPin,
      hasVirtualCard: hasVirtualCard,
      cardIssuedCount: cardIssuedCount,
      consumedCardQrTokens: consumedCardQrTokens,
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  bool recordCardPurchase({
    required int amountAfn,
    required String merchantNameDari,
    required String channelLabelDari,
    required String authCode,
    String channelKey = 'pos',
  }) {
    if (amountAfn <= 0 || amountAfn > state.wallet.balanceAfn) return false;
    if (state.cardFrozen || state.cardStatus == 'permanently_closed' || state.cardStatus == 'expired') {
      return false;
    }
    if (!state.isCardLinked && !state.hasVirtualCard) return false;
    if (channelKey == 'atm' && (!state.cardAtmEnabled || state.cardAtmSpentTodayAfn + amountAfn > state.cardAtmLimitK * 1000)) {
      return false;
    }
    if (channelKey == 'pos' && (!state.cardPosNfcEnabled || state.cardPosSpentTodayAfn + amountAfn > state.cardPosLimitK * 1000)) {
      return false;
    }
    if (channelKey == 'online' && (!state.cardOnlineEnabled || state.cardOnlineSpentTodayAfn + amountAfn > state.cardOnlineLimitK * 1000)) {
      return false;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final tx = TransactionRecordEntity(
      id: _nextUniqueId('card', nowMs),
      counterpartyName: sanitizeBankingText(merchantNameDari, maxLength: 64),
      counterpartyAlias: 'AfPay · $channelLabelDari',
      amountAfn: amountAfn,
      isInbound: false,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · ${_currentClockDari()}',
      referenceCode: 'AF-$authCode',
      memoDari: 'پرداخت با کارت سفید پی‌بانک ($channelLabelDari)',
      category: 'card_payment',
      shariaContract: ShariaContractKind.wakalah,
      shariaLabelDari: 'خرید کارتی (شبکه AfPay)',
      readTimeDari: _currentClockDari(),
      feeAfn: 0,
    );
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn - amountAfn,
        monthlySpentAfn: state.wallet.monthlySpentAfn + amountAfn,
      ),
      cardAtmSpentTodayAfn:
          channelKey == 'atm' ? state.cardAtmSpentTodayAfn + amountAfn : state.cardAtmSpentTodayAfn,
      cardPosSpentTodayAfn:
          channelKey == 'pos' ? state.cardPosSpentTodayAfn + amountAfn : state.cardPosSpentTodayAfn,
      cardOnlineSpentTodayAfn: channelKey == 'online'
          ? state.cardOnlineSpentTodayAfn + amountAfn
          : state.cardOnlineSpentTodayAfn,
      transactions: <TransactionRecordEntity>[tx, ...state.transactions],
    );
    state = nextState;
    _persistSnapshot(nextState);
    return true;
  }

  bool chargeCardReissueFee({
    required int feeAfn,
    required String reasonDari,
  }) {
    if (feeAfn <= 0) return true;
    if (state.wallet.balanceAfn < feeAfn) return false;
    final tx = TransactionRecordEntity(
      id: 'card-fee-${DateTime.now().millisecondsSinceEpoch}',
      counterpartyName: 'کارمزد صدور مجدد کارت سفید',
      counterpartyAlias: 'PBank · AfPay',
      amountAfn: feeAfn,
      isInbound: false,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · ${_currentClockDari()}',
      referenceCode: 'FEE-${DateTime.now().millisecondsSinceEpoch % 900000 + 100000}',
      memoDari: reasonDari,
      category: 'card_fee',
      shariaContract: ShariaContractKind.wakalah,
      shariaLabelDari: 'کارمزد خدمات صدور کارت',
      readTimeDari: _currentClockDari(),
      feeAfn: 0,
    );
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn - feeAfn,
        monthlySpentAfn: state.wallet.monthlySpentAfn + feeAfn,
      ),
      transactions: <TransactionRecordEntity>[tx, ...state.transactions],
    );
    state = nextState;
    _persistSnapshot(nextState);
    return true;
  }

  bool disputeAndRefundCardTransaction(String txId) {
    if (state.disputedCardTxIds.contains(txId)) return false;
    final target = state.transactions
        .where((TransactionRecordEntity t) => t.id == txId && t.category == 'card_payment')
        .firstOrNull;
    if (target == null) return false;

    final refundTx = TransactionRecordEntity(
      id: 'card-refund-${DateTime.now().millisecondsSinceEpoch}',
      counterpartyName: 'بازگشت وجه · ${target.counterpartyName}',
      counterpartyAlias: 'AfPay Dispute',
      amountAfn: target.amountAfn,
      isInbound: true,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · ${_currentClockDari()}',
      referenceCode: 'REV-${target.referenceCode.replaceFirst('AF-', '')}',
      memoDari: 'تأیید پیگیری مغایرت و عودت وجه تراکنش کارتی',
      category: 'card_refund',
      shariaContract: ShariaContractKind.wadiah,
      shariaLabelDari: 'بازگشت وجه مغایرت کارتی',
      readTimeDari: _currentClockDari(),
      feeAfn: 0,
    );
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn + target.amountAfn,
      ),
      disputedCardTxIds: <String>[...state.disputedCardTxIds, txId],
      transactions: <TransactionRecordEntity>[refundTx, ...state.transactions],
    );
    state = nextState;
    _persistSnapshot(nextState);
    return true;
  }

  static const Map<String, String> _knownContactAvatars = <String, String>{
    'احمد ولی قاسمی': 'assets/avatars/contact-ahmad.jpg',
    'مریم رحیمی': 'assets/avatars/contact-maryam.jpg',
    'نصیر احمدی': 'assets/avatars/contact-nasir.jpg',
    'فرهاد نادری': 'assets/avatars/contact-farhad.jpg',
    'سارا حسینی': 'assets/avatars/contact-sara.jpg',
  };

  void toggleTopContactFavorite(String beneficiaryId) {
    final target = state.beneficiaries
        .where((BeneficiaryEntity b) => b.id == beneficiaryId)
        .firstOrNull;
    if (target == null || !target.isPBankMember) return;

    final currentFavCount = state.beneficiaries
        .where((BeneficiaryEntity b) => b.isPBankMember && b.isFavorite)
        .length;
    if (!target.isFavorite && currentFavCount >= 5) {
      return;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final next = state.beneficiaries.map((BeneficiaryEntity b) {
      if (b.id == beneficiaryId) {
        return b.copyWith(
          isFavorite: !b.isFavorite,
          lastInteractionAt: !b.isFavorite ? nowMs : b.lastInteractionAt,
        );
      }
      return b;
    }).toList();
    state = state.copyWith(beneficiaries: next);
  }

  BeneficiaryEntity addBeneficiary({
    required String nameDari,
    required String phone,
    String? avatarAsset,
    bool isPBankMember = true,
  }) {
    final cleanName = nameDari.trim();
    final cleanPhone = phone.trim();
    final existing = state.beneficiaries
        .where(
          (BeneficiaryEntity b) =>
              b.nameDari == cleanName || (cleanPhone.isNotEmpty && b.phone == cleanPhone),
        )
        .firstOrNull;
    if (existing != null) {
      boostBeneficiaryToFirst(existing.id);
      return existing;
    }

    final currentFavCount = state.beneficiaries
        .where((BeneficiaryEntity b) => b.isPBankMember && b.isFavorite)
        .length;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final suffix = cleanPhone.replaceAll(RegExp(r'\D'), '');
    final tail = suffix.length >= 4 ? suffix.substring(suffix.length - 4) : '1000';
    final resolvedAvatar = avatarAsset ?? _knownContactAvatars[cleanName];
    final added = BeneficiaryEntity(
      id: 'ben-$nowMs',
      nameDari: cleanName,
      username: isPBankMember ? 'pioneer_$tail' : null,
      phone: cleanPhone,
      cityDari: 'افغانستان',
      isPBankMember: isPBankMember,
      interactionScore: isPBankMember ? 200 : 50,
      lastInteractionAt: nowMs,
      isFavorite: isPBankMember && currentFavCount < 5,
      isOnline: isPBankMember,
      lastSeenDari: isPBankMember ? 'عضو پی‌بانک' : 'در پی‌بانک نیست',
      avatarAsset: resolvedAvatar,
    );
    state = state.copyWith(beneficiaries: <BeneficiaryEntity>[added, ...state.beneficiaries]);
    return added;
  }

  void toggleSecurityFlag({bool? twoFactor, bool? biometric, bool? screenshotGuard}) {
    state = state.copyWith(
      twoFactorEnabled: twoFactor ?? state.twoFactorEnabled,
      biometricUnlockEnabled: biometric ?? state.biometricUnlockEnabled,
      screenshotProtectionEnabled: screenshotGuard ?? state.screenshotProtectionEnabled,
    );
  }

  void toggleDeviceTransferPermission(String deviceId) {
    final next = state.activeDevices.map((ActiveDeviceSessionEntity d) {
      if (d.id == deviceId) {
        return d.copyWith(canTransferMoney: !d.canTransferMoney);
      }
      return d;
    }).toList();
    state = state.copyWith(activeDevices: next);
  }

  void revokeDeviceSession(String deviceId) {
    state = state.copyWith(
      activeDevices: state.activeDevices
          .where((ActiveDeviceSessionEntity d) => d.isCurrent || d.id != deviceId)
          .toList(),
    );
  }

  void revokeAllOtherDevices() {
    state = state.copyWith(
      activeDevices:
          state.activeDevices.where((ActiveDeviceSessionEntity d) => d.isCurrent).toList(),
    );
  }

  void _ensureUndoTickerRunning() {
    _undoTicker?.cancel();
    _undoTicker = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      var anyPending = false;
      final updated = state.transactions.map((TransactionRecordEntity tx) {
        if (tx.status == TransferPhaseStatus.pendingUndoWindow) {
          if (tx.undoRemainingSeconds <= 1) {
            return tx.copyWith(
              status: TransferPhaseStatus.posted,
              undoRemainingSeconds: 0,
              isSeenByRecipient: true,
            );
          }
          anyPending = true;
          return tx.copyWith(undoRemainingSeconds: tx.undoRemainingSeconds - 1);
        }
        return tx;
      }).toList();

      state = state.copyWith(transactions: updated);
      if (!anyPending) {
        timer.cancel();
      }
    });
  }
}

final NotifierProvider<PBankWalletController, PBankWalletState> pbankWalletProvider =
    NotifierProvider<PBankWalletController, PBankWalletState>(PBankWalletController.new);
