import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/database/encrypted_db.dart';
import '../../../shared/network/api_client.dart';
import '../../../shared/network/offline_sync_engine.dart';
import '../../../shared/security/certificate_pinning_interceptor.dart';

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
    this.cardColor = 'pistachio',
    this.cardSerial = '',
    this.cardNumber = '',
    this.cardFrozen = false,
    this.cardAtmEnabled = true,
    this.cardPosNfcEnabled = true,
    this.cardOnlineLimitK = 100,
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

  // Persisted Physical PBank Card State
  final bool isCardLinked;
  final String cardColor;
  final String cardSerial;
  final String cardNumber;
  final bool cardFrozen;
  final bool cardAtmEnabled;
  final bool cardPosNfcEnabled;
  final int cardOnlineLimitK;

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
    String? cardColor,
    String? cardSerial,
    String? cardNumber,
    bool? cardFrozen,
    bool? cardAtmEnabled,
    bool? cardPosNfcEnabled,
    int? cardOnlineLimitK,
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
      cardColor: cardColor ?? this.cardColor,
      cardSerial: cardSerial ?? this.cardSerial,
      cardNumber: cardNumber ?? this.cardNumber,
      cardFrozen: cardFrozen ?? this.cardFrozen,
      cardAtmEnabled: cardAtmEnabled ?? this.cardAtmEnabled,
      cardPosNfcEnabled: cardPosNfcEnabled ?? this.cardPosNfcEnabled,
      cardOnlineLimitK: cardOnlineLimitK ?? this.cardOnlineLimitK,
    );
  }
}

