import React, { useEffect, useState } from 'react';
import {
  Check,
  Copy,
  Home,
  LayoutGrid,
  Lock,
  MessageCircle,
  PhoneCall,
  Send,
  Trophy,
  User,
  X,
} from 'lucide-react';
import {
  type Beneficiary,
  type KycLevel,
  type TransactionRecord,
} from './utils/pbankLogic';
import { INITIAL_BENEFICIARIES, INITIAL_TRANSACTIONS } from './data/seedData';
import { triggerHaptic } from './utils/haptics';
import {
  OnboardingFlow,
  type RegisteredUser,
} from './components/OnboardingFlow';
import { HomeTab } from './components/HomeTab';
import { ServicesTab } from './components/ServicesTab';
import { HistoryTab } from './components/HistoryTab';
import { MissionsTab } from './components/MissionsTab';
import { ProfileTab } from './components/ProfileTab';
import { SendModal } from './components/SendModal';
import { ReceiveModal } from './components/ReceiveModal';
import { KycVerificationFlow } from './components/kyc/KycVerificationFlow';
import {
  SupportHeadsetIconSvg,
  TelegramVerifiedBadgeSvg,
  UserAvatarRender,
} from './components/BespokeIcons';
import { OfflineIndicator } from './components/PWAInstallManager';
import {
  applyTransferUndo,
  INITIAL_PREMIUM_STATE,
  type PremiumState,
} from './utils/premiumUtils';
import { PremiumAvatarAura } from './components/PremiumAvatarAura';
import { TelegramPremiumSheet } from './components/TelegramPremiumSheet';
import { SplashScreen } from './components/SplashScreen';
import { SecurityLockOverlay } from './components/SecurityLockOverlay';

type ActiveTab = 'home' | 'services' | 'missions' | 'profile' | 'history';
export type ThemeMode = 'light' | 'dark' | 'amoled';

