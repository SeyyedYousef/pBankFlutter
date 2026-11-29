import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';

/// Immutable Riverpod 3 state powering Home balance, transactions, 10s Universal Undo ticks, and Rewards.
class PBankWalletState {
  const PBankWalletState({
    required this.wallet,
    required this.transactions,
    required this.rewards,
  });

  final WalletAccountEntity wallet;
  final List<TransactionRecordEntity> transactions;
  final RewardsSnapshotEntity rewards;

  PBankWalletState copyWith({
    WalletAccountEntity? wallet,
    List<TransactionRecordEntity>? transactions,
    RewardsSnapshotEntity? rewards,
  }) {
    return PBankWalletState(
      wallet: wallet ?? this.wallet,
      transactions: transactions ?? this.transactions,
      rewards: rewards ?? this.rewards,
    );
  }
}

class PBankWalletController extends Notifier<PBankWalletState> {
  Timer? _undoTicker;

  @override
  PBankWalletState build() {
    ref.onDispose(() => _undoTicker?.cancel());
    return PBankWalletState(
      wallet: const WalletAccountEntity(
        accountId: '0195f1b2-7b4c-7000-8000-000000000001',
        fullNameDari: 'احمد فواد صافی',
        pbankAlias: '@ahmad.kabul',
        afghanIban: 'AF48PBK000010000000048291032',
        balanceAfn: 48750,
        kycTier: DabKycTierEntity.tier3Platinum,
        isPremium: true,
      ),
      transactions: <TransactionRecordEntity>[
        TransactionRecordEntity(
          id: 'tx-1001',
          counterpartyName: 'مریم اکبری',
          counterpartyAlias: '@maryam.h',
          amountAfn: 2500,
          isInbound: false,
          status: TransferPhaseStatus.posted,
          isSeenByRecipient: true,
          isVerifiedRecipient: true,
          solarDateLabel: AfghanDariFormatters.formatAfghanSolarDate(
            day: 7,
            monthIndex1Based: 9,
            year: 1405,
          ),
        ),
        TransactionRecordEntity(
          id: 'tx-1002',
          counterpartyName: 'برشنا کابل',
          counterpartyAlias: '@dabs.kabul',
          amountAfn: 1850,
          isInbound: false,
          status: TransferPhaseStatus.posted,
          isSeenByRecipient: true,
          isVerifiedRecipient: true,
          solarDateLabel: AfghanDariFormatters.formatAfghanSolarDate(
            day: 5,
            monthIndex1Based: 9,
            year: 1405,
          ),
        ),
      ],
      rewards: const RewardsSnapshotEntity(
        tierNameDari: 'پلاتینیوم',
        cashbackPercentLabel: '۳.۱۴٪',
        claimableVaultAfn: 42,
        season1ClaimedAfn: 110,
        season1CapAfn: 164,
        streakDays: 7,
        streakShields: 2,
        p2pDone: 3,
        billsDone: 1,
        activeDaysDone: 4,
      ),
    );
  }

  /// Initiates a P2P transfer with a live 10-second Universal Undo countdown timer.
  void submitTransferWithUndo(int amountAfn) {
    final txId = 'tx-${DateTime.now().millisecondsSinceEpoch}';
    final updatedWallet = WalletAccountEntity(
      accountId: state.wallet.accountId,
      fullNameDari: state.wallet.fullNameDari,
      pbankAlias: state.wallet.pbankAlias,
      afghanIban: state.wallet.afghanIban,
      balanceAfn: state.wallet.balanceAfn - amountAfn,
      kycTier: state.wallet.kycTier,
      isPremium: state.wallet.isPremium,
    );
    final newTx = TransactionRecordEntity(
      id: txId,
      counterpartyName: 'گیرنده پی‌بانک',
      counterpartyAlias: '@pioneer',
      amountAfn: amountAfn,
      isInbound: false,
      status: TransferPhaseStatus.pendingUndoWindow,
      isSeenByRecipient: false,
      isVerifiedRecipient: true,
      solarDateLabel: 'همین لحظه',
      undoRemainingSeconds: 10,
    );

    state = state.copyWith(
      wallet: updatedWallet,
      transactions: <TransactionRecordEntity>[newTx, ...state.transactions],
    );
    _ensureUndoTickerRunning();
  }