class PBankWalletController extends Notifier<PBankWalletState> {
  Timer? _undoTicker;
  PBankLocalDatabase? _localDb;
  late final PBankApiClient _apiClient = PBankApiClient(
    baseUrl: 'https://api.pbank.af',
    pinnedSpkiSha256Base64: <String>{
      SpkiPinningConfig.productionPBank2026.primarySpkiSha256Base64,
      SpkiPinningConfig.productionPBank2026.backupSpkiSha256Base64,
    },
  );
  late final OfflineSyncEngine _syncEngine = OfflineSyncEngine(
    transport: (String endpoint, String idemKey, Map<String, Object?> payload) async {
      try {
        await _apiClient.client.post<Map<String, Object?>>(endpoint, data: payload);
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
          'isCardLinked': next.isCardLinked,
          'cardColor': next.cardColor,
          'cardSerial': next.cardSerial,
          'cardNumber': next.cardNumber,
          'cardFrozen': next.cardFrozen,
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
      beneficiaries: <BeneficiaryEntity>[],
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
    if (amountAfn <= 0) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final refCode = 'PB-${(nowMs % 900000) + 100000}';

    final payload = <String, Object?>{
      'amount_afn': amountAfn,
      'method': methodTitleDari,
      'source': sourceMask,
    };
    final idem = _syncEngine.enqueue(endpoint: '/v1/ledger/topup', payload: payload);
    _localDb?.enqueueOfflineMutation(
      idempotencyKey: idem,
      endpoint: '/v1/ledger/topup',
      payload: payload,
    );

    final tx = TransactionRecordEntity(
      id: 'tx-topup-acc-$nowMs',
      counterpartyName: methodTitleDari,
      counterpartyAlias: sourceMask,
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
  }) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final txId = 'tx-$nowMs';
    final refCode = 'PB-${(nowMs % 900000) + 100000}';
    final payload = <String, Object?>{
      'recipient_alias': recipientAlias,
      'amount_afn': amountAfn,
      'memo': memoDari,
    };
    final idem = _syncEngine.enqueue(endpoint: '/v1/transfers', payload: payload);
    _localDb?.enqueueOfflineMutation(
      idempotencyKey: idem,
      endpoint: '/v1/transfers',
      payload: payload,
    );

    var matchedExisting = false;
    final updatedBeneficiaries = state.beneficiaries.map((BeneficiaryEntity b) {
      if (b.username == recipientAlias ||
          b.phone == recipientAlias ||
          b.nameDari == recipientName) {
        matchedExisting = true;
        return b.copyWith(
          isFavorite: true,
          interactionScore: b.interactionScore + 15,
          lastInteractionAt: nowMs,
        );
      }
      return b;
    }).toList();

    if (!matchedExisting && recipientName.trim().isNotEmpty) {
      final cleanAlias = recipientAlias.trim();
      final isHandle = cleanAlias.startsWith('@');
      updatedBeneficiaries.insert(
        0,
        BeneficiaryEntity(
          id: 'ben-$nowMs',
          nameDari: recipientName.trim(),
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

    final updatedMissions = state.rewards.missions.map((BankingMissionEntity m) {
      if (m.id == 'first_send' && !m.isCompleted) {
        return m.copyWith(isCompleted: true);
      }
      return m;
    }).toList();

    final newTx = TransactionRecordEntity(
      id: txId,
      counterpartyName: recipientName,
      counterpartyAlias: recipientAlias,
      amountAfn: amountAfn,
      isInbound: false,
      status: TransferPhaseStatus.pendingUndoWindow,
      isSeenByRecipient: false,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · $clock',
      undoRemainingSeconds: 10,
      referenceCode: refCode,
      memoDari: memoDari.isEmpty ? 'انتقال فوری پول بدون کارمزد' : memoDari,
      shariaContract: ShariaContractKind.hawala,
      shariaLabelDari: 'انتقال فوری داخلی',
      readTimeDari: clock,
    );

    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: (state.wallet.balanceAfn - amountAfn).clamp(0, 999999999),
        monthlySpentAfn: state.wallet.monthlySpentAfn + amountAfn,
      ),
      beneficiaries: updatedBeneficiaries,
      transactions: <TransactionRecordEntity>[newTx, ...state.transactions],
      rewards: state.rewards.copyWith(
        p2pDone: state.rewards.p2pDone + 1,
        missions: updatedMissions,
      ),
    );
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
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: state.wallet.balanceAfn + target.amountAfn,
        monthlySpentAfn: (state.wallet.monthlySpentAfn - target.amountAfn).clamp(0, 999999999),
      ),
      transactions: nextList,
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
    if (amountAfn <= 0) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final newTx = TransactionRecordEntity(
      id: 'tx-in-$nowMs',
      counterpartyName: senderName,
      counterpartyAlias: senderAlias,
      amountAfn: amountAfn,
      isInbound: true,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · $clock',
      referenceCode: 'PB-${(nowMs % 900000) + 100000}',
      memoDari: memoDari,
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
      referenceCode: 'PB-${(nowMs % 900000) + 100000}',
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
    final total = meter.payableAfn;
    if (total > state.wallet.balanceAfn) return false;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final tx = TransactionRecordEntity(
      id: 'tx-dabs-$nowMs',
      counterpartyName: 'برشنا (${meter.nicknameDari})',
      counterpartyAlias: meter.subscriptionNo,
      amountAfn: total,
      isInbound: false,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: false,
      solarDateLabel: 'امروز · $clock',
      referenceCode: 'PB-${(nowMs % 900000) + 100000}',
      memoDari: 'تسویه بل برق دوره · میتر ${meter.meterNo}',
      category: 'breshna_bill',
      shariaContract: ShariaContractKind.wakalah,
      shariaLabelDari: 'پرداخت بل برق برشنا',
      readTimeDari: clock,
    );
    final updatedMeters = state.breshnaMeters
        .map((BreshnaMeterEntity m) => m.id == meter.id ? m.copyWith(isPaid: true) : m)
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
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final rewardTx = TransactionRecordEntity(
      id: 'tx-rew-$nowMs',
      counterpartyName: labelDari,
      counterpartyAlias: '@pbank.rewards',
      amountAfn: amountAfn,
      isInbound: true,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · $clock',
      referenceCode: 'PB-${(nowMs % 900000) + 100000}',
      memoDari: 'افزودن فوری پاداش ماموریت پی‌بانک',
      category: 'deposit',
      shariaContract: ShariaContractKind.hibah,
      shariaLabelDari: 'پاداش ماموریت',
      readTimeDari: clock,
    );
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(balanceAfn: state.wallet.balanceAfn + amountAfn),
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
    final total = readyMissionSum + readyRefSum + dailyCheckIn;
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
        season1ClaimedAfn: (r.season1ClaimedAfn + total).clamp(0, r.season1CapAfn),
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
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final tx = TransactionRecordEntity(
      id: 'tx-prem-$nowMs',
      counterpartyName: titleDari ?? 'اشتراک پی‌بانک پریمیوم',
      counterpartyAlias: '@pbank.premium',
      amountAfn: priceAfn,
      isInbound: false,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · $clock',
      referenceCode: 'PB-${(nowMs % 900000) + 100000}',
      memoDari: 'فعال‌سازی تیک آبی، هاله نورانی و امکانات ویژه پیشگامان',
      category: 'premium',
      shariaContract: ShariaContractKind.wakalah,
      shariaLabelDari: 'اشتراک پریمیوم',
      readTimeDari: clock,
    );
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: (state.wallet.balanceAfn - priceAfn).clamp(0, 999999999),
        isPremium: true,
      ),
      premium: state.premium.copyWith(activePlanId: planId),
      transactions: <TransactionRecordEntity>[tx, ...state.transactions],
    );
    state = nextState;
    _persistSnapshot(nextState);
    return true;
  }

