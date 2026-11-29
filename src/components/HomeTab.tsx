import React, { useState } from 'react';
import {
  Check,
  CheckCheck,
  Copy,
  Crown,
  Lock,
  RotateCcw,
  Share2,
  Sparkles,
  X,
} from 'lucide-react';
import {
  formatAFN,
  getSmartFiveContacts,
  numberToPersianWords,
  toPersianDigits,
  type Beneficiary,
  type TransactionRecord,
} from '../utils/pbankLogic';
import {
  formatSenderPhoneForReceipt,
  getTransactionReadReceiptInfo,
  resolveContactOnlinePresence,
  type PremiumState,
} from '../utils/premiumUtils';
import { triggerHaptic } from '../utils/haptics';
import {
  BalancePrivacyEyeIconSvg,
  RefContactCharacterAvatarSvg,
  RefGetPlanCrownBadgeSvg,
  RefRequestCircleIconSvg,
  RefTransactionBrandIconSvg,
  RefTransferCircleIconSvg,
  ScannerViewfinderIconSvg,
  TelegramVerifiedBadgeSvg,
} from './BespokeIcons';
import { PremiumAvatarAura } from './PremiumAvatarAura';

interface HomeTabProps {
  balanceAFN: number;
  hideBalance: boolean;
  onToggleHideBalance: () => void;
  beneficiaries: Beneficiary[];
  transactions: TransactionRecord[];
  userIban?: string;
  isKycVerified?: boolean;
  userHandle?: string;
  userPhone?: string;
  premiumState: PremiumState;
  onOpenPremiumSheet: () => void;
  undoableTx?: TransactionRecord | null;
  undoSecondsLeft?: number;
  onUndoTransfer?: () => void;
  onOpenKycModal?: () => void;
  onOpenSend: (preselectedBeneficiary?: Beneficiary) => void;
  onBoostBeneficiaryToFirst?: (beneficiaryId: string) => void;
  onOpenReceive: () => void;
  onOpenScanner: () => void;
  onSelectTransaction: (tx: TransactionRecord) => void;
  onNavigateToHistory: () => void;
}

