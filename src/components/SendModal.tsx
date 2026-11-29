import React, { useEffect, useState } from 'react';
import {
  ArrowRight,
  Check,
  ChevronLeft,
  Clipboard,
  Copy,
  Delete,
  Loader2,
  Plus,
  RotateCcw,
  Search,
  Share2,
  ShieldCheck,
  UserPlus,
  X,
} from 'lucide-react';
import {
  evaluateTransactionRisk,
  formatAFN,
  getKycLimits,
  getSmartFiveContacts,
  groupDigitsLTR,
  numberToPersianWords,
  toEnglishDigits,
  toPersianDigits,
  validateTransfer,
  type Beneficiary,
  type KycLevel,
  type TransactionRecord,
} from '../utils/pbankLogic';
import { triggerHaptic } from '../utils/haptics';
import {
  RefContactCharacterAvatarSvg,
  TelegramVerifiedBadgeSvg,
} from './BespokeIcons';
import {
  calculateSafeSendMaxAFN,
  formatSenderPhoneForReceipt,
  resolveContactOnlinePresence,
  resolveSmartRecipientIdentifier,
  type PremiumState,
} from '../utils/premiumUtils';
import { PremiumAvatarAura } from './PremiumAvatarAura';

interface SendModalProps {
  isOpen: boolean;
  onClose: () => void;
  balance: number;
  kycLevel: KycLevel;
  monthlySpent: number;
  beneficiaries: Beneficiary[];
  initialRecipient?: Beneficiary | null;
  premiumState?: PremiumState;
  onBoostBeneficiaryToFirst?: (beneficiaryId: string) => void;
  onAddBeneficiary?: (name: string, phone: string) => void;
  onUndoLastTransfer?: () => void;
  onCompleteTransfer: (
    tx: Omit<
      TransactionRecord,
      'id' | 'referenceId' | 'tbTransferId' | 'timestampMs'
    >
  ) => void;
}

type SendStep = 'recipient' | 'amount' | 'review' | 'receipt';
type ContactListTab = 'pbank' | 'invite';