  void giftPremiumToContact(BeneficiaryEntity contact, int priceAfn) {
    final existing = state.premium.premiumContactIds;
    final nextIds = existing.contains(contact.id)
        ? existing
        : <String>[...existing, contact.id];
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final clock = _currentClockDari();
    final giftTx = TransactionRecordEntity(
      id: 'tx-gift-$nowMs',
      counterpartyName: 'هدیه پریمیوم به ${contact.nameDari}',
      counterpartyAlias: contact.username ?? contact.phone,
      amountAfn: priceAfn,
      isInbound: false,
      status: TransferPhaseStatus.posted,
      isSeenByRecipient: true,
      isVerifiedRecipient: true,
      solarDateLabel: 'امروز · $clock',
      referenceCode: 'PB-${(nowMs % 900000) + 100000}',
      memoDari: 'فعال‌سازی تیک آبی و هاله نورانی برای ${contact.nameDari}',
      category: 'premium',
      shariaContract: ShariaContractKind.wakalah,
      shariaLabelDari: 'هدیه اشتراک پریمیوم',
      readTimeDari: clock,
    );
    final nextState = state.copyWith(
      wallet: state.wallet.copyWith(
        balanceAfn: (state.wallet.balanceAfn - priceAfn).clamp(0, 999999999),
      ),
      premium: state.premium.copyWith(premiumContactIds: nextIds),
      transactions: <TransactionRecordEntity>[giftTx, ...state.transactions],
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  void updatePremiumSettings(PremiumSettingsEntity updated) {
    state = state.copyWith(premium: updated);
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
      ),
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  void updatePhysicalCardState({
    bool? isCardLinked,
    String? cardColor,
    String? cardSerial,
    String? cardNumber,
    bool? cardFrozen,
    bool? cardAtmEnabled,
    bool? cardPosNfcEnabled,
    int? cardOnlineLimitK,
  }) {
    final nextState = state.copyWith(
      isCardLinked: isCardLinked,
      cardColor: cardColor,
      cardSerial: cardSerial,
      cardNumber: cardNumber,
      cardFrozen: cardFrozen,
      cardAtmEnabled: cardAtmEnabled,
      cardPosNfcEnabled: cardPosNfcEnabled,
      cardOnlineLimitK: cardOnlineLimitK,
    );
    state = nextState;
    _persistSnapshot(nextState);
  }

  void addBeneficiary({required String nameDari, required String phone}) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cleanPhone = phone.trim();
    final suffix = cleanPhone.replaceAll(RegExp(r'\D'), '');
    final tail = suffix.length >= 4 ? suffix.substring(suffix.length - 4) : '1000';
    final added = BeneficiaryEntity(
      id: 'ben-$nowMs',
      nameDari: nameDari.trim(),
      username: 'pioneer_$tail',
      phone: cleanPhone,
      cityDari: 'افغانستان',
      isPBankMember: true,
      interactionScore: 200,
      lastInteractionAt: nowMs,
      isFavorite: true,
      isOnline: true,
      lastSeenDari: 'عضو پی‌بانک',
    );
    state = state.copyWith(beneficiaries: <BeneficiaryEntity>[added, ...state.beneficiaries]);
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