export const HomeTab: React.FC<HomeTabProps> = ({
  balanceAFN,
  hideBalance,
  onToggleHideBalance,
  beneficiaries,
  transactions,
  isKycVerified = false,
  userPhone = '0799 123 456',
  premiumState,
  onOpenPremiumSheet,
  undoableTx,
  undoSecondsLeft = 0,
  onUndoTransfer,
  onOpenSend,
  onBoostBeneficiaryToFirst,
  onOpenReceive,
  onOpenScanner,
  onNavigateToHistory,
}) => {
  const [activeReceiptTx, setActiveReceiptTx] =
    useState<TransactionRecord | null>(null);
  const [copiedRef, setCopiedRef] = useState(false);
  const [copiedReceiptText, setCopiedReceiptText] = useState(false);

  const recentTransactions = transactions.slice(0, 4);
  const smartFiveContacts = getSmartFiveContacts(beneficiaries);

  const resolveTransactionVisual = (tx: TransactionRecord, idx: number) => {
    const matchedContactIdx = beneficiaries.findIndex(
      (b) => b.name === tx.counterpartyName
    );
    if (matchedContactIdx !== -1) {
      const contact = beneficiaries[matchedContactIdx];
      const isContactPremium = premiumState.premiumContactIds.includes(
        contact.id
      );
      const presence = resolveContactOnlinePresence(
        contact.id,
        premiumState.isActive,
        premiumState.stealthGhostMode
      );
      return (
        <PremiumAvatarAura
          isPremium={isContactPremium}
          auraColorId={premiumState.auraColorId}
          size="md"
          showCornerBlueTick={false}
          isOnline={presence.isOnline}
          showOnlineDot={true}
        >
          <RefContactCharacterAvatarSvg
            index={matchedContactIdx}
            photoUrl={contact.avatarUrl}
            altText={contact.name}
            className="w-10.5 h-10.5 rounded-full shrink-0"
          />
        </PremiumAvatarAura>
      );
    }

    const name = tx.counterpartyName;
    if (name.includes('روشن')) {
      return <RefTransactionBrandIconSvg variant="roshan" className="w-12 h-12 shrink-0" />;
    }
    if (name.includes('اتصالات') || name.includes('بسته')) {
      return <RefTransactionBrandIconSvg variant="etisalat" className="w-12 h-12 shrink-0" />;
    }
    if (name.includes('برق') || name.includes('برشنا')) {
      return <RefTransactionBrandIconSvg variant="breshna" className="w-12 h-12 shrink-0" />;
    }
    if (tx.direction === 'in') {
      return <RefTransactionBrandIconSvg variant="incoming" className="w-12 h-12 shrink-0" />;
    }
    return (
      <RefTransactionBrandIconSvg
        variant={idx % 2 === 0 ? 'outgoing' : 'transfer'}
        className="w-12 h-12 shrink-0"
      />
    );
  };

  return (
    <div className="flex flex-col flex-1">
      {/* ==================== TOP QUIET LUXURY PLATINUM CANVAS ==================== */}
      <div className="space-y-4 pt-2 pb-5">
        {/* 1. Portfolio Balance Hero (44px Tabular — DESIGN.md §4.2) */}
        <section
          aria-label="موجودی حساب"
          className="flex items-start justify-between gap-3"
        >
          <div className="text-right space-y-1.5 min-w-0">
            <div className="text-[13px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
              موجودی کل
            </div>

            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onToggleHideBalance();
              }}
              title="نمایش یا مخفی‌سازی موجودی"
              className="flex items-baseline gap-2.5 focus:outline-none group"
              dir="ltr"
            >
              <span
                dir="rtl"
                className="text-[19px] font-black text-[#215928] dark:text-[#A8E66B] tracking-tight"
              >
                افغانی
              </span>
              <span className="text-[44px] leading-none font-black font-mono-tabular tracking-tight text-[#111512] dark:text-[#F3F5F2]">
                {hideBalance ? '••••••' : formatAFN(balanceAFN)}
              </span>
            </button>
          </div>

          {/* 44x44 Architectural Platinum Controls */}
          <div className="flex items-center gap-2 pt-1">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onOpenScanner();
              }}
              aria-label="اسکن کد QR"
              title="اسکن کد QR"
              className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:scale-95 border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center transition-all"
            >
              <ScannerViewfinderIconSvg className="w-5 h-5 shrink-0" />
            </button>

            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                onToggleHideBalance();
              }}
              aria-label="مشاهده موجودی"
              title="مشاهده موجودی"
              className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] hover:bg-[#ECEEEB] dark:hover:bg-[#1C221F] active:scale-95 border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center transition-all"
            >
              <BalancePrivacyEyeIconSvg
                hidden={hideBalance}
                className="w-5 h-5 shrink-0"
              />
            </button>
          </div>
        </section>

        {/* 2. Dual Primary Actions (Fitts's Law: 52px, Pistachio Primary + Platinum Secondary) */}
        <section
          aria-label="ارسال و دریافت"
          className="grid grid-cols-2 items-center gap-3"
        >
          <button
            type="button"
            onClick={() => {
              triggerHaptic('medium');
              onOpenSend();
            }}
            className="h-[52px] rounded-full pbank-btn-primary font-extrabold text-[15px] flex items-center justify-center gap-2"
          >
            {isKycVerified ? (
              <RefTransferCircleIconSvg className="w-5 h-5" />
            ) : (
              <Lock className="w-4.5 h-4.5" />
            )}
            <span>پرداخت / ارسال</span>
          </button>

          <button
            type="button"
            onClick={() => {
              triggerHaptic('light');
              onOpenReceive();
            }}
            className="h-[52px] rounded-full pbank-btn-secondary font-extrabold text-[15px] flex items-center justify-center gap-2"
          >
            <RefRequestCircleIconSvg className="w-5 h-5 text-[#215928] dark:text-[#A8E66B]" />
            <span>دریافت پول</span>
          </button>
        </section>

        {/* 3. Side-by-Side Premium Plan Card & Smart 5 Contacts Card (Reference-1 Layout) */}
        <section
          aria-label="مخاطبین سریع و پریمیوم"
          className="flex items-stretch gap-2.5"
        >
          {/* Right Card (RTL): خرید پریمیوم / پریمیوم فعال */}
          <button
            type="button"
            data-testid="open-telegram-premium-sheet"
            onClick={() => {
              triggerHaptic('light');
              onOpenPremiumSheet();
            }}
            className={`w-[94px] shrink-0 rounded-[22px] pbank-platinum-card px-2.5 py-3 flex flex-col items-center justify-center gap-2 text-center active:scale-95 transition-all relative overflow-hidden ${
              premiumState.isActive
                ? 'border border-[#A8E66B]/55'
                : 'border border-[#272F2A]'
            }`}
          >
            <RefGetPlanCrownBadgeSvg className="w-10 h-10 shrink-0" />
            <span className="text-[12px] font-extrabold text-[#F3F5F2] leading-tight whitespace-nowrap">
              {premiumState.isActive ? 'پریمیوم فعال' : 'خرید پریمیوم'}
            </span>
          </button>

          {/* Left Card (RTL): Smart 5 Contacts Card with Aura Glow & Ghost Mode Online Presence */}
          <div className="flex-1 min-w-0 rounded-[22px] bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] px-3.5 py-2.5 flex flex-col justify-between">
            <div className="flex items-center justify-between gap-2 mb-1.5">
              <div className="flex items-center gap-1.5 min-w-0">
                <span className="text-[12px] font-black text-[#0E2412] tracking-tight truncate">
                  ارسال سریع · مخاطبین
                </span>
                {premiumState.isActive && premiumState.stealthGhostMode && (
                  <span className="text-[12px] font-extrabold text-[#0E2412]/80 whitespace-nowrap">
                    • حالت مخفی
                  </span>
                )}
              </div>
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  onOpenSend();
                }}
                className="text-[12px] font-extrabold text-[#0E2412]/85 hover:text-[#0E2412] transition-opacity shrink-0"
              >
                همه ←
              </button>
            </div>

            <div className="grid grid-cols-5 gap-1 items-center">
              {smartFiveContacts.map((person, idx) => {
                const firstName = person.name.split(' ')[0];
                const isContactPremium = premiumState.premiumContactIds.includes(
                  person.id
                );
                const presence = resolveContactOnlinePresence(
                  person.id,
                  premiumState.isActive,
                  premiumState.stealthGhostMode
                );

                return (
                  <button
                    key={person.id}
                    type="button"
                    onClick={() => {
                      triggerHaptic('selection');
                      onBoostBeneficiaryToFirst?.(person.id);
                      onOpenSend(person);
                    }}
                    title={`${person.name} (${presence.statusLabelFa})`}
                    className="flex flex-col items-center gap-1 group focus:outline-none"
                  >
                    <PremiumAvatarAura
                      isPremium={isContactPremium}
                      auraColorId={premiumState.auraColorId}
                      size="sm"
                      showCornerBlueTick={isContactPremium}
                      isOnline={presence.isOnline}
                      showOnlineDot={premiumState.isActive}
                    >
                      <RefContactCharacterAvatarSvg
                        index={idx}
                        photoUrl={person.avatarUrl}
                        altText={person.name}
                        className="w-9 h-9"
                      />
                    </PremiumAvatarAura>
                    <div className="flex items-center justify-center gap-0.5 max-w-full">
                      <span className="text-[12px] font-extrabold text-[#0E2412] leading-none truncate">
                        {firstName}
                      </span>
                    </div>
                  </button>
                );
              })}
            </div>
          </div>
        </section>

        {/* Universal 10-Second Undo Transfer Banner (Active for ALL users — Free & Premium, DESIGN.md compliant) */}
        {undoableTx && undoSecondsLeft > 0 && onUndoTransfer && (
          <div
            role="status"
            data-testid="home-undo-transfer-bar"
            className="rounded-[22px] pbank-platinum-card p-3.5 flex items-center justify-between gap-3"
          >
            <div className="min-w-0">
              <div className="text-[13px] font-extrabold text-[#A8E66B]">
                فرصت لغو انتقال ({toPersianDigits(undoSecondsLeft)} ثانیه)
              </div>
              <div className="text-[12.5px] font-bold text-white/85 mt-0.5">
                انتقال {formatAFN(undoableTx.amount)} افغانی به {undoableTx.counterpartyName}
              </div>
            </div>
            <button
              type="button"
              data-testid="home-undo-transfer-btn"
              onClick={() => {
                triggerHaptic('heavy');
                onUndoTransfer();
              }}
              className="shrink-0 h-10 px-4 rounded-full bg-[#A3E063] hover:bg-[#91D44F] text-[#0E2412] text-[13px] font-extrabold inline-flex items-center gap-1.5 active:scale-95 transition-transform"
            >
              <RotateCcw className="w-4 h-4" />
              <span>لغو انتقال</span>
            </button>
          </div>
        )}
      </div>

      {/* ==================== BOTTOM HAIRLINE PULSE LEDGER ==================== */}
      <section
        aria-label="تراکنش‌ها"
        className="-mx-5 px-5 pt-5 pb-28 bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] rounded-t-[32px] flex-1 border-t border-[#DCE0DA] dark:border-[#272F2A] transition-colors"
      >
        <div className="flex items-center justify-between mb-3">
          <h2 className="text-[17px] font-extrabold text-[#111512] dark:text-[#F3F5F2] tracking-tight">
            تراکنش‌های اخیر
          </h2>
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              onNavigateToHistory();
            }}
            className="text-[14px] font-extrabold text-[#215928] dark:text-[#A8E66B] hover:opacity-80 transition-opacity"
          >
            همه ←
          </button>
        </div>

        {recentTransactions.length === 0 ? (
          <div className="py-10 text-center space-y-3">
            <div className="text-[16px] font-black text-[#111512] dark:text-[#F3F5F2]">
              هنوز تراکنشی ثبت نشده است
            </div>
            <p className="text-[14px] text-[#505A53] dark:text-[#9EA9A1]">
              پس از اولین دریافت یا ارسال پول، فهرست تراکنش‌ها اینجا نمایش داده می‌شود.
            </p>
            <button
              type="button"
              onClick={onOpenReceive}
              className="h-12 px-6 rounded-full pbank-btn-primary text-[14.5px] font-extrabold"
            >
              دریافت و افزودن پول
            </button>
          </div>
        ) : (
          <div className="divide-y divide-[#DCE0DA] dark:divide-[#272F2A]">
            {recentTransactions.map((tx, idx) => {
              const isIn = tx.direction === 'in';
              const readInfo = getTransactionReadReceiptInfo(tx.id, tx.direction);
              const matchedContact = beneficiaries.find(
                (b) => b.name === tx.counterpartyName
              );
              const isCounterpartyPremium = Boolean(
                matchedContact &&
                  premiumState.premiumContactIds.includes(matchedContact.id)
              );
              const presence = matchedContact
                ? resolveContactOnlinePresence(
                    matchedContact.id,
                    premiumState.isActive,
                    premiumState.stealthGhostMode
                  )
                : null;

              return (
                <button
                  key={tx.id}
                  type="button"
                  onClick={() => {
                    triggerHaptic('light');
                    setActiveReceiptTx(tx);
                  }}
                  className="w-full py-3.5 flex items-center justify-between gap-3 text-right hover:opacity-85 transition-opacity"
                >
                  <div className="flex items-center gap-3.5 min-w-0">
                    {resolveTransactionVisual(tx, idx)}
                    <div className="min-w-0 space-y-0.5">
                      <div className="flex items-center gap-1.5">
                        <span className="text-[15.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2] truncate">
                          {tx.counterpartyName}
                        </span>
                        {isCounterpartyPremium && (
                          <TelegramVerifiedBadgeSvg className="w-4 h-4 shrink-0" />
                        )}
                      </div>
                      <div className="text-[13px] font-medium text-[#505A53] dark:text-[#9EA9A1] truncate">
                        {presence ? (
                          <>
                            <span
                              className={
                                presence.isOnline
                                  ? 'font-bold text-[#215928] dark:text-[#A8E66B]'
                                  : ''
                              }
                            >
                              {presence.isOnline
                                ? 'آنلاین'
                                : presence.statusLabelFa}
                            </span>
                            <span> · {toPersianDigits(tx.createdAt)}</span>
                          </>
                        ) : (
                          <>
                            {toPersianDigits(tx.createdAt)} · {tx.shariaLabelFa}
                          </>
                        )}
                      </div>
                    </div>
                  </div>

                  <div className="text-left shrink-0 space-y-0.5">
                    <div
                      dir="ltr"
                      className={`text-[16px] font-black font-mono-tabular ${
                        isIn
                          ? 'text-[#215928] dark:text-[#A8E66B]'
                          : 'text-[#111512] dark:text-[#F3F5F2]'
                      }`}
                    >
                      {isIn ? '+' : '−'}
                      {formatAFN(tx.amount)} ؋
                    </div>
                    {(Boolean(matchedContact) ||
                      (premiumState.isActive &&
                        premiumState.readReceiptsEnabled &&
                        !isIn)) && (
                      <div
                        title={readInfo.statusTextFa}
                        className="inline-flex items-center justify-end gap-1 text-[12px] font-bold text-[#66716A] dark:text-[#9EA9A1]"
                      >
                        <CheckCheck className="w-3.5 h-3.5 shrink-0 text-[#215928] dark:text-[#A8E66B]" />
                        <span>دیده شد {readInfo.readTimeFa}</span>
                      </div>
                    )}
                  </div>
                </button>
              );
            })}
          </div>
        )}
      </section>

      {/* ==================== PEAK-END OFFICIAL RECEIPT SHEET (UPGRADES TO VIP GOLDEN RECEIPT ON PREMIUM) ==================== */}
      {activeReceiptTx && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="رسید رسمی تراکنش"
          className="fixed inset-0 z-[60] bg-[#0B0D0C]/62 backdrop-blur-[6px] flex items-end justify-center p-0 sm:p-4"
          onClick={() => setActiveReceiptTx(null)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className={`w-full max-w-[420px] rounded-t-[28px] sm:rounded-[28px] px-5 pt-4 pb-safe-bottom border-t sm:border space-y-4 shadow-2xl ${
              premiumState.isActive && premiumState.goldenReceiptEnabled
                ? 'bg-gradient-to-b from-[#1A1712] via-[#141816] to-[#121614] text-[#F3F5F2] border-[#F59E0B]/50'
                : 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] border-[#DCE0DA] dark:border-[#272F2A]'
            }`}
          >
            <div className="w-10 h-1 rounded-full bg-white/20 mx-auto" />

            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                {premiumState.isActive && premiumState.goldenReceiptEnabled ? (
                  <span className="text-[16px] font-black text-[#FDE047] inline-flex items-center gap-1.5">
                    <Crown className="w-5 h-5 text-[#F59E0B]" />
                    <span>رسید رسمی سلطنتی پیشگام پریمیوم</span>
                  </span>
                ) : (
                  <span className="text-[17px] font-black">رسید رسمی پی‌بانک</span>
                )}
                <TelegramVerifiedBadgeSvg className="w-4.5 h-4.5" />
              </div>
              <button
                type="button"
                onClick={() => setActiveReceiptTx(null)}
                aria-label="بستن رسید"
                className="w-11 h-11 rounded-full bg-white/10 dark:bg-[#1C221F] text-current flex items-center justify-center"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="text-center py-4 border-y border-white/15 dark:border-[#272F2A] space-y-1.5">
              <div
                dir="ltr"
                className={`text-[32px] font-black font-mono-tabular leading-tight ${
                  premiumState.isActive && premiumState.goldenReceiptEnabled
                    ? 'text-[#FDE047]'
                    : activeReceiptTx.direction === 'in'
                      ? 'text-[#215928] dark:text-[#A8E66B]'
                      : 'text-[#111512] dark:text-[#F3F5F2]'
                }`}
              >
                {activeReceiptTx.direction === 'in' ? '+' : '−'}
                {formatAFN(activeReceiptTx.amount)} AFN
              </div>
              <div
                className={`text-[13.5px] font-extrabold ${
                  premiumState.isActive && premiumState.goldenReceiptEnabled
                    ? 'text-[#A8E66B]'
                    : 'text-[#215928] dark:text-[#A8E66B]'
                }`}
              >
                {numberToPersianWords(activeReceiptTx.amount)} افغانی
              </div>
              <div className="text-[16px] font-extrabold pt-1 inline-flex items-center justify-center gap-1.5">
                <span>{activeReceiptTx.counterpartyName}</span>
                <TelegramVerifiedBadgeSvg className="w-4 h-4" />
              </div>
              <div className="text-[13.5px] opacity-80">
                {activeReceiptTx.description}
              </div>
            </div>

            <div className="space-y-2.5 text-[13.5px]">
              <div className="flex items-center justify-between">
                <span className="opacity-75">نوع تراکنش</span>
                <span className="font-extrabold">{activeReceiptTx.shariaLabelFa}</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="opacity-75">زمان ثبت</span>
                <span className="font-bold">{toPersianDigits(activeReceiptTx.createdAt)}</span>
              </div>
              {premiumState.isActive && premiumState.readReceiptsEnabled && (
                <div className="flex items-center justify-between">
                  <span className="opacity-75">وضعیت مشاهده گیرنده</span>
                  <span className="font-extrabold text-[#38BDF8] inline-flex items-center gap-1">
                    <CheckCheck className="w-4 h-4" />
                    <span>
                      دیده شد در ساعت{' '}
                      {
                        getTransactionReadReceiptInfo(
                          activeReceiptTx.id,
                          activeReceiptTx.direction
                        ).readTimeFa
                      }
                    </span>
                  </span>
                </div>
              )}
              <div className="flex items-center justify-between">
                <span className="opacity-75">شماره موبایل شما در رسید</span>
                <span className="font-mono-tabular font-extrabold" dir="ltr">
                  {formatSenderPhoneForReceipt(
                    userPhone,
                    premiumState.isActive,
                    premiumState.hidePhoneInReceipts
                  )}
                </span>
              </div>
              <div className="flex items-center justify-between">
                <span className="opacity-75">کارمزد</span>
                <span
                  className={`font-extrabold ${
                    premiumState.isActive && premiumState.goldenReceiptEnabled
                      ? 'text-[#A8E66B]'
                      : 'text-[#215928] dark:text-[#A8E66B]'
                  }`}
                >
                  ۰ افغانی (رایگان)
                </span>
              </div>
              <div className="pt-2.5 border-t border-white/15 dark:border-[#272F2A] flex items-center justify-between">
                <span className="opacity-75">کد پیگیری</span>
                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('light');
                    if (navigator.clipboard) {
                      navigator.clipboard
                        .writeText(activeReceiptTx.referenceId)
                        .catch(() => {});
                    }
                    setCopiedRef(true);
                    setTimeout(() => setCopiedRef(false), 1800);
                  }}
                  className={`inline-flex items-center gap-1.5 font-mono-tabular font-black ${
                    premiumState.isActive && premiumState.goldenReceiptEnabled
                      ? 'text-[#FDE047]'
                      : 'text-[#215928] dark:text-[#A8E66B]'
                  }`}
                >
                  <span dir="ltr">{activeReceiptTx.referenceId}</span>
                  {copiedRef ? (
                    <Check className="w-4 h-4" />
                  ) : (
                    <Copy className="w-4 h-4" />
                  )}
                </button>
              </div>
            </div>

            <div className="grid grid-cols-2 gap-3 pt-1">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('light');
                  const summary = `رسید رسمی پی‌بانک پریمیوم ✓\nطرف حساب: ${activeReceiptTx.counterpartyName}\nمبلغ: ${formatAFN(activeReceiptTx.amount)} افغانی\nکد پیگیری: ${activeReceiptTx.referenceId}`;
                  if (navigator.clipboard) {
                    navigator.clipboard.writeText(summary).catch(() => {});
                  }
                  setCopiedReceiptText(true);
                  setTimeout(() => setCopiedReceiptText(false), 2000);
                }}
                className="h-[52px] rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2] font-extrabold text-[14.5px] flex items-center justify-center gap-1.5"
              >
                {copiedReceiptText ? (
                  <>
                    <Check className="w-4.5 h-4.5 text-[#215928] dark:text-[#A8E66B]" />
                    <span className="text-[#215928] dark:text-[#A8E66B]">کپی شد</span>
                  </>
                ) : (
                  <>
                    <Share2 className="w-4.5 h-4.5 text-[#215928] dark:text-[#A8E66B]" />
                    <span>کپی رسید</span>
                  </>
                )}
              </button>
              <button
                type="button"
                onClick={() => setActiveReceiptTx(null)}
                className="h-[52px] rounded-full pbank-btn-primary font-extrabold text-[14.5px]"
              >
                بستن
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