export default function App() {
  const [themeMode, setThemeMode] = useState<ThemeMode>(() => {
    if (typeof window !== 'undefined') {
      const params = new URLSearchParams(window.location.search);
      const urlTheme = params.get('theme');
      if (urlTheme === 'light' || urlTheme === 'dark' || urlTheme === 'amoled') {
        return urlTheme;
      }
      if (
        typeof window.matchMedia === 'function' &&
        window.matchMedia('(prefers-color-scheme: dark)').matches
      ) {
        return 'dark';
      }
    }
    return 'light';
  });
  const isDark = themeMode !== 'light';
  const [showSplash, setShowSplash] = useState<boolean>(() => {
    if (typeof window !== 'undefined') {
      const params = new URLSearchParams(window.location.search);
      if (params.get('splash') === '1' || params.get('splash') === 'hold') {
        return true;
      }
      if (params.get('autostart') === '1') return false;
    }
    return true;
  });
  const [isAppLocked, setIsAppLocked] = useState<boolean>(() => {
    if (typeof window !== 'undefined') {
      const params = new URLSearchParams(window.location.search);
      return params.get('locked') === '1';
    }
    return false;
  });
  const [isAuthenticated, setIsAuthenticated] = useState<boolean>(() => {
    if (typeof window !== 'undefined') {
      const params = new URLSearchParams(window.location.search);
      return params.get('autostart') === '1';
    }
    return false;
  });

  const [currentUser, setCurrentUser] = useState<RegisteredUser>(() => {
    if (typeof window !== 'undefined') {
      const params = new URLSearchParams(window.location.search);
      if (params.get('verified') === '1') {
        return {
          name: 'یوسف معتمدی',
          firstName: 'یوسف',
          lastName: 'معتمدی',
          birthDateFa: '۲۴ ثور ۱۳۷۶ (14 May 1997)',
          tazkiraNumber: '1400-0402-98124',
          kycTier: 2,
          kycStatus: 'verified',
          kycRejectionReasonFa: null,
          kycRejectionTarget: null,
          username: 'yousef_af',
          verifiedFullName: 'یوسف معتمدی',
          isKycVerified: true,
          phone: '0799 123 456',
          iban: 'AF93 0012 0000 4821 9040',
          avatarId: 'violet-crown',
          fingerprintEnabled: true,
        };
      }
    }
    // Default after phone login (before e-Tazkira KYC):
    // Short random handle `user1243`, receive & profile photo only, send locked until e-Tazkira scan
    return {
      name: 'user1243',
      firstName: 'user1243',
      lastName: '',
      birthDateFa: 'ثبت‌نشده (نیازمند احراز هویت)',
      tazkiraNumber: '1400-0402-98124',
      kycTier: 1,
      kycStatus: 'unverified',
      kycRejectionReasonFa: null,
      kycRejectionTarget: null,
      username: 'user1243',
      verifiedFullName: 'یوسف معتمدی',
      isKycVerified: false,
      phone: '0799 123 456',
      iban: 'AF93 0012 0000 4821 9040',
      avatarId: 'violet-crown',
      fingerprintEnabled: true,
    };
  });

  const [activeTab, setActiveTab] = useState<ActiveTab>('home');
  const [isProfileSubView, setIsProfileSubView] = useState<boolean>(false);
  const [isServicesSubView, setIsServicesSubView] = useState<boolean>(false);
  const [isMissionsGuideOpen, setIsMissionsGuideOpen] = useState<boolean>(false);
  const [balanceAFN, setBalanceAFN] = useState<number>(8656);

  const [hideBalance, setHideBalance] = useState<boolean>(false);
  const kycLevel: KycLevel = currentUser.isKycVerified ? 2 : 1;
  const [transactions, setTransactions] =
    useState<TransactionRecord[]>(INITIAL_TRANSACTIONS);
  const [beneficiaries, setBeneficiaries] =
    useState<Beneficiary[]>(INITIAL_BENEFICIARIES);

  // Modals & PBank Premium State
  const [premiumState, setPremiumState] = useState<PremiumState>(
    INITIAL_PREMIUM_STATE
  );
  const [isPremiumSheetOpen, setIsPremiumSheetOpen] = useState<boolean>(false);
  const [undoableTxId, setUndoableTxId] = useState<string | null>(null);
  const [undoSecondsLeft, setUndoSecondsLeft] = useState<number>(0);
  const [isSendOpen, setIsSendOpen] = useState<boolean>(false);
  const [preselectedRecipient, setPreselectedRecipient] =
    useState<Beneficiary | null>(null);
  const [isReceiveOpen, setIsReceiveOpen] = useState<boolean>(false);
  const [receiveModalMode, setReceiveModalMode] = useState<'qr' | 'scanner'>('qr');
  const [isSupportOpen, setIsSupportOpen] = useState<boolean>(false);
  const [supportView, setSupportView] = useState<'menu' | 'chat'>('menu');
  const [supportDraft, setSupportDraft] = useState<string>('');
  const [supportMessages, setSupportMessages] = useState<
    { id: string; sender: 'agent' | 'user'; text: string; time: string }[]
  >([
    {
      id: 'sup-1',
      sender: 'agent',
      text: 'سلام! کارشناسان پشتیبانی ۲۴ ساعته پی‌بانک در خدمت شما هستند. چطور می‌توانیم کمکتان کنیم؟',
      time: 'همین الان',
    },
  ]);
  const [copiedHotline, setCopiedHotline] = useState<boolean>(false);
  const [selectedHistoryTx, setSelectedHistoryTx] =
    useState<TransactionRecord | null>(null);

  // Full 8-Stage KYC Verification Flow state
  const [isKycFlowOpen, setIsKycFlowOpen] = useState<boolean>(false);
  const [kycFlowSessionId, setKycFlowSessionId] = useState<number>(1);
  const [kycFlowReason, setKycFlowReason] = useState<'send_blocked' | 'manual'>('manual');

  const resolvedKycStatus =
    currentUser.kycStatus ?? (currentUser.isKycVerified ? 'verified' : 'unverified');

  const handleRequestSend = (recipient?: Beneficiary) => {
    if (!currentUser.isKycVerified) {
      setPreselectedRecipient(recipient || null);
      setKycFlowReason('send_blocked');
      setKycFlowSessionId((s) => s + 1);
      setIsKycFlowOpen(true);
      return;
    }
    setPreselectedRecipient(recipient || null);
    setIsSendOpen(true);
  };

  const handleOpenManualTazkiraVerify = () => {
    setKycFlowReason('manual');
    setKycFlowSessionId((s) => s + 1);
    setIsKycFlowOpen(true);
  };

  const handleSendSupportMessage = (customText?: string) => {
    const text = (customText ?? supportDraft).trim();
    if (!text) return;
    const nowId = Date.now();
    setSupportMessages((prev) => [
      ...prev,
      { id: `u-${nowId}`, sender: 'user', text, time: 'همین الان' },
      {
        id: `a-${nowId + 1}`,
        sender: 'agent',
        text: 'پیام شما با کد پیگیری PB-SUP ثبت شد. کارشناس مالی پی‌بانک تا لحظاتی دیگر پاسخ شما را ارسال می‌کند.',
        time: 'همین الان',
      },
    ]);
    setSupportDraft('');
  };

  // Smart TikTok/Instagram Ranking: Moves the interacted/selected person to #1 (rightmost next to خرید پریمیوم)
  const handleBoostBeneficiaryToFirst = (beneficiaryId: string) => {
    const now = Date.now();
    setBeneficiaries((prev) =>
      prev.map((b) =>
        b.id === beneficiaryId
          ? {
              ...b,
              isFavorite: true,
              interactionScore: (b.interactionScore || 10) + 15,
              lastInteractionAt: now,
            }
          : b
      )
    );
  };

  const handleAddBeneficiary = (name: string, phone: string) => {
    const now = Date.now();
    const newPerson: Beneficiary = {
      id: `ben-${now}`,
      name: name.trim(),
      phone: phone.trim(),
      city: 'کابل',
      tag: 'friend',
      avatarColor: '#215928',
      isFavorite: true,
      isPBankMember: true,
      interactionScore: 200,
      lastInteractionAt: now,
    };
    setBeneficiaries((prev) => [newPerson, ...prev]);
  };

  useEffect(() => {
    const root = document.documentElement;
    if (themeMode === 'light') {
      root.classList.remove('dark', 'amoled');
    } else if (themeMode === 'dark') {
      root.classList.add('dark');
      root.classList.remove('amoled');
    } else {
      root.classList.add('dark', 'amoled');
    }
  }, [themeMode]);

  useEffect(() => {
    if (activeTab !== 'profile') setIsProfileSubView(false);
    if (activeTab !== 'services') setIsServicesSubView(false);
    if (activeTab !== 'missions') setIsMissionsGuideOpen(false);
  }, [activeTab]);

  const hideBottomNav =
    activeTab === 'history' ||
    (activeTab === 'profile' && isProfileSubView) ||
    (activeTab === 'services' && isServicesSubView) ||
    (activeTab === 'missions' && isMissionsGuideOpen);

  const monthlySpent = transactions
    .filter((tx) => tx.direction === 'out')
    .reduce((sum, tx) => sum + tx.amount + tx.fee, 0);

  // Enterprise Offline Mutation Outbox Queue (FIFO sync when connection resumes)
  const syncLedgerMutationToBackend = async (payload: {
    txId: string;
    referenceId: string;
    direction: 'in' | 'out';
    amountAfn: number;
    feeAfn: number;
    counterpartyName: string;
    shariaContract: string;
  }) => {
    try {
      const res = await fetch('/api/v1/ledger/mutation', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      if (!res.ok) throw new Error('network_sync_deferred');
    } catch {
      try {
        const raw = window.localStorage.getItem('pbank_offline_outbox_v1');
        const list = raw ? JSON.parse(raw) : [];
        list.push(payload);
        window.localStorage.setItem(
          'pbank_offline_outbox_v1',
          JSON.stringify(list.slice(-30))
        );
      } catch {
        // Ignore storage quota exceptions
      }
    }
  };

  useEffect(() => {
    const flushOutbox = async () => {
      try {
        const raw = window.localStorage.getItem('pbank_offline_outbox_v1');
        if (!raw) return;
        const list = JSON.parse(raw);
        if (!Array.isArray(list) || list.length === 0) return;
        window.localStorage.removeItem('pbank_offline_outbox_v1');
        for (const item of list) {
          await syncLedgerMutationToBackend(item);
        }
      } catch {
        // Ignore parse errors
      }
    };
    window.addEventListener('online', flushOutbox);
    flushOutbox();
    return () => window.removeEventListener('online', flushOutbox);
  }, []);

  // Deep-Link Payment Request Parser (?pay_to=@alias or phone)
  useEffect(() => {
    if (!isAuthenticated || showSplash) return;
    const params = new URLSearchParams(window.location.search);
    const payTo = params.get('pay_to');
    if (!payTo) return;
    const normalized = payTo.trim().replace(/^@/, '');
    const matched =
      beneficiaries.find(
        (b) =>
          b.name.includes(normalized) ||
          b.phone.replace(/\s+/g, '').includes(normalized)
      ) || beneficiaries[0];
    if (matched && currentUser.isKycVerified) {
      setPreselectedRecipient(matched);
      setIsSendOpen(true);
    }
  }, [isAuthenticated, showSplash, currentUser.isKycVerified, beneficiaries]);

  const handleAppendTransaction = (
    txInput: Omit<
      TransactionRecord,
      'id' | 'referenceId' | 'tbTransferId' | 'timestampMs'
    >
  ) => {
    if (txInput.direction === 'out' && !currentUser.isKycVerified) {
      setKycFlowReason('send_blocked');
      setKycFlowSessionId((s) => s + 1);
      setIsKycFlowOpen(true);
      return;
    }

    const now = Date.now();
    const newTx: TransactionRecord = {
      ...txInput,
      id: `tx-${now}`,
      referenceId: `PB-${Math.floor(100000 + Math.random() * 900000)}`,
      tbTransferId: `${now}`,
      timestampMs: now,
    };

    setTransactions((prev) => [newTx, ...prev]);
    if (txInput.direction === 'out') {
      setBalanceAFN((prev) => Math.max(0, prev - (txInput.amount + txInput.fee)));
      setUndoableTxId(newTx.id);
      setUndoSecondsLeft(10);
    } else {
      setBalanceAFN((prev) => prev + txInput.amount);
    }

    void syncLedgerMutationToBackend({
      txId: newTx.id,
      referenceId: newTx.referenceId,
      direction: newTx.direction,
      amountAfn: newTx.amount,
      feeAfn: newTx.fee,
      counterpartyName: newTx.counterpartyName,
      shariaContract: newTx.shariaContract,
    });
  };

  useEffect(() => {
    if (!undoableTxId || undoSecondsLeft <= 0) return;
    const timer = window.setTimeout(() => {
      setUndoSecondsLeft((prev) => {
        const next = Math.max(0, prev - 1);
        if (next === 0) {
          setUndoableTxId(null);
        }
        return next;
      });
    }, 1000);
    return () => window.clearTimeout(timer);
  }, [undoableTxId, undoSecondsLeft]);

  const handleUndoLastTransfer = () => {
    const targetTx =
      (undoableTxId && transactions.find((t) => t.id === undoableTxId)) ||
      transactions.find((t) => t.direction === 'out') ||
      null;
    if (!targetTx) return;
    const res = applyTransferUndo(
      transactions,
      balanceAFN,
      monthlySpent,
      targetTx.id
    );
    if (res.undone) {
      setTransactions(res.nextTransactions);
      setBalanceAFN(res.nextBalanceAFN);
      setUndoableTxId(null);
      setUndoSecondsLeft(0);
      void fetch('/api/v1/ledger/undo', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          txId: targetTx.id,
          referenceId: targetTx.referenceId,
          amountAfn: targetTx.amount,
          feeAfn: targetTx.fee,
          counterpartyName: targetTx.counterpartyName,
        }),
      }).catch(() => {});
    }
  };

  const activeUndoableTx =
    undoableTxId && undoSecondsLeft > 0
      ? transactions.find((t) => t.id === undoableTxId) || null
      : null;

  if (showSplash) {
    return (
      <SplashScreen
        themeMode={themeMode}
        onFinished={() => setShowSplash(false)}
      />
    );
  }

  if (!isAuthenticated) {
    return (
      <OnboardingFlow
        isDark={isDark}
        onToggleTheme={() =>
          setThemeMode((prev) => (prev === 'light' ? 'dark' : 'light'))
        }
        onComplete={(user, referralBonusAFN) => {
          setCurrentUser(user);
          if (referralBonusAFN && referralBonusAFN > 0) {
            handleAppendTransaction({
              type: 'deposit',
              direction: 'in',
              amount: referralBonusAFN,
              fee: 0,
              counterpartyName: 'هدیه کد معرف پی‌بانک',
              shariaContract: 'Wadiah',
              shariaLabelFa: 'جایزه افتتاح حساب',
              status: 'completed',
              description: `پاداش دوطرفه کد معرف (${user.referralCodeUsed || 'PBANK'})`,
              createdAt: 'همین الان',
              amlScore: 1,
            });
          }
          setIsAuthenticated(true);
        }}
      />
    );
  }

  // Before KYC verification: display the short default handle (e.g., user1243).
  // After KYC verification: display the official verified name ('یوسف معتمدی').
  const headerDisplayName = currentUser.isKycVerified
    ? currentUser.verifiedFullName || 'یوسف معتمدی'
    : currentUser.name || 'user1243';

  return (
    <div className="min-h-[100dvh] w-full bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2] flex justify-center transition-colors">
      <OfflineIndicator />
      <div className="w-full max-w-[420px] min-h-[100dvh] flex flex-col bg-[#F4F5F3] dark:bg-[#0B0D0C] relative overflow-hidden transition-colors">
        {/* Top Bar: Shown ONLY on the Home tab (`activeTab === 'home'`) */}
        {activeTab === 'home' && (
          <header className="px-5 pt-5 pb-2 flex items-center justify-between relative z-10">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('selection');
                setActiveTab('profile');
              }}
              className="flex items-center gap-3 text-right focus:outline-none group"
            >
              <PremiumAvatarAura
                isPremium={premiumState.isActive}
                auraColorId={premiumState.auraColorId}
                size="md"
                showCornerBlueTick={premiumState.isActive}
                isOnline={true}
                showOnlineDot={premiumState.isActive}
              >
                <UserAvatarRender
                  avatarId={currentUser.avatarId}
                  customAvatarUrl={currentUser.customAvatarUrl}
                  fallbackName={headerDisplayName}
                  sizeClass="w-11 h-11"
                />
              </PremiumAvatarAura>
              <div className="text-right">
                <div className="flex items-center gap-1.5 text-[16px] font-black text-[#111512] dark:text-[#F3F5F2] tracking-tight leading-snug">
                  <span
                    dir={currentUser.isKycVerified ? 'rtl' : 'ltr'}
                    className={currentUser.isKycVerified ? '' : 'font-mono-tabular'}
                  >
                    {headerDisplayName}
                  </span>
                  {(currentUser.isKycVerified || premiumState.isActive) && (
                    <TelegramVerifiedBadgeSvg className="w-4 h-4 shrink-0" />
                  )}
                </div>
                <div className="text-[13px] font-semibold text-[#505A53] dark:text-[#9EA9A1]">
                  <span>
                    {premiumState.isActive
                      ? 'پیشگام پریمیوم · خوش آمدید'
                      : 'سلام، خوش آمدید'}
                  </span>
                </div>
              </div>
            </button>

            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('light');
                  setIsAppLocked(true);
                }}
                aria-label="قفل امنیتی پی‌بانک"
                title="قفل امنیتی و صفحه آغازین"
                data-testid="header-security-lock-btn"
                className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:scale-95 border border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] transition-all"
              >
                <Lock className="w-4 h-4" />
              </button>
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('light');
                  setSupportView('menu');
                  setIsSupportOpen(true);
                }}
                aria-label="پشتیبانی آنلاین"
                title="پشتیبانی آنلاین"
                className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:scale-95 border border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] transition-all"
              >
                <SupportHeadsetIconSvg className="w-5 h-5" />
              </button>
            </div>
          </header>
        )}

        {/* Main Mobile Viewport Content (no z-index stacking trap so child sheets sit cleanly above bottom nav) */}
        <main className="flex-1 flex flex-col px-5 pt-1">
          {activeTab === 'home' && (
            <HomeTab
              balanceAFN={balanceAFN}
              hideBalance={hideBalance}
              onToggleHideBalance={() => setHideBalance((h) => !h)}
              beneficiaries={beneficiaries}
              transactions={transactions}
              userIban={currentUser.iban}
              isKycVerified={currentUser.isKycVerified}
              userHandle={currentUser.name || 'user1243'}
              userPhone={currentUser.phone}
              premiumState={premiumState}
              onOpenPremiumSheet={() => setIsPremiumSheetOpen(true)}
              undoableTx={activeUndoableTx}
              undoSecondsLeft={undoSecondsLeft}
              onUndoTransfer={handleUndoLastTransfer}
              onOpenKycModal={handleOpenManualTazkiraVerify}
              onOpenSend={(recipient) => handleRequestSend(recipient)}
              onBoostBeneficiaryToFirst={handleBoostBeneficiaryToFirst}
              onOpenReceive={() => {
                setReceiveModalMode('qr');
                setIsReceiveOpen(true);
              }}
              onOpenScanner={() => {
                setReceiveModalMode('scanner');
                setIsReceiveOpen(true);
              }}
              onSelectTransaction={(tx) => {
                setSelectedHistoryTx(tx);
                setActiveTab('history');
              }}
              onNavigateToHistory={() => setActiveTab('history')}
            />
          )}

          {activeTab === 'history' && (
            <div className="pb-8">
              <HistoryTab
                transactions={transactions}
                beneficiaries={beneficiaries}
                premiumState={premiumState}
                selectedTx={selectedHistoryTx}
                onSelectTx={setSelectedHistoryTx}
                onBackToHome={() => setActiveTab('home')}
              />
            </div>
          )}

          {activeTab === 'services' && (
            <div className={isServicesSubView ? 'pb-8' : 'pb-24'}>
              <ServicesTab
                balance={balanceAFN}
                kycLevel={kycLevel}
                monthlySpent={monthlySpent}
                userPhone={currentUser.phone}
                onExecuteServiceTx={handleAppendTransaction}
                onOpenReceiveQr={() => {
                  setReceiveModalMode('qr');
                  setIsReceiveOpen(true);
                }}
                onSubViewChange={setIsServicesSubView}
              />
            </div>
          )}

          {activeTab === 'missions' && (
            <div className={isMissionsGuideOpen ? 'pb-8' : 'pb-24'}>
              <MissionsTab
                username={currentUser.username || 'user1243'}
                isKycVerified={currentUser.isKycVerified}
                isGuideOpen={isMissionsGuideOpen}
                onToggleGuide={setIsMissionsGuideOpen}
                onClaimReward={(amountAFN, titleFa) => {
                  handleAppendTransaction({
                    type: 'deposit',
                    direction: 'in',
                    amount: amountAFN,
                    fee: 0,
                    counterpartyName: titleFa,
                    shariaContract: 'Wadiah',
                    shariaLabelFa: 'پاداش ماموریت',
                    status: 'completed',
                    description: 'افزودن فوری پاداش ماموریت پی‌بانک',
                    createdAt: 'همین الان',
                    amlScore: 1,
                  });
                }}
                onNavigateToServices={() => setActiveTab('services')}
                onNavigateToProfile={() => setActiveTab('profile')}
                onOpenKycFlow={handleOpenManualTazkiraVerify}
                onOpenSend={() => handleRequestSend()}
                onOpenScanner={() => {
                  setReceiveModalMode('scanner');
                  setIsReceiveOpen(true);
                }}
              />
            </div>
          )}

          {activeTab === 'profile' && (
            <div className={isProfileSubView ? 'flex-1 flex flex-col' : 'flex-1 flex flex-col pb-28'}>
              <ProfileTab
                user={currentUser}
                onUpdateUser={(patch) =>
                  setCurrentUser((prev) => ({ ...prev, ...patch }))
                }
                isDark={isDark}
                themeMode={themeMode}
                onChangeThemeMode={setThemeMode}
                onToggleTheme={() =>
                  setThemeMode((prev) => (prev === 'light' ? 'dark' : 'light'))
                }
                onLogoutToOnboarding={() => setIsAuthenticated(false)}
                onOpenQr={() => {
                  setReceiveModalMode('qr');
                  setIsReceiveOpen(true);
                }}
                onOpenSupport={() => setIsSupportOpen(true)}
                onOpenKycFlow={handleOpenManualTazkiraVerify}
                onSubViewChange={setIsProfileSubView}
                hideBalance={hideBalance}
                onToggleHideBalance={() => setHideBalance((v) => !v)}
                premiumState={premiumState}
                onOpenPremiumSheet={() => setIsPremiumSheetOpen(true)}
              />
            </div>
          )}
        </main>

        {/* Bottom Navigation Bar: ۱. خانه | ۲. خدمات | ۳. پاداش‌ها | ۴. حساب من — Hidden inside sub-views */}
        {!hideBottomNav && (
          <nav
            aria-label="ناوبری پایین موبایل"
            className="fixed bottom-0 left-1/2 -translate-x-1/2 w-full max-w-[420px] z-40 pt-2 pb-[max(0.6rem,env(safe-area-inset-bottom))] bg-white/95 dark:bg-[#141816]/95 backdrop-blur-xl border-t border-[#DCE0DA] dark:border-[#272F2A] transition-colors"
          >
            <div className="grid grid-cols-4 items-center px-2">
              {(
                [
                  { id: 'home', label: 'خانه', icon: Home },
                  { id: 'services', label: 'خدمات', icon: LayoutGrid },
                  { id: 'missions', label: 'پاداش‌ها', icon: Trophy },
                  { id: 'profile', label: 'حساب من', icon: User },
                ] as const
              ).map((tab) => {
                const Icon = tab.icon;
                const isActive = activeTab === tab.id;
                return (
                  <button
                    key={tab.id}
                    type="button"
                    onClick={() => {
                      triggerHaptic('selection');
                      setActiveTab(tab.id);
                    }}
                    className={`min-h-[48px] relative flex flex-col items-center justify-center gap-1 transition-colors ${
                      isActive
                        ? 'text-[#215928] dark:text-[#A8E66B] font-black'
                        : 'text-[#66716A] dark:text-[#7A867E] font-semibold'
                    }`}
                  >
                    {isActive && (
                      <span
                        aria-hidden="true"
                        className="absolute -top-2 w-8 h-[3px] rounded-full bg-[#215928] dark:bg-[#A8E66B]"
                      />
                    )}
                    <Icon
                      className="w-[22px] h-[22px]"
                      strokeWidth={isActive ? 2.3 : 1.8}
                    />
                    <span className="text-[12px] tracking-tight whitespace-nowrap">
                      {tab.label}
                    </span>
                  </button>
                );
              })}
            </div>
            <div className="w-32 h-1 rounded-full bg-[#111512]/15 dark:bg-white/20 mx-auto mt-1.5" />
          </nav>
        )}
      </div>

      {/* In-App Biometric & PIN Security Lock Overlay */}
      {isAppLocked && (
        <SecurityLockOverlay
          userName={headerDisplayName}
          onUnlock={() => setIsAppLocked(false)}
          onReplaySplash={() => {
            setIsAppLocked(false);
            setShowSplash(true);
          }}
        />
      )}

      {/* Modals */}
      <TelegramPremiumSheet
        isOpen={isPremiumSheetOpen}
        onClose={() => setIsPremiumSheetOpen(false)}
        premiumState={premiumState}
        onUpdatePremiumState={(patch) =>
          setPremiumState((prev) => ({ ...prev, ...patch }))
        }
        onActivatePlan={(planId, priceAFN, titleFa) => {
          setPremiumState((prev) => ({
            ...prev,
            isActive: true,
            activePlanId: planId,
            activatedAtFa: 'همین الان',
          }));
          const now = Date.now();
          const newTx: TransactionRecord = {
            id: `tx-prem-${now}`,
            referenceId: `PB-${Math.floor(100000 + Math.random() * 900000)}`,
            tbTransferId: `${now}`,
            timestampMs: now,
            type: 'merchant_payment',
            direction: 'out',
            amount: priceAFN,
            fee: 0,
            counterpartyName: titleFa,
            shariaContract: 'Wakalah',
            shariaLabelFa: 'اشتراک پریمیوم',
            status: 'completed',
            description: 'فعال‌سازی تیک آبی، هاله نورانی و امکانات ویژه پیشگامان',
            createdAt: 'همین الان',
            amlScore: 1,
          };
          setTransactions((prev) => [newTx, ...prev]);
          setBalanceAFN((prev) => Math.max(0, prev - priceAFN));
          void syncLedgerMutationToBackend({
            txId: newTx.id,
            referenceId: newTx.referenceId,
            direction: 'out',
            amountAfn: priceAFN,
            feeAfn: 0,
            counterpartyName: titleFa,
            shariaContract: 'Wakalah',
          });
        }}
        onGiftPremiumToContact={(contact, priceAFN) => {
          setPremiumState((prev) => ({
            ...prev,
            premiumContactIds: prev.premiumContactIds.includes(contact.id)
              ? prev.premiumContactIds
              : [...prev.premiumContactIds, contact.id],
          }));
          const now = Date.now();
          const giftTx: TransactionRecord = {
            id: `tx-gift-${now}`,
            referenceId: `PB-${Math.floor(100000 + Math.random() * 900000)}`,
            tbTransferId: `${now}`,
            timestampMs: now,
            type: 'merchant_payment',
            direction: 'out',
            amount: priceAFN,
            fee: 0,
            counterpartyName: `هدیه پریمیوم به ${contact.name}`,
            shariaContract: 'Wakalah',
            shariaLabelFa: 'هدیه اشتراک پریمیوم',
            status: 'completed',
            description: `فعال‌سازی تیک آبی و هاله نورانی برای ${contact.name}`,
            createdAt: 'همین الان',
            amlScore: 1,
          };
          setTransactions((prev) => [giftTx, ...prev]);
          setBalanceAFN((prev) => Math.max(0, prev - priceAFN));
          void syncLedgerMutationToBackend({
            txId: giftTx.id,
            referenceId: giftTx.referenceId,
            direction: 'out',
            amountAfn: priceAFN,
            feeAfn: 0,
            counterpartyName: giftTx.counterpartyName,
            shariaContract: 'Wakalah',
          });
        }}
        userDisplayName={headerDisplayName}
        username={currentUser.username || 'user1243'}
        userAvatarId={currentUser.avatarId}
        userCustomAvatarUrl={currentUser.customAvatarUrl ?? undefined}
        userPhone={currentUser.phone}
        balanceAFN={balanceAFN}
        beneficiaries={beneficiaries}
      />

      <SendModal
        isOpen={isSendOpen}
        onClose={() => setIsSendOpen(false)}
        balance={balanceAFN}
        kycLevel={kycLevel}
        monthlySpent={monthlySpent}
        beneficiaries={beneficiaries}
        initialRecipient={preselectedRecipient}
        premiumState={premiumState}
        onBoostBeneficiaryToFirst={handleBoostBeneficiaryToFirst}
        onAddBeneficiary={handleAddBeneficiary}
        onUndoLastTransfer={handleUndoLastTransfer}
        onCompleteTransfer={handleAppendTransaction}
      />

      <ReceiveModal
        isOpen={isReceiveOpen}
        onClose={() => setIsReceiveOpen(false)}
        initialMode={receiveModalMode}
        userName={headerDisplayName}
        username={currentUser.username || 'user1243'}
        userPhone={currentUser.phone}
        premiumState={premiumState}
        onSimulateIncomingDeposit={(amt, label) => {
          handleAppendTransaction({
            type: 'deposit',
            direction: 'in',
            amount: amt,
            fee: 0,
            counterpartyName: label,
            shariaContract: 'Wadiah',
            shariaLabelFa: 'دریافت فوری QR',
            status: 'completed',
            description: 'افزودن مستقیم به موجودی حساب افغانی',
            createdAt: 'همین الان',
            amlScore: 4,
          });
        }}
      />

      {/* Simple KYC Verification Flow */}
      {isKycFlowOpen && (
        <KycVerificationFlow
          key={kycFlowSessionId}
          isOpen={isKycFlowOpen}
          onClose={() => setIsKycFlowOpen(false)}
          contextReason={kycFlowReason}
          initialStatus={resolvedKycStatus}
          initialRejectionReasonFa={currentUser.kycRejectionReasonFa}
          initialRejectionTarget={currentUser.kycRejectionTarget}
          initialIdentity={{
            fullNameFa: currentUser.verifiedFullName || 'یوسف معتمدی',
            documentNumber: currentUser.tazkiraNumber || '1400-0402-98124',
          }}
          onSubmitted={({ identity }) => {
            setCurrentUser((prev) => ({
              ...prev,
              isKycVerified: false,
              kycStatus: 'pending',
              kycRejectionReasonFa: null,
              kycRejectionTarget: null,
              tazkiraNumber: identity.documentNumber,
              verifiedFullName: identity.fullNameFa || prev.verifiedFullName,
            }));
          }}
          onVerified={({ identity, continueToSend }) => {
            const parts = (identity.fullNameFa || 'یوسف معتمدی').trim().split(/\s+/);
            const first = parts[0] || 'یوسف';
            const last = parts.slice(1).join(' ') || 'معتمدی';
            setCurrentUser((prev) => ({
              ...prev,
              name: identity.fullNameFa || 'یوسف معتمدی',
              firstName: first,
              lastName: last,
              verifiedFullName: identity.fullNameFa || 'یوسف معتمدی',
              birthDateFa: identity.birthDateFa || '۲۴ ثور ۱۳۷۶',
              tazkiraNumber: identity.documentNumber || '1400-0402-98124',
              isKycVerified: true,
              kycStatus: 'verified',
              kycTier: 2,
              kycRejectionReasonFa: null,
              kycRejectionTarget: null,
            }));
            if (continueToSend) {
              setIsSendOpen(true);
            }
          }}
          onRejected={({ reasonFa, target }) => {
            setCurrentUser((prev) => ({
              ...prev,
              isKycVerified: false,
              kycStatus: 'rejected',
              kycRejectionReasonFa: reasonFa,
              kycRejectionTarget: target,
            }));
          }}
        />
      )}

      {/* Thumb-Zone Interactive Support Bottom Sheet (پشتیبانی پی‌بانک) */}
      {isSupportOpen && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="پشتیبانی پی‌بانک"
          onClick={() => setIsSupportOpen(false)}
          className="fixed inset-0 z-[60] bg-[#0B0D0C]/62 backdrop-blur-[6px] flex items-end justify-center p-0 sm:p-4"
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-[420px] bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] rounded-t-[28px] sm:rounded-[28px] px-5 pt-3.5 pb-safe-bottom space-y-4 shadow-2xl"
          >
            <div className="w-10 h-1 rounded-full bg-[#111512]/15 dark:bg-white/20 mx-auto" />

            <div className="flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="w-11 h-11 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center">
                  <SupportHeadsetIconSvg className="w-5 h-5" />
                </div>
                <div>
                  <h3 className="text-[16px] font-black">پشتیبانی پی‌بانک</h3>
                  <p className="text-[13px] text-[#505A53] dark:text-[#9EA9A1]">
                    پاسخگویی ۲۴ ساعته در سراسر افغانستان
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setIsSupportOpen(false)}
                aria-label="بستن پشتیبانی"
                className="w-11 h-11 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1]"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {supportView === 'menu' ? (
              <div className="space-y-2.5">
                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('selection');
                    setSupportView('chat');
                  }}
                  className="w-full p-4 rounded-2xl bg-[#F4F5F3] dark:bg-[#1C221F] hover:bg-[#ECEEEB] dark:hover:bg-[#232A26] flex items-center justify-between text-right transition-colors"
                >
                  <div className="flex items-center gap-3">
                    <MessageCircle className="w-5 h-5 text-[#215928] dark:text-[#A8E66B]" />
                    <div>
                      <div className="text-[15px] font-extrabold">گفتگوی آنلاین با پشتیبانی</div>
                      <div className="text-[13px] text-[#505A53] dark:text-[#9EA9A1]">
                        پاسخ سریع به سوالات حساب و تراکنش‌ها
                      </div>
                    </div>
                  </div>
                  <span className="text-[13px] font-extrabold text-[#215928] dark:text-[#A8E66B]">آنلاین</span>
                </button>

                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('light');
                    if (navigator.clipboard) {
                      navigator.clipboard.writeText('1524').catch(() => {});
                    }
                    setCopiedHotline(true);
                    setTimeout(() => setCopiedHotline(false), 2000);
                  }}
                  className="w-full p-4 rounded-2xl bg-[#F4F5F3] dark:bg-[#1C221F] hover:bg-[#ECEEEB] dark:hover:bg-[#232A26] flex items-center justify-between text-right transition-colors"
                >
                  <div className="flex items-center gap-3">
                    <PhoneCall className="w-5 h-5 text-[#215928] dark:text-[#A8E66B]" />
                    <div>
                      <div className="text-[15px] font-extrabold">تماس مستقیم تلفنی</div>
                      <div className="text-[13px] text-[#505A53] dark:text-[#9EA9A1]">
                        مرکز تماس کابل: ۱۵۲۴ (برای کپی لمس کنید)
                      </div>
                    </div>
                  </div>
                  <span className="inline-flex items-center gap-1 text-[13.5px] font-mono-tabular font-bold text-[#215928] dark:text-[#A8E66B]" dir="ltr">
                    {copiedHotline ? (
                      <>
                        <Check className="w-4 h-4" />
                        <span dir="rtl">کپی شد</span>
                      </>
                    ) : (
                      <>
                        <span>1524</span>
                        <Copy className="w-3.5 h-3.5" />
                      </>
                    )}
                  </span>
                </button>

                <button
                  type="button"
                  onClick={() => setIsSupportOpen(false)}
                  className="w-full h-[52px] rounded-full pbank-btn-primary font-extrabold text-[15px] mt-1"
                >
                  بستن
                </button>
              </div>
            ) : (
              <div className="space-y-3">
                <div className="max-h-48 overflow-y-auto space-y-2 p-3 rounded-2xl bg-[#F4F5F3] dark:bg-[#1C221F]">
                  {supportMessages.map((m) => (
                    <div
                      key={m.id}
                      className={`p-3 rounded-2xl text-[13.5px] leading-relaxed max-w-[88%] ${
                        m.sender === 'user'
                          ? 'mr-auto bg-[#A3E063] text-[#0E2412] font-bold'
                          : 'ml-auto bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] border border-[#DCE0DA] dark:border-[#272F2A]'
                      }`}
                    >
                      {m.text}
                    </div>
                  ))}
                </div>

                <div className="flex flex-wrap gap-2">
                  {['پیگیری تراکنش', 'مشکل بل برشنا', 'راهنمای حساب'].map((chip) => (
                    <button
                      key={chip}
                      type="button"
                      onClick={() => {
                        triggerHaptic('light');
                        handleSendSupportMessage(chip);
                      }}
                      className="h-9 px-3.5 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[13px] font-extrabold text-[#215928] dark:text-[#A8E66B]"
                    >
                      {chip}
                    </button>
                  ))}
                </div>

                <form
                  onSubmit={(e) => {
                    e.preventDefault();
                    triggerHaptic('light');
                    handleSendSupportMessage();
                  }}
                  className="flex items-center gap-2"
                >
                  <input
                    type="text"
                    value={supportDraft}
                    onChange={(e) => setSupportDraft(e.target.value)}
                    placeholder="پیام خود را بنویسید..."
                    className="flex-1 min-w-0 h-12 px-4 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] text-[14px] font-bold text-[#111512] dark:text-[#F3F5F2] focus:outline-none focus:ring-2 focus:ring-[#215928]/30 dark:focus:ring-[#A8E66B]/30"
                  />
                  <button
                    type="submit"
                    aria-label="ارسال پیام پشتیبانی"
                    className="w-12 h-12 rounded-2xl pbank-btn-primary flex items-center justify-center shrink-0"
                  >
                    <Send className="w-5 h-5" />
                  </button>
                </form>

                <button
                  type="button"
                  onClick={() => setSupportView('menu')}
                  className="w-full h-11 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] text-[13.5px] font-extrabold text-[#505A53] dark:text-[#9EA9A1]"
                >
                  بازگشت به منوی پشتیبانی
                </button>
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
}