export const SendModal: React.FC<SendModalProps> = ({
  isOpen,
  onClose,
  balance,
  kycLevel,
  monthlySpent,
  beneficiaries,
  initialRecipient,
  premiumState,
  onBoostBeneficiaryToFirst,
  onAddBeneficiary,
  onUndoLastTransfer,
  onCompleteTransfer,
}) => {
  const [step, setStep] = useState<SendStep>('recipient');
  const [activeListTab, setActiveListTab] = useState<ContactListTab>('pbank');
  const [isSelectingFive, setIsSelectingFive] = useState(false);
  const [isAddingNew, setIsAddingNew] = useState(false);
  const [newName, setNewName] = useState('');
  const [newPhone, setNewPhone] = useState('');
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedRecipient, setSelectedRecipient] =
    useState<Beneficiary | null>(null);
  const [invitedIds, setInvitedIds] = useState<Record<string, boolean>>({});
  const [amountStr, setAmountStr] = useState('500');
  const [note, setNote] = useState('');
  const [showNoteField, setShowNoteField] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [clipboardFeedback, setClipboardFeedback] = useState('');
  const [errorMsg, setErrorMsg] = useState('');
  const [completedRef, setCompletedRef] = useState('');
  const [undoSecondsLeft, setUndoSecondsLeft] = useState<number>(0);
  const [isTransferUndone, setIsTransferUndone] = useState<boolean>(false);
  const [receiptCopied, setReceiptCopied] = useState<boolean>(false);
  const [refCopied, setRefCopied] = useState<boolean>(false);

  useEffect(() => {
    if (isOpen) {
      if (initialRecipient) {
        setSelectedRecipient(initialRecipient);
        setStep('amount');
      } else {
        setSelectedRecipient(null);
        setStep('recipient');
      }
      setIsSelectingFive(false);
      setIsAddingNew(false);
      setSearchQuery('');
      setAmountStr('500');
      setNote('');
      setShowNoteField(false);
      setIsSubmitting(false);
      setClipboardFeedback('');
      setErrorMsg('');
      setUndoSecondsLeft(0);
      setIsTransferUndone(false);
      setReceiptCopied(false);
      setRefCopied(false);
    }
  }, [isOpen, initialRecipient]);

  useEffect(() => {
    if (step !== 'receipt' || isTransferUndone || undoSecondsLeft <= 0) {
      return;
    }
    const timer = window.setTimeout(() => {
      setUndoSecondsLeft((prev) => Math.max(0, prev - 1));
    }, 1000);
    return () => window.clearTimeout(timer);
  }, [step, isTransferUndone, undoSecondsLeft]);

  if (!isOpen) return null;

  const amountNum = Number(toEnglishDigits(amountStr)) || 0;
  const kycLimits = getKycLimits(kycLevel);
  const safeMaxAFN = calculateSafeSendMaxAFN(
    balance,
    kycLimits.maxPerTx,
    kycLimits.maxMonthly,
    monthlySpent
  );
  const balanceAfterTransfer = Math.max(0, balance - amountNum);

  const validation = validateTransfer({
    amount: amountNum,
    balance,
    kycLevel,
    monthlySpent,
    txType: 'p2p_transfer',
  });

  const amlCheck = evaluateTransactionRisk({
    amount: amountNum,
    isNewRecipient: !Boolean(
      selectedRecipient &&
        beneficiaries.some((b) => b.id === selectedRecipient.id)
    ),
    recentTxCount5Min: 1,
    avgTransactionAmount: 1500,
  });

  const smartFive = getSmartFiveContacts(beneficiaries);
  const qClean = toEnglishDigits(searchQuery.trim().toLowerCase());
  const smartResolution = resolveSmartRecipientIdentifier(searchQuery);

  const filteredContacts = beneficiaries.filter((b) => {
    if (!qClean) return true;
    const cleanSearchDigits = qClean.replace(/\D/g, '');
    return (
      b.name.toLowerCase().includes(qClean) ||
      (b.username &&
        b.username.toLowerCase().includes(qClean.replace(/^@/, ''))) ||
      toEnglishDigits(b.phone)
        .replace(/\D/g, '')
        .includes(cleanSearchDigits || qClean)
    );
  });

  const pbankMembers = filteredContacts.filter((b) => b.isPBankMember);
  const nonPBankContacts = filteredContacts.filter((b) => !b.isPBankMember);

  const handleSelectBeneficiary = (b: Beneficiary) => {
    triggerHaptic('selection');
    if (isSelectingFive) {
      onBoostBeneficiaryToFirst?.(b.id);
      return;
    }
    setSelectedRecipient(b);
    setErrorMsg('');
    setStep('amount');
  };

  const handleSelectSmartIdentifier = () => {
    if (!smartResolution.matched) return;
    triggerHaptic('selection');
    setSelectedRecipient({
      id: `custom-${Date.now()}`,
      name: smartResolution.suggestedNameFa,
      phone:
        smartResolution.kind === 'phone'
          ? smartResolution.normalizedValue
          : '0799000111',
      username:
        smartResolution.kind === 'username'
          ? smartResolution.normalizedValue.replace(/^@/, '')
          : undefined,
      city: 'کابل',
      tag: 'friend',
      avatarColor: '#215928',
      isPBankMember: true,
    });
    setErrorMsg('');
    setStep('amount');
  };

  const handleSaveNewContact = () => {
    const cleanPhone = toEnglishDigits(newPhone).replace(/\D/g, '');
    if (!newName.trim() || cleanPhone.length < 9) return;
    triggerHaptic('success');
    onAddBeneficiary?.(newName.trim(), cleanPhone);
    setNewName('');
    setNewPhone('');
    setIsAddingNew(false);
  };

  const handleKeyPress = (digit: string) => {
    triggerHaptic('light');
    setErrorMsg('');
    setAmountStr((prev) => {
      const next = prev === '0' ? digit : prev + digit;
      return next.length <= 7 ? next : prev;
    });
  };

  const handleBackspace = () => {
    triggerHaptic('light');
    setErrorMsg('');
    setAmountStr((prev) => (prev.length <= 1 ? '0' : prev.slice(0, -1)));
  };

  const handleSmartPasteSearch = async () => {
    triggerHaptic('light');
    try {
      if (navigator.clipboard?.readText) {
        const text = await navigator.clipboard.readText();
        if (text && text.trim()) {
          const resolved = resolveSmartRecipientIdentifier(text);
          if (resolved.matched) {
            setSearchQuery(resolved.normalizedValue);
            setClipboardFeedback(resolved.verificationBadgeFa);
            setTimeout(() => setClipboardFeedback(''), 2400);
            return;
          }
        }
      }
    } catch {
      // Clipboard fallback
    }
    setSearchQuery('0799456123');
    setClipboardFeedback('شماره خوانده شد');
    setTimeout(() => setClipboardFeedback(''), 2200);
  };

  const handleProceedToReview = () => {
    if (!selectedRecipient) return;
    if (!validation.valid) {
      triggerHaptic('error');
      setErrorMsg(validation.errorMessageFa || 'مبلغ معتبر نیست.');
      return;
    }
    triggerHaptic('medium');
    setErrorMsg('');
    setStep('review');
  };

  const handleConfirmTransfer = () => {
    if (!selectedRecipient || isSubmitting) return;
    if (!validation.valid) {
      triggerHaptic('error');
      setErrorMsg(validation.errorMessageFa || 'مبلغ معتبر نیست.');
      return;
    }
    triggerHaptic('heavy');
    setIsSubmitting(true);
    setTimeout(() => {
      const ref = `PB-${Math.floor(100000 + Math.random() * 900000)}`;
      setCompletedRef(ref);

      if (onBoostBeneficiaryToFirst) {
        onBoostBeneficiaryToFirst(selectedRecipient.id);
      }

      onCompleteTransfer({
        type: 'p2p_transfer',
        direction: 'out',
        amount: amountNum,
        fee: 0,
        counterpartyName: selectedRecipient.name,
        counterpartyPhone: selectedRecipient.phone,
        shariaContract: 'Hawala',
        shariaLabelFa: 'انتقال فوری',
        status: 'completed',
        description: note.trim() || `انتقال به ${selectedRecipient.name}`,
        createdAt: 'همین الان',
        amlScore: amlCheck.score,
      });

      triggerHaptic('success');
      setIsSubmitting(false);
      setIsTransferUndone(false);
      setReceiptCopied(false);
      setRefCopied(false);
      setUndoSecondsLeft(10);
      setStep('receipt');
    }, 260);
  };

  const handleTriggerUndo = () => {
    if (isTransferUndone || undoSecondsLeft <= 0) return;
    triggerHaptic('heavy');
    setIsTransferUndone(true);
    setUndoSecondsLeft(0);
    onUndoLastTransfer?.();
  };

  const handleShareOfficialReceipt = async () => {
    if (!selectedRecipient) return;
    triggerHaptic('success');
    const summaryText = `رسید رسمی پی‌بانک | مبلغ: ${formatAFN(amountNum)} افغانی | گیرنده: ${selectedRecipient.name} | کد پیگیری: ${completedRef}`;
    if (typeof navigator !== 'undefined' && navigator.share) {
      try {
        await navigator.share({
          title: 'رسید انتقال پی‌بانک',
          text: summaryText,
        });
        return;
      } catch {
        // Fallback to copy
      }
    }
    if (navigator.clipboard?.writeText) {
      navigator.clipboard.writeText(summaryText).catch(() => {});
    }
    setReceiptCopied(true);
    setTimeout(() => setReceiptCopied(false), 2000);
  };

  const handleCopyRef = () => {
    triggerHaptic('light');
    if (navigator.clipboard?.writeText) {
      navigator.clipboard.writeText(completedRef).catch(() => {});
    }
    setRefCopied(true);
    setTimeout(() => setRefCopied(false), 1800);
  };

  const isSelectedRecipientPremium = Boolean(
    selectedRecipient &&
      premiumState?.premiumContactIds.includes(selectedRecipient.id)
  );
  const selectedRecipientPresence = selectedRecipient
    ? resolveContactOnlinePresence(
        selectedRecipient.id,
        Boolean(premiumState?.isActive),
        Boolean(premiumState?.stealthGhostMode)
      )
    : null;

  const senderPhonePreview = formatSenderPhoneForReceipt(
    '0799 123 456',
    Boolean(premiumState?.isActive),
    Boolean(premiumState?.hidePhoneInReceipts)
  );

  // Dynamic Apple-Cash-like font sizing so 7-digit amounts never wrap or crowd
  const amountFontClass =
    amountStr.length >= 7
      ? 'text-[38px]'
      : amountStr.length >= 5
        ? 'text-[44px]'
        : 'text-[52px]';

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label="ارسال پول"
      className="fixed inset-0 z-[60] bg-[#F4F5F3] dark:bg-[#0B0D0C] text-[#111512] dark:text-[#F3F5F2] flex justify-center overflow-y-auto"
    >
      <div className="w-full max-w-[420px] min-h-[100dvh] px-5 pt-4 pb-safe-bottom flex flex-col">
        {/* =================================================================== */}
        {/* STEP 1: APPLE-MINIMAL RECIPIENT PICKER                              */}
        {/* =================================================================== */}
        {step === 'recipient' && (
          <div className="space-y-5 pb-4">
            {/* Minimal 3-Zone Top Bar */}
            <div className="flex items-center justify-between">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('light');
                  onClose();
                }}
                aria-label="بازگشت به خانه"
                className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2] active:scale-95 transition-transform"
              >
                <ArrowRight className="w-5 h-5" />
              </button>

              <h1 className="text-[17px] font-black tracking-tight">
                ارسال پول
              </h1>

              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setIsAddingNew((v) => !v);
                }}
                aria-label="افزودن مخاطب جدید"
                className={`w-11 h-11 rounded-full flex items-center justify-center transition-colors ${
                  isAddingNew
                    ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                    : 'bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2]'
                }`}
              >
                {isAddingNew ? (
                  <X className="w-4.5 h-4.5" />
                ) : (
                  <UserPlus className="w-4.5 h-4.5" />
                )}
              </button>
            </div>

            {/* Clean Add Contact Sheet Card (Only when toggled) */}
            {isAddingNew && (
              <div className="pbank-surface-card rounded-[24px] p-4 space-y-3">
                <div className="text-[14px] font-black text-[#111512] dark:text-[#F3F5F2]">
                  مخاطب جدید
                </div>
                <input
                  type="text"
                  value={newName}
                  onChange={(e) => setNewName(e.target.value)}
                  placeholder="نام و تخلص (مثلاً: حامد شیرزاد)"
                  className="w-full h-11.5 px-4 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] text-[13.5px] font-semibold text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#66716A] focus:outline-none focus:ring-2 focus:ring-[#215928]/25 dark:focus:ring-[#A8E66B]/30"
                />
                <input
                  type="tel"
                  dir="ltr"
                  value={newPhone}
                  onChange={(e) => setNewPhone(e.target.value)}
                  placeholder="0799 123 456"
                  className="w-full h-11.5 px-4 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] text-[13.5px] font-semibold font-mono-tabular text-right text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#66716A] focus:outline-none focus:ring-2 focus:ring-[#215928]/25 dark:focus:ring-[#A8E66B]/30"
                />
                <button
                  type="button"
                  onClick={handleSaveNewContact}
                  className="pbank-btn-primary w-full h-12 rounded-full text-[14px] font-extrabold"
                >
                  ذخیره مخاطب
                </button>
              </div>
            )}

            {/* Unified Pill Search Bar + 1-Tap Paste */}
            <div className="space-y-2.5">
              <div className="relative flex items-center">
                <Search className="w-4.5 h-4.5 text-[#66716A] dark:text-[#7A867E] absolute right-4 pointer-events-none" />
                <input
                  type="text"
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  placeholder="نام، شماره موبایل یا شناسه..."
                  aria-label="جستجوی مخاطب"
                  className="w-full h-12 pr-11 pl-22 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[13.5px] font-semibold text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#66716A] focus:outline-none focus:border-[#215928] dark:focus:border-[#A8E66B]"
                />
                {searchQuery ? (
                  <button
                    type="button"
                    onClick={() => setSearchQuery('')}
                    aria-label="پاک کردن جستجو"
                    className="absolute left-3 w-7 h-7 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53] dark:text-[#9EA9A1] flex items-center justify-center"
                  >
                    <X className="w-3.5 h-3.5" />
                  </button>
                ) : (
                  <button
                    type="button"
                    onClick={handleSmartPasteSearch}
                    aria-label="چسباندن از حافظه"
                    className="absolute left-2 h-8.5 px-3 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] text-[#215928] dark:text-[#A8E66B] text-[12px] font-extrabold inline-flex items-center gap-1 active:scale-95 transition-transform"
                  >
                    <Clipboard className="w-3.5 h-3.5" />
                    <span>چسباندن</span>
                  </button>
                )}
              </div>

              {clipboardFeedback && (
                <p className="text-[12px] font-bold text-[#215928] dark:text-[#A8E66B] px-2">
                  {clipboardFeedback}
                </p>
              )}

              {/* Direct Verified Identifier Action (Phone / @username / IBAN) */}
              {smartResolution.matched && (
                <button
                  type="button"
                  onClick={handleSelectSmartIdentifier}
                  className="w-full pbank-surface-card rounded-[22px] p-4 flex items-center justify-between gap-3 border-[#215928]/30 dark:border-[#A8E66B]/35 active:scale-[0.99] transition-transform"
                >
                  <div className="text-right space-y-0.5 min-w-0">
                    <div
                      dir="ltr"
                      className="text-[15px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] text-right"
                    >
                      {smartResolution.displayLabelFa}
                    </div>
                    <div className="text-[12px] font-bold text-[#215928] dark:text-[#A8E66B]">
                      {smartResolution.verificationBadgeFa}
                    </div>
                  </div>
                  <span className="h-9 px-4 rounded-full bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E] text-[12.5px] font-extrabold flex items-center shrink-0">
                    ادامه
                  </span>
                </button>
              )}
            </div>

            {/* Frameless Quick-Send Top 5 Row directly on Platinum Canvas */}
            <div className="space-y-3">
              <div className="flex items-center justify-between px-1">
                <span className="text-[13.5px] font-extrabold text-[#505A53] dark:text-[#9EA9A1]">
                  ارسال سریع
                </span>
                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('selection');
                    setIsSelectingFive((v) => !v);
                    setActiveListTab('pbank');
                  }}
                  className="text-[12.5px] font-extrabold text-[#215928] dark:text-[#A8E66B] min-h-[32px] px-1"
                >
                  {isSelectingFive ? 'ذخیره چینش' : 'چینش'}
                </button>
              </div>

              <div className="grid grid-cols-5 gap-2">
                {Array.from({ length: 5 }, (_, idx) => smartFive[idx] || null).map(
                  (person, idx) => {
                    if (!person) {
                      return (
                        <button
                          key={`slot-${idx}`}
                          type="button"
                          onClick={() => setIsSelectingFive(true)}
                          className="flex flex-col items-center gap-1.5"
                        >
                          <div className="w-13 h-13 rounded-full border border-dashed border-[#66716A]/45 bg-white/70 dark:bg-[#141816] flex items-center justify-center text-[#505A53] dark:text-[#9EA9A1]">
                            <Plus className="w-4 h-4" />
                          </div>
                          <span className="text-[12px] font-semibold text-[#66716A]">
                            افزودن
                          </span>
                        </button>
                      );
                    }

                    const firstName = person.name.split(' ')[0];
                    const isContactPremium = Boolean(
                      premiumState?.premiumContactIds.includes(person.id)
                    );
                    const presence = resolveContactOnlinePresence(
                      person.id,
                      Boolean(premiumState?.isActive),
                      Boolean(premiumState?.stealthGhostMode)
                    );

                    return (
                      <button
                        key={person.id}
                        type="button"
                        onClick={() => handleSelectBeneficiary(person)}
                        className="flex flex-col items-center gap-1.5 group focus:outline-none active:scale-95 transition-transform"
                      >
                        <PremiumAvatarAura
                          isPremium={isContactPremium}
                          auraColorId={premiumState?.auraColorId || 'gold'}
                          size="sm"
                          showCornerBlueTick={isContactPremium}
                          isOnline={presence.isOnline}
                          showOnlineDot={Boolean(premiumState?.isActive)}
                        >
                          <RefContactCharacterAvatarSvg
                            index={idx}
                            photoUrl={person.avatarUrl}
                            altText={person.name}
                            className="w-12 h-12"
                          />
                        </PremiumAvatarAura>
                        <span className="text-[12px] font-bold text-[#111512] dark:text-[#F3F5F2] truncate max-w-full">
                          {firstName}
                        </span>
                      </button>
                    );
                  }
                )}
              </div>
            </div>

            {/* Clean Apple-Style Segmented Control */}
            <div className="grid grid-cols-2 p-1 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F]">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setActiveListTab('pbank');
                }}
                className={`h-9.5 rounded-full text-[13px] font-extrabold transition-all ${
                  activeListTab === 'pbank'
                    ? 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] shadow-xs'
                    : 'text-[#505A53] dark:text-[#9EA9A1]'
                }`}
              >
                پی‌بانک ({toPersianDigits(pbankMembers.length)})
              </button>
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setIsSelectingFive(false);
                  setActiveListTab('invite');
                }}
                className={`h-9.5 rounded-full text-[13px] font-extrabold transition-all ${
                  activeListTab === 'invite'
                    ? 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] shadow-xs'
                    : 'text-[#505A53] dark:text-[#9EA9A1]'
                }`}
              >
                دعوت ({toPersianDigits(nonPBankContacts.length)})
              </button>
            </div>

            {/* TAB A: Ultra-Clean Single-Elevation Contacts List (Max 3 Data Points per Row) */}
            {activeListTab === 'pbank' && (
              <div className="pbank-surface-card rounded-[24px] divide-y divide-[#DCE0DA] dark:divide-[#272F2A] overflow-hidden">
                {pbankMembers.length === 0 ? (
                  <div className="p-6 text-center text-[13.5px] font-semibold text-[#505A53] dark:text-[#9EA9A1]">
                    نتیجه‌ای برای این جستجو پیدا نشد. نام یا شماره را بررسی کنید.
                  </div>
                ) : (
                  pbankMembers.map((b, idx) => {
                    const isRankOne = smartFive[0]?.id === b.id;
                    const isContactPremium = Boolean(
                      premiumState?.premiumContactIds.includes(b.id)
                    );
                    const presence = resolveContactOnlinePresence(
                      b.id,
                      Boolean(premiumState?.isActive),
                      Boolean(premiumState?.stealthGhostMode)
                    );

                    return (
                      <button
                        key={b.id}
                        type="button"
                        onClick={() => handleSelectBeneficiary(b)}
                        className="w-full min-h-[68px] px-4 py-3 flex items-center justify-between gap-3 text-right hover:bg-[#F4F5F3]/70 dark:hover:bg-[#1C221F]/60 transition-colors"
                      >
                        <div className="flex items-center gap-3 min-w-0">
                          <PremiumAvatarAura
                            isPremium={isContactPremium}
                            auraColorId={premiumState?.auraColorId || 'gold'}
                            size="sm"
                            showCornerBlueTick={false}
                            isOnline={presence.isOnline}
                            showOnlineDot={Boolean(premiumState?.isActive)}
                          >
                            <RefContactCharacterAvatarSvg
                              index={idx}
                              photoUrl={b.avatarUrl}
                              altText={b.name}
                              className="w-11 h-11 shrink-0"
                            />
                          </PremiumAvatarAura>
                          <div className="min-w-0">
                            <div className="flex items-center gap-1.5">
                              <span className="text-[15px] font-extrabold text-[#111512] dark:text-[#F3F5F2] truncate">
                                {b.name}
                              </span>
                              {isContactPremium && (
                                <TelegramVerifiedBadgeSvg className="w-4 h-4 shrink-0" />
                              )}
                            </div>
                            <div className="flex items-center gap-1.5 mt-0.5 text-[12.5px] text-[#505A53] dark:text-[#9EA9A1]">
                              <span dir="ltr" className="font-mono-tabular">
                                {toPersianDigits(groupDigitsLTR(b.phone, 4))}
                              </span>
                              {presence.canSeeExactPresence && presence.isOnline && (
                                <span className="font-bold text-[#215928] dark:text-[#A8E66B]">
                                  · آنلاین
                                </span>
                              )}
                            </div>
                          </div>
                        </div>

                        {isSelectingFive ? (
                          <span
                            className={`h-8.5 px-3 rounded-full text-[12px] font-extrabold flex items-center shrink-0 ${
                              isRankOne
                                ? 'bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B]'
                                : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#111512] dark:text-[#F3F5F2]'
                            }`}
                          >
                            {isRankOne ? 'نفر اول ✓' : 'انتقال به اول'}
                          </span>
                        ) : (
                          <ChevronLeft className="w-4.5 h-4.5 text-[#66716A] dark:text-[#7A867E] shrink-0" />
                        )}
                      </button>
                    );
                  })
                )}
              </div>
            )}

            {/* TAB B: Invite Contacts */}
            {activeListTab === 'invite' && (
              <div className="pbank-surface-card rounded-[24px] divide-y divide-[#DCE0DA] dark:divide-[#272F2A] overflow-hidden">
                {nonPBankContacts.map((b, idx) => {
                  const isInvited = Boolean(invitedIds[b.id]);
                  return (
                    <div
                      key={b.id}
                      className="min-h-[68px] px-4 py-3 flex items-center justify-between gap-3"
                    >
                      <div className="flex items-center gap-3 min-w-0">
                        <RefContactCharacterAvatarSvg
                          index={idx + 6}
                          photoUrl={b.avatarUrl}
                          altText={b.name}
                          className="w-11 h-11 shrink-0"
                        />
                        <div className="min-w-0">
                          <div className="text-[15px] font-extrabold text-[#111512] dark:text-[#F3F5F2] truncate">
                            {b.name}
                          </div>
                          <div
                            dir="ltr"
                            className="text-[12.5px] font-mono-tabular text-[#505A53] dark:text-[#9EA9A1] mt-0.5 text-right"
                          >
                            {toPersianDigits(groupDigitsLTR(b.phone, 4))}
                          </div>
                        </div>
                      </div>

                      <button
                        type="button"
                        onClick={() => {
                          triggerHaptic('success');
                          setInvitedIds((prev) => ({ ...prev, [b.id]: true }));
                        }}
                        className={`h-9 px-3.5 rounded-full text-[12px] font-extrabold transition-colors shrink-0 ${
                          isInvited
                            ? 'bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B]'
                            : 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E]'
                        }`}
                      >
                        {isInvited ? 'دعوت شد ✓' : 'دعوت (+۱۵ ؋)'}
                      </button>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        )}

        {/* =================================================================== */}
        {/* STEP 2: APPLE CASH / REVOLUT FRAMELESS AMOUNT STAGE                 */}
        {/* =================================================================== */}
        {step === 'amount' && selectedRecipient && (
          <div className="flex-1 flex flex-col justify-between">
            {/* Minimal Top Bar with Compact Recipient Identity */}
            <div className="flex items-center justify-between gap-2">
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('light');
                  setStep('recipient');
                }}
                aria-label="بازگشت به مخاطبین"
                className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center active:scale-95 transition-transform"
              >
                <ArrowRight className="w-5 h-5" />
              </button>

              <button
                type="button"
                onClick={() => {
                  triggerHaptic('light');
                  setStep('recipient');
                }}
                className="flex items-center gap-2 px-3 py-1.5 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] min-w-0 max-w-[230px]"
              >
                <PremiumAvatarAura
                  isPremium={isSelectedRecipientPremium}
                  auraColorId={premiumState?.auraColorId || 'gold'}
                  size="sm"
                  showCornerBlueTick={false}
                  isOnline={Boolean(selectedRecipientPresence?.isOnline)}
                  showOnlineDot={false}
                >
                  <RefContactCharacterAvatarSvg
                    index={0}
                    photoUrl={selectedRecipient.avatarUrl}
                    altText={selectedRecipient.name}
                    className="w-7 h-7"
                  />
                </PremiumAvatarAura>
                <span className="text-[13.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2] truncate">
                  {selectedRecipient.name}
                </span>
                <TelegramVerifiedBadgeSvg className="w-3.5 h-3.5 shrink-0" />
              </button>

              <button
                type="button"
                onClick={() => {
                  triggerHaptic('light');
                  onClose();
                }}
                aria-label="بستن"
                className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#505A53] dark:text-[#9EA9A1] flex items-center justify-center active:scale-95 transition-transform"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            {/* Frameless Centered Hero Amount Display (Zero Box Noise) */}
            <div className="my-auto py-6 text-center space-y-3">
              <div className="flex items-baseline justify-center gap-2">
                <span
                  data-testid="send-amount-display"
                  dir="ltr"
                  className={`${amountFontClass} leading-none font-black tabular-nums tracking-tight text-[#111512] dark:text-[#F3F5F2] transition-all duration-150`}
                >
                  {formatAFN(amountNum)}
                </span>
                <span className="text-[18px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                  افغانی
                </span>
              </div>

              {/* Quiet Unboxed Live Dari Words */}
              <div
                data-testid="live-amount-words"
                className="text-[13.5px] font-semibold text-[#505A53] dark:text-[#9EA9A1] min-h-[22px]"
              >
                {amountNum > 0
                  ? `${numberToPersianWords(amountNum)} افغانی`
                  : 'مبلغ انتقال را وارد کنید'}
              </div>

              {/* Clean Unboxed Balance + 1-Tap Send Max */}
              <div className="flex items-center justify-center gap-2 text-[12.5px] pt-1">
                <span className="text-[#505A53] dark:text-[#9EA9A1] font-medium">
                  موجودی: {formatAFN(balance)} افغانی
                </span>
                <span className="text-[#DCE0DA] dark:text-[#272F2A]">·</span>
                <button
                  type="button"
                  data-testid="send-max-chip"
                  onClick={() => {
                    triggerHaptic('selection');
                    setAmountStr(String(safeMaxAFN));
                    setErrorMsg('');
                  }}
                  className="font-extrabold text-[#215928] dark:text-[#A8E66B]"
                >
                  کل موجودی
                </button>
              </div>

              {/* Calm Inline Error */}
              {(!validation.valid || errorMsg) && (
                <p
                  role="alert"
                  className="text-[13px] text-[#B91C1C] dark:text-[#F87171] font-bold pt-1"
                >
                  {errorMsg || validation.errorMessageFa}
                </p>
              )}

              {/* Subtle Optional Note Input */}
              <div className="pt-2 flex justify-center">
                {!showNoteField ? (
                  <button
                    type="button"
                    onClick={() => setShowNoteField(true)}
                    className="h-9 px-3.5 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[12.5px] font-bold text-[#505A53] dark:text-[#9EA9A1] inline-flex items-center gap-1"
                  >
                    <Plus className="w-3.5 h-3.5 text-[#215928] dark:text-[#A8E66B]" />
                    <span>یادداشت</span>
                  </button>
                ) : (
                  <input
                    type="text"
                    autoFocus
                    value={note}
                    onChange={(e) => setNote(e.target.value)}
                    placeholder="بابت... (اختیاری)"
                    aria-label="یادداشت انتقال"
                    className="w-full max-w-[260px] h-10 px-4 rounded-full bg-white dark:bg-[#141816] border border-[#215928]/35 dark:border-[#A8E66B]/35 text-[13px] text-center font-semibold text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#66716A] focus:outline-none"
                  />
                )}
              </div>
            </div>

            {/* Bottom Controls: Quick Chips + Apple Frameless Keypad + Primary CTA */}
            <div className="space-y-4">
              {/* Subtle Quick Amount Pills */}
              <div className="grid grid-cols-4 gap-2">
                {[200, 500, 1000, 5000].map((presetAmt) => {
                  const active = amountNum === presetAmt;
                  return (
                    <button
                      key={presetAmt}
                      type="button"
                      onClick={() => {
                        triggerHaptic('selection');
                        setAmountStr(String(presetAmt));
                        setErrorMsg('');
                      }}
                      className={`h-9.5 rounded-full text-[13px] font-extrabold font-mono-tabular transition-colors ${
                        active
                          ? 'bg-[#111512] dark:bg-[#F3F5F2] text-white dark:text-[#0B0D0C]'
                          : 'bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#505A53] dark:text-[#9EA9A1]'
                      }`}
                    >
                      {formatAFN(presetAmt)}
                    </button>
                  );
                })}
              </div>

              {/* Apple-Style Frameless Tactile Keypad */}
              <div className="grid grid-cols-3 gap-1" dir="ltr">
                {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map((d) => (
                  <button
                    key={d}
                    type="button"
                    onClick={() => handleKeyPress(d)}
                    className="h-13 rounded-2xl active:bg-[#ECEEEB] dark:active:bg-[#1C221F] active:scale-95 text-[24px] font-bold font-mono-tabular text-[#111512] dark:text-[#F3F5F2] transition-all"
                  >
                    {toPersianDigits(d)}
                  </button>
                ))}
                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('light');
                    setAmountStr('0');
                  }}
                  className="h-13 rounded-2xl active:bg-[#ECEEEB] dark:active:bg-[#1C221F] text-[14px] font-bold text-[#505A53] dark:text-[#9EA9A1]"
                >
                  پاک
                </button>
                <button
                  type="button"
                  onClick={() => handleKeyPress('0')}
                  className="h-13 rounded-2xl active:bg-[#ECEEEB] dark:active:bg-[#1C221F] active:scale-95 text-[24px] font-bold font-mono-tabular text-[#111512] dark:text-[#F3F5F2] transition-all"
                >
                  {toPersianDigits('0')}
                </button>
                <button
                  type="button"
                  onClick={handleBackspace}
                  aria-label="حذف رقم"
                  className="h-13 rounded-2xl active:bg-[#ECEEEB] dark:active:bg-[#1C221F] flex items-center justify-center text-[#111512] dark:text-[#F3F5F2]"
                >
                  <Delete className="w-5.5 h-5.5" />
                </button>
              </div>

              <button
                type="button"
                disabled={!validation.valid}
                onClick={handleProceedToReview}
                className="pbank-btn-primary w-full h-[54px] rounded-full disabled:opacity-40 font-black text-[15.5px]"
              >
                ادامه
              </button>
            </div>
          </div>
        )}

        {/* =================================================================== */}
        {/* STEP 3: CALM SYSTEM-2 SECURITY CONFIRMATION                         */}
        {/* =================================================================== */}
        {step === 'review' && selectedRecipient && (
          <div className="flex-1 flex flex-col justify-between">
            <div>
              {/* Minimal Top Bar */}
              <div className="flex items-center justify-between mb-6">
                <button
                  type="button"
                  disabled={isSubmitting}
                  onClick={() => setStep('amount')}
                  aria-label="ویرایش مبلغ"
                  className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center disabled:opacity-40"
                >
                  <ArrowRight className="w-5 h-5" />
                </button>

                <h2 className="text-[17px] font-black tracking-tight">
                  تأیید ارسال پول
                </h2>

                <button
                  type="button"
                  disabled={isSubmitting}
                  onClick={onClose}
                  aria-label="بستن"
                  className="w-11 h-11 rounded-full bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#505A53] dark:text-[#9EA9A1] flex items-center justify-center disabled:opacity-40"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>

              {/* Clean Frameless Recipient + Amount Hero */}
              <div className="text-center space-y-3 mb-7">
                <div className="flex flex-col items-center gap-2">
                  <PremiumAvatarAura
                    isPremium={isSelectedRecipientPremium}
                    auraColorId={premiumState?.auraColorId || 'gold'}
                    size="md"
                    showCornerBlueTick={false}
                  >
                    <RefContactCharacterAvatarSvg
                      index={0}
                      photoUrl={selectedRecipient.avatarUrl}
                      altText={selectedRecipient.name}
                      className="w-14 h-14"
                    />
                  </PremiumAvatarAura>
                  <div>
                    <div className="inline-flex items-center justify-center gap-1.5 text-[16px] font-black text-[#111512] dark:text-[#F3F5F2]">
                      <span>{selectedRecipient.name}</span>
                      <TelegramVerifiedBadgeSvg className="w-4 h-4 shrink-0" />
                    </div>
                    <div
                      dir="ltr"
                      className="text-[13px] font-mono-tabular text-[#505A53] dark:text-[#9EA9A1]"
                    >
                      {toPersianDigits(groupDigitsLTR(selectedRecipient.phone, 4))}
                    </div>
                  </div>
                </div>

                <div className="pt-2 space-y-1">
                  <div className="flex items-baseline justify-center gap-2">
                    <span
                      dir="ltr"
                      className="text-[44px] leading-none font-black tabular-nums tracking-tight text-[#111512] dark:text-[#F3F5F2]"
                    >
                      {formatAFN(amountNum)}
                    </span>
                    <span className="text-[16px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                      افغانی
                    </span>
                  </div>
                  <div className="text-[13.5px] font-semibold text-[#505A53] dark:text-[#9EA9A1]">
                    {numberToPersianWords(amountNum)} افغانی
                  </div>
                </div>
              </div>

              {/* Single Crisp Architectural Details Card */}
              <div className="pbank-surface-card rounded-[24px] divide-y divide-[#DCE0DA] dark:divide-[#272F2A] text-[13.5px]">
                <div className="px-5 py-3.5 flex items-center justify-between gap-2">
                  <span className="text-[#505A53] dark:text-[#9EA9A1]">
                    کارمزد
                  </span>
                  <span className="font-extrabold text-[#215928] dark:text-[#A8E66B]">
                    ۰ افغانی (رایگان)
                  </span>
                </div>

                <div className="px-5 py-3.5 flex items-center justify-between gap-2">
                  <span className="text-[#505A53] dark:text-[#9EA9A1]">
                    بررسی امنیتی حساب
                  </span>
                  <span className="inline-flex items-center gap-1 font-extrabold text-[#215928] dark:text-[#A8E66B]">
                    <ShieldCheck className="w-4 h-4" />
                    <span>تأییدشده</span>
                  </span>
                </div>

                <div className="px-5 py-3.5 flex items-center justify-between gap-2">
                  <span className="text-[#505A53] dark:text-[#9EA9A1]">
                    موجودی پس از ارسال
                  </span>
                  <span className="font-extrabold font-mono-tabular text-[#111512] dark:text-[#F3F5F2]">
                    {formatAFN(balanceAfterTransfer)} افغانی
                  </span>
                </div>

                <div className="px-5 py-3.5 flex items-center justify-between gap-2">
                  <span className="text-[#505A53] dark:text-[#9EA9A1]">
                    شماره شما در رسید
                  </span>
                  <span
                    dir="ltr"
                    className="font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2] text-[12.5px]"
                  >
                    {senderPhonePreview}
                  </span>
                </div>

                {note.trim() && (
                  <div className="px-5 py-3.5 flex items-center justify-between gap-2">
                    <span className="text-[#505A53] dark:text-[#9EA9A1]">
                      یادداشت
                    </span>
                    <span className="font-bold text-[#111512] dark:text-[#F3F5F2] truncate max-w-[200px]">
                      {note.trim()}
                    </span>
                  </div>
                )}
              </div>
            </div>

            {/* Thumb-Zone Security Action + Quiet Undo Guarantee */}
            <div className="space-y-3 pt-6">
              <button
                type="button"
                disabled={isSubmitting || !validation.valid}
                onClick={handleConfirmTransfer}
                className="pbank-btn-primary w-full h-[56px] rounded-full disabled:opacity-60 font-black text-[15.5px] flex items-center justify-center gap-2"
              >
                {isSubmitting ? (
                  <>
                    <Loader2 className="w-5 h-5 animate-spin" />
                    <span>در حال ارسال…</span>
                  </>
                ) : (
                  <>
                    <ShieldCheck className="w-5 h-5" />
                    <span>تأیید و ارسال {formatAFN(amountNum)} افغانی</span>
                  </>
                )}
              </button>

              <p className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9EA9A1] text-center">
                تا ۱۰ ثانیه پس از ارسال امکان لغو رایگان دارید.
              </p>
            </div>
          </div>
        )}

        {/* =================================================================== */}
        {/* STEP 4: APPLE PAY PEAK-END RECEIPT + SLEEK UNIVERSAL 10s UNDO       */}
        {/* =================================================================== */}
        {step === 'receipt' && selectedRecipient && (
          <div className="flex-1 flex flex-col justify-between pt-8">
            {isTransferUndone ? (
              <>
                <div className="my-auto text-center space-y-4">
                  <div className="w-18 h-18 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/14 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center mx-auto">
                    <RotateCcw className="w-8 h-8" />
                  </div>

                  <div className="space-y-1.5">
                    <h2
                      data-testid="undo-confirmed-title"
                      className="text-[20px] font-black text-[#111512] dark:text-[#F3F5F2]"
                    >
                      انتقال لغو شد
                    </h2>
                    <div
                      dir="ltr"
                      className="text-[36px] font-black font-mono-tabular text-[#215928] dark:text-[#A8E66B]"
                    >
                      +{formatAFN(amountNum)} افغانی
                    </div>
                    <p className="text-[14px] font-medium text-[#505A53] dark:text-[#9EA9A1]">
                      مبلغ کامل فوراً به موجودی حساب شما بازگردانده شد.
                    </p>
                  </div>
                </div>

                <div className="space-y-2.5 pt-6">
                  <button
                    type="button"
                    onClick={() => {
                      triggerHaptic('light');
                      onClose();
                    }}
                    className="pbank-btn-primary w-full h-[54px] rounded-full font-black text-[15px]"
                  >
                    بازگشت به خانه
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      triggerHaptic('selection');
                      setIsTransferUndone(false);
                      setStep('amount');
                    }}
                    className="pbank-btn-secondary w-full h-12 rounded-full font-extrabold text-[14px]"
                  >
                    ویرایش مبلغ و ارسال دوباره
                  </button>
                </div>
              </>
            ) : (
              <>
                <div className="space-y-6">
                  {/* Peak-End Success Hero */}
                  <div className="text-center space-y-2.5">
                    <div className="w-16 h-16 rounded-full bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E] flex items-center justify-center mx-auto">
                      <Check className="w-8 h-8" strokeWidth={3} />
                    </div>

                    <div className="space-y-1 pt-1">
                      <div className="text-[15px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                        ارسال شد
                      </div>
                      <div className="flex items-baseline justify-center gap-2">
                        <span
                          dir="ltr"
                          className="text-[42px] leading-none font-black tabular-nums tracking-tight text-[#111512] dark:text-[#F3F5F2]"
                        >
                          {formatAFN(amountNum)}
                        </span>
                        <span className="text-[16px] font-extrabold text-[#505A53] dark:text-[#9EA9A1]">
                          افغانی
                        </span>
                      </div>
                      <p className="text-[14px] font-semibold text-[#505A53] dark:text-[#9EA9A1]">
                        به حساب {selectedRecipient.name} نشست.
                      </p>
                    </div>
                  </div>

                  {/* Sleek Single-Row Universal 10-Second Undo Bar */}
                  {undoSecondsLeft > 0 && (
                    <div
                      data-testid="send-modal-undo-box"
                      className="rounded-[20px] pbank-platinum-card overflow-hidden"
                    >
                      <div className="px-4 py-3 flex items-center justify-between gap-3">
                        <div className="text-right">
                          <div className="text-[13px] font-extrabold text-white">
                            لغو رایگان انتقال
                          </div>
                          <div className="text-[12px] font-mono-tabular text-[#A8E66B]">
                            {toPersianDigits(undoSecondsLeft)} ثانیه فرصت باقی‌مانده
                          </div>
                        </div>

                        <button
                          type="button"
                          data-testid="send-modal-undo-btn"
                          onClick={handleTriggerUndo}
                          className="h-9.5 px-4 rounded-full bg-[#A3E063] hover:bg-[#91D44F] text-[#0E2412] text-[13px] font-black inline-flex items-center gap-1.5 active:scale-95 transition-transform shrink-0"
                        >
                          <RotateCcw className="w-3.5 h-3.5" />
                          <span>لغو فوری</span>
                        </button>
                      </div>
                      <div className="w-full h-[3px] bg-white/12">
                        <div
                          className="h-full bg-[#A8E66B] transition-all duration-700"
                          style={{ width: `${(undoSecondsLeft / 10) * 100}%` }}
                        />
                      </div>
                    </div>
                  )}

                  {/* Official Receipt Details Card */}
                  <div className="pbank-surface-card rounded-[24px] divide-y divide-[#DCE0DA] dark:divide-[#272F2A] text-[13.5px]">
                    <div className="px-5 py-3.5 flex items-center justify-between">
                      <span className="text-[#505A53] dark:text-[#9EA9A1]">
                        گیرنده
                      </span>
                      <span className="font-extrabold inline-flex items-center gap-1.5 text-[#111512] dark:text-[#F3F5F2]">
                        <span>{selectedRecipient.name}</span>
                        <TelegramVerifiedBadgeSvg className="w-3.5 h-3.5 shrink-0" />
                      </span>
                    </div>

                    <div className="px-5 py-3.5 flex items-center justify-between">
                      <span className="text-[#505A53] dark:text-[#9EA9A1]">
                        کارمزد
                      </span>
                      <span className="font-extrabold text-[#215928] dark:text-[#A8E66B]">
                        ۰ افغانی
                      </span>
                    </div>

                    <div className="px-5 py-3.5 flex items-center justify-between">
                      <span className="text-[#505A53] dark:text-[#9EA9A1]">
                        شماره فرستنده
                      </span>
                      <span
                        dir="ltr"
                        className="font-mono-tabular font-bold text-[12.5px] text-[#111512] dark:text-[#F3F5F2]"
                      >
                        {senderPhonePreview}
                      </span>
                    </div>

                    <button
                      type="button"
                      onClick={handleCopyRef}
                      className="w-full px-5 py-3.5 flex items-center justify-between hover:bg-[#F4F5F3]/70 dark:hover:bg-[#1C221F]/60 transition-colors"
                    >
                      <span className="text-[#505A53] dark:text-[#9EA9A1]">
                        کد پیگیری
                      </span>
                      <span className="inline-flex items-center gap-1.5 font-mono-tabular font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        <span dir="ltr">{completedRef}</span>
                        {refCopied ? (
                          <Check className="w-3.5 h-3.5 text-[#215928] dark:text-[#A8E66B]" />
                        ) : (
                          <Copy className="w-3.5 h-3.5 text-[#66716A]" />
                        )}
                      </span>
                    </button>
                  </div>
                </div>

                {/* Bottom Actions */}
                <div className="space-y-2.5 pt-6">
                  <button
                    type="button"
                    onClick={() => {
                      triggerHaptic('light');
                      onClose();
                    }}
                    className="pbank-btn-primary w-full h-[54px] rounded-full font-black text-[15px]"
                  >
                    بازگشت به خانه
                  </button>

                  <button
                    type="button"
                    data-testid="copy-official-receipt-btn"
                    onClick={handleShareOfficialReceipt}
                    className="pbank-btn-secondary w-full h-12 rounded-full font-extrabold text-[14px] flex items-center justify-center gap-2"
                  >
                    {receiptCopied ? (
                      <>
                        <Check className="w-4 h-4 text-[#215928] dark:text-[#A8E66B]" />
                        <span>رسید کپی شد</span>
                      </>
                    ) : (
                      <>
                        <Share2 className="w-4 h-4 text-[#215928] dark:text-[#A8E66B]" />
                        <span>اشتراک‌گذاری رسید</span>
                      </>
                    )}
                  </button>
                </div>
              </>
            )}
          </div>
        )}
      </div>
    </div>
  );
};