  void undoTransfer(String txId) {
    final idx = state.transactions.indexWhere((TransactionRecordEntity t) => t.id == txId);
    if (idx < 0) return;
    final target = state.transactions[idx];
    if (target.status != TransferPhaseStatus.pendingUndoWindow) return;

    final nextList = List<TransactionRecordEntity>.from(state.transactions)..removeAt(idx);
    state = state.copyWith(
      wallet: WalletAccountEntity(
        accountId: state.wallet.accountId,
        fullNameDari: state.wallet.fullNameDari,
        pbankAlias: state.wallet.pbankAlias,
        afghanIban: state.wallet.afghanIban,
        balanceAfn: state.wallet.balanceAfn + target.amountAfn,
        kycTier: state.wallet.kycTier,
        isPremium: state.wallet.isPremium,
      ),
      transactions: nextList,
    );
  }

  void claimRewardsVault() {
    final claimable = state.rewards.claimableVaultAfn;
    if (claimable <= 0) return;
    state = state.copyWith(
      wallet: WalletAccountEntity(
        accountId: state.wallet.accountId,
        fullNameDari: state.wallet.fullNameDari,
        pbankAlias: state.wallet.pbankAlias,
        afghanIban: state.wallet.afghanIban,
        balanceAfn: state.wallet.balanceAfn + claimable,
        kycTier: state.wallet.kycTier,
        isPremium: state.wallet.isPremium,
      ),
      rewards: RewardsSnapshotEntity(
        tierNameDari: state.rewards.tierNameDari,
        cashbackPercentLabel: state.rewards.cashbackPercentLabel,
        claimableVaultAfn: 0,
        season1ClaimedAfn: state.rewards.season1ClaimedAfn + claimable,
        season1CapAfn: state.rewards.season1CapAfn,
        streakDays: state.rewards.streakDays,
        streakShields: state.rewards.streakShields,
        p2pDone: state.rewards.p2pDone,
        billsDone: state.rewards.billsDone,
        activeDaysDone: state.rewards.activeDaysDone,
      ),
    );
  }

  void _ensureUndoTickerRunning() {
    _undoTicker?.cancel();
    _undoTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      var anyPending = false;
      final ticked = state.transactions.map((TransactionRecordEntity tx) {
        if (tx.status != TransferPhaseStatus.pendingUndoWindow) return tx;
        final nextSecs = tx.undoRemainingSeconds - 1;
        if (nextSecs <= 0) {
          return TransactionRecordEntity(
            id: tx.id,
            counterpartyName: tx.counterpartyName,
            counterpartyAlias: tx.counterpartyAlias,
            amountAfn: tx.amountAfn,
            isInbound: tx.isInbound,
            status: TransferPhaseStatus.posted,
            isSeenByRecipient: true,
            isVerifiedRecipient: tx.isVerifiedRecipient,
            solarDateLabel: tx.solarDateLabel,
            undoRemainingSeconds: 0,
          );
        }
        anyPending = true;
        return TransactionRecordEntity(
          id: tx.id,
          counterpartyName: tx.counterpartyName,
          counterpartyAlias: tx.counterpartyAlias,
          amountAfn: tx.amountAfn,
          isInbound: tx.isInbound,
          status: TransferPhaseStatus.pendingUndoWindow,
          isSeenByRecipient: tx.isSeenByRecipient,
          isVerifiedRecipient: tx.isVerifiedRecipient,
          solarDateLabel: tx.solarDateLabel,
          undoRemainingSeconds: nextSecs,
        );
      }).toList();

      state = state.copyWith(transactions: ticked);
      if (!anyPending) {
        _undoTicker?.cancel();
        _undoTicker = null;
      }
    });
  }
}

final NotifierProvider<PBankWalletController, PBankWalletState> pbankWalletProvider =
    NotifierProvider<PBankWalletController, PBankWalletState>(PBankWalletController.new);
