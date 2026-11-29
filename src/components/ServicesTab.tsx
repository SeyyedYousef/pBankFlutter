import React, { useEffect, useState } from 'react';
import {
  ArrowRight,
  BellRing,
  Check,
  ChevronDown,
  ChevronLeft,
  ChevronUp,
  Clipboard,
  Copy,
  Eye,
  FileText,
  HelpCircle,
  Image as ImageIcon,
  Loader2,
  Plus,
  QrCode,
  ScanLine,
  Search,
  ShieldCheck,
  Users,
  X,
} from 'lucide-react';
import {
  detectAfghanOperator,
  formatAFN,
  groupDigitsLTR,
  numberToPersianWords,
  toEnglishDigits,
  toPersianDigits,
  validateAfghanPhone,
  validateTransfer,
  type KycLevel,
  type TransactionRecord,
} from '../utils/pbankLogic';
import {
  AfghanToolDetailView,
  AfghanToolsShowcaseCard,
  type AfghanToolId,
} from './AfghanDailyTools';
import { triggerHaptic } from '../utils/haptics';
import breshnaHeroImg from '../assets/images/breshna_electricity_hero_1795288284971.jpg';

interface ServicesTabProps {
  balance: number;
  kycLevel: KycLevel;
  monthlySpent: number;
  userPhone?: string;
  onExecuteServiceTx: (
    tx: Omit<
      TransactionRecord,
      'id' | 'referenceId' | 'tbTransferId' | 'timestampMs'
    >
  ) => void;
  onOpenReceiveQr?: () => void;
  onSubViewChange?: (isSubView: boolean) => void;
}

type ServiceViewId = 'grid' | 'mobile_credit' | 'electricity_bill';

const CREDIT_PRESETS = [50, 100, 250, 500];

interface ContactEntry {
  id: string;
  nameFa: string;
  operatorFa: string;
  phone: string;
}

const PHONE_CONTACTS: ContactEntry[] = [
  {
    id: 'c1',
    nameFa: 'مادر (خانه)',
    operatorFa: 'اتصالات',
    phone: '0788450900',
  },
  {
    id: 'c2',
    nameFa: 'پدر بزرگوار',
    operatorFa: 'اتوما',
    phone: '0774120800',
  },
  {
    id: 'c3',
    nameFa: 'احمد ولی (برادر)',
    operatorFa: 'افغان بیسیم',
    phone: '0700310200',
  },
  {
    id: 'c4',
    nameFa: 'حاجی عبدالله',
    operatorFa: 'روشن',
    phone: '0799300410',
  },
  {
    id: 'c5',
    nameFa: 'دفتر مرکزی کابل',
    operatorFa: 'سلام',
    phone: '0744210550',
  },
];

const OPERATOR_DOT_COLORS: Record<string, string> = {
  roshan: '#E11D48',
  etisalat: '#65A30D',
  awcc: '#2563EB',
  atoma: '#1D4ED8',
  salaam: '#0284C7',
};

const MOBILE_CREDIT_FAQS = [
  {
    q: 'چگونه کریدت موبایل به شماره دلخواه ارسال می‌شود؟',
    a: 'شماره موبایل را وارد کنید یا از دکمه «مخاطبین» انتخاب نمایید. پی‌بانک شرکت مخابراتی (روشن، اتصالات، افغان بیسیم، اتوما یا سلام) را به‌صورت خودکار تشخیص داده و کریدت را بلافاصله به سیم‌کارت ارسال می‌کند.',
  },
  {
    q: 'چرا هنگام خرید ۱۰۰ افغانی کریدت، ۹۰ افغانی به سیم‌کارت می‌رسد؟',
    a: 'طبق مقررات رسمی ۱۰٪ محصول خدمات مخابراتی در افغانستان، شبکه‌های مخابراتی ۱۰٪ مالیات دولتی را روی سیم‌کارت کسر می‌کنند و پی‌بانک هیچ کارمزد اضافی دریافت نمی‌کند.',
  },
  {
    q: 'آیا خرید کریدت در پی‌بانک کارمزد اضافی دارد؟',
    a: 'خیر؛ کریدت به نرخ رسمی و با کارمزد صفر (بدون اضافه‌ستانی دکان‌ها) ارسال می‌شود.',
  },
];

const BRESHNA_FAQS = [
  {
    q: 'چگونه بدون تایپ کردن شماره، بل برق برشنا را پرداخت کنم؟',
    a: 'روی دکمه «اسکن کیوآر» بزنید و کمره را مقابل کد کیوآر پایین برگه بل کاغذی برشنا بگیرید تا شماره بل، مشخصات مشترک و مبلغ قابل تادیه خودکار وارد شود.',
  },
  {
    q: 'دریافت خودکار بل برق ماهانه در اپ چگونه کار می‌کند؟',
    a: 'با یک‌بار ثبت یا اسکن میتر و روشن بودن «دریافت خودکار ماهانه»، در هر دوره میترخوانی جدید برگه بل برق مستقیماً داخل پی‌بانک دریافت و قابل مشاهده می‌شود.',
  },
  {
    q: 'کدام شماره روی برگه بل کاغذی برای استعلام کافی است؟',
    a: 'می‌توانید «نمبر بل»، «نمبر اشتراک» (مانند ۱۳۶۴۷۸) یا «نمبر میتر» (مانند ۱۶۷۴۲۹۶۷) را وارد نمایید.',
  },
];

export interface AuthenticDabsBill {
  id: string;
  shortTitleFa: string;
  billNumberFa: string;
  cycleFa: string;
  issueDateFa: string;
  dueDateFa: string;
  meterNo: string;
  tariffTypeFa: string;
  provinceFa: string;
  prevAccountNo: string;
  subscriptionNo: string;
  customerNameFa: string;
  fatherNameFa: string;
  addressFa: string;
  junctionFa: string;
  currReadingDateFa: string;
  currReadingKwh: number;
  prevReadingDateFa: string;
  prevReadingKwh: number;
  totalKwh: number;
  tier1KwhSummary: string;
  tier1RateFa: string;
  tier1AmountAFN: number;
  tier2KwhSummary: string;
  tier2RateFa: string;
  tier2AmountAFN: number;
  tier3KwhSummary: string;
  tier3RateFa: string;
  tier3AmountAFN: number;
  energySubtotalAFN: number;
  bankCommissionAFN: number;
  stationeryFeeAFN: number;
  miscTotalAFN: number;
  arrearsAFN: number;
  totalPayableAFN: number;
  amountWordsFa: string;
  autoMonthlyReceive: boolean;
  isPaid?: boolean;
}

const INITIAL_DABS_BILLS: AuthenticDabsBill[] = [
  {
    id: 'qala-alimardan',
    shortTitleFa: 'منزل · کابل',
    billNumberFa: '۱۰۱۶۱۱۹۱۴۰۵۰۲۲۰۰۱۲۰۶۰۶۷۷',
    cycleFa: 'دوره ۰۲ (ثور ۱۴۰۵)',
    issueDateFa: '۱۴۰۵-۰۳-۱۴',
    dueDateFa: '۱۴۰۵-۰۳-۲۸',
    meterNo: '16742967',
    tariffTypeFa: 'تعمیر (مسکونی)',
    provinceFa: 'کابل',
    prevAccountNo: '100110717 / 060801993',
    subscriptionNo: '136478',
    customerNameFa: 'حسین',
    fatherNameFa: 'مرزا حسین',
    addressFa: 'برج برق قلعه علیمردان، کوچه قلعه عین‌الله',
    junctionFa: 'جنکشن-6',
    currReadingDateFa: '۱۴۰۵-۰۲-۳۱',
    currReadingKwh: 25890,
    prevReadingDateFa: '۱۴۰۵-۰۲-۰۱',
    prevReadingKwh: 25642,
    totalKwh: 248,
    tier1KwhSummary: '۰ - ۱۰۰ کیلووات ساعت',
    tier1RateFa: '۲.۵۰',
    tier1AmountAFN: 250,
    tier2KwhSummary: '۱۰۱ - ۲۰۰ کیلووات ساعت',
    tier2RateFa: '۳.۷۵',
    tier2AmountAFN: 375,
    tier3KwhSummary: '۲۰۱ - ۳۵۰ کیلووات ساعت',
    tier3RateFa: '۶.۲۵',
    tier3AmountAFN: 300,
    energySubtotalAFN: 925,
    bankCommissionAFN: 15,
    stationeryFeeAFN: 10,
    miscTotalAFN: 25,
    arrearsAFN: 0,
    totalPayableAFN: 950,
    amountWordsFa: 'نُه صد و پنجاه افغانی',
    autoMonthlyReceive: true,
    isPaid: false,
  },
  {
    id: 'shahr-e-naw',
    shortTitleFa: 'دفتر · شهرنو',
    billNumberFa: '۱۰۱۶۱۱۹۱۴۰۵۰۲۲۰۰۱۹۸۴۱۲۱۰',
    cycleFa: 'دوره ۰۲ (ثور ۱۴۰۵)',
    issueDateFa: '۱۴۰۵-۰۳-۱۵',
    dueDateFa: '۱۴۰۵-۰۳-۲۹',
    meterNo: '40918273',
    tariffTypeFa: 'رهتشی / دفتر',
    provinceFa: 'کابل',
    prevAccountNo: '100249810 / 060912400',
    subscriptionNo: '249810',
    customerNameFa: 'یوسف معتمدی',
    fatherNameFa: 'محمد کریم',
    addressFa: 'شهرنو، سرک حنظله بادغیسی، پلاک ۱۴',
    junctionFa: 'جنکشن-4',
    currReadingDateFa: '۱۴۰۵-۰۲-۳۱',
    currReadingKwh: 12705,
    prevReadingDateFa: '۱۴۰۵-۰۲-۰۱',
    prevReadingKwh: 12420,
    totalKwh: 285,
    tier1KwhSummary: '۰ - ۱۰۰ کیلووات ساعت',
    tier1RateFa: '۲.۵۰',
    tier1AmountAFN: 250,
    tier2KwhSummary: '۱۰۱ - ۲۰۰ کیلووات ساعت',
    tier2RateFa: '۳.۷۵',
    tier2AmountAFN: 375,
    tier3KwhSummary: '۲۰۱ - ۳۵۰ کیلووات ساعت',
    tier3RateFa: '۶.۲۵',
    tier3AmountAFN: 531,
    energySubtotalAFN: 1156,
    bankCommissionAFN: 15,
    stationeryFeeAFN: 9,
    miscTotalAFN: 24,
    arrearsAFN: 0,
    totalPayableAFN: 1180,
    amountWordsFa: 'یک هزار و یک صد و هشتاد افغانی',
    autoMonthlyReceive: true,
    isPaid: false,
  },
];

// Clean crisp vector Afghanistan Flag (no Windows "AF" fallback)
const AfghanistanFlagMini: React.FC = () => (
  <svg
    className="w-5 h-3.5 rounded-[3px] shrink-0 shadow-2xs"
    viewBox="0 0 24 16"
    fill="none"
    aria-hidden="true"
  >
    <rect x="0" y="0" width="8" height="16" fill="#18181B" />
    <rect x="8" y="0" width="8" height="16" fill="#DC2626" />
    <rect x="16" y="0" width="8" height="16" fill="#16A34A" />
    <circle cx="12" cy="8" r="2.1" fill="#FDE047" opacity="0.92" />
  </svg>
);

export const ServicesTab: React.FC<ServicesTabProps> = ({
  balance,
  kycLevel,
  monthlySpent,
  onExecuteServiceTx,
  onSubViewChange,
}) => {
  const [activeView, setActiveView] = useState<ServiceViewId>('grid');
  const [activeAfghanTool, setActiveAfghanTool] =
    useState<AfghanToolId | null>(null);

  useEffect(() => {
    onSubViewChange?.(activeView !== 'grid' || activeAfghanTool !== null);
  }, [activeView, activeAfghanTool, onSubViewChange]);

  // ---------------------------------------------------------------------------
  // 1. MOBILE CREDIT STATES
  // ---------------------------------------------------------------------------
  const [phone, setPhone] = useState('0799123456');
  const [selectedContactName, setSelectedContactName] = useState<string>('');
  const [showContactsSheet, setShowContactsSheet] = useState<boolean>(false);
  const [contactSearch, setContactSearch] = useState<string>('');
  const [baseCreditAmount, setBaseCreditAmount] = useState<number>(100);
  const [creditInputText, setCreditInputText] = useState<string>('100');
  const [openCreditFaqIdx, setOpenCreditFaqIdx] = useState<number | null>(null);

  // ---------------------------------------------------------------------------
  // 2. BRESHNA (DABS) STATES
  // ---------------------------------------------------------------------------
  const [dabsBills, setDabsBills] =
    useState<AuthenticDabsBill[]>(INITIAL_DABS_BILLS);
  const [selectedBillId, setSelectedBillId] =
    useState<string>('qala-alimardan');
  const [breshnaMode, setBreshnaMode] = useState<'saved' | 'new'>('saved');
  const [billLookupQuery, setBillLookupQuery] = useState<string>('');
  const [showQrScannerModal, setShowQrScannerModal] = useState<boolean>(false);
  const [showFullBillModal, setShowFullBillModal] = useState<boolean>(false);
  const [billModalTab, setBillModalTab] = useState<'photo' | 'table'>('photo');
  const [openBreshnaFaqIdx, setOpenBreshnaFaqIdx] = useState<number | null>(
    null
  );

  // Shared Receipt, Intentional Friction Confirmation & Feedback (Laws 2, 7, 9)
  const [errorMessage, setErrorMessage] = useState('');
  const [copiedRef, setCopiedRef] = useState(false);
  const [isSubmittingPayment, setIsSubmittingPayment] = useState(false);
  const [pendingConfirm, setPendingConfirm] = useState<{
    amount: number;
    counterpartyName: string;
    recipientLineFa: string;
    recipientCodeLtr?: string;
    detailLineFa?: string;
    description: string;
    shariaLabelFa: string;
    receiptTitle: string;
    receiptSubtitle: string;
    extraLineFa?: string;
    dabsBillNo?: string;
    markBillPaidId?: string;
    txType: 'mobile_topup' | 'merchant_payment';
    requireValidPhone?: boolean;
  } | null>(null);
  const [doneReceipt, setDoneReceipt] = useState<{
    title: string;
    subtitle: string;
    amount: number;
    refCode: string;
    extraLineFa?: string;
    dabsBillNo?: string;
  } | null>(null);

  const normalizedPhoneDigits = (() => {
    const raw = toEnglishDigits(phone).replace(/\D/g, '');
    if (raw.startsWith('7')) {
      return `0${raw.slice(0, 9)}`;
    }
    return raw.slice(0, 10);
  })();

  const operator = detectAfghanOperator(normalizedPhoneDigits);
  const phoneCheck = validateAfghanPhone(normalizedPhoneDigits);

  const subscriberDisplay = (() => {
    const sub = normalizedPhoneDigits.startsWith('0')
      ? normalizedPhoneDigits.slice(1)
      : normalizedPhoneDigits;
    const p1 = sub.slice(0, 3);
    const p2 = sub.slice(3, 6);
    const p3 = sub.slice(6, 9);
    return [p1, p2, p3].filter(Boolean).join(' ');
  })();

  const payableCreditAFN = baseCreditAmount;

  const activeBreshnaBill =
    dabsBills.find((b) => b.id === selectedBillId) || dabsBills[0];

  const unpaidBillsCount = dabsBills.filter((b) => !b.isPaid).length;

  const openService = (view: ServiceViewId) => {
    setErrorMessage('');
    setDoneReceipt(null);
    setPendingConfirm(null);
    setIsSubmittingPayment(false);
    setShowContactsSheet(false);
    setShowQrScannerModal(false);
    setShowFullBillModal(false);
    setBreshnaMode('saved');
    setActiveView(view);
  };

  const handleSmartPastePhone = async () => {
    try {
      if (navigator.clipboard?.readText) {
        const text = await navigator.clipboard.readText();
        const digits = toEnglishDigits(text).replace(/\D/g, '');
        if (digits.length >= 9) {
          const clean = digits.startsWith('93')
            ? `0${digits.slice(2, 11)}`
            : digits.startsWith('0')
              ? digits.slice(0, 10)
              : `0${digits.slice(0, 9)}`;
          setPhone(clean);
          setSelectedContactName('');
          setErrorMessage('');
        }
      }
    } catch {
      // Clipboard permission unavailable
    }
  };

  const handleSmartPasteBill = async () => {
    try {
      if (navigator.clipboard?.readText) {
        const text = await navigator.clipboard.readText();
        const digits = toEnglishDigits(text).replace(/\D/g, '');
        if (digits.length >= 5) {
          setBillLookupQuery(digits);
          setErrorMessage('');
        }
      }
    } catch {
      // Clipboard permission unavailable
    }
  };

  const handleOpenContactsPicker = async () => {
    const nav = navigator as Navigator & {
      contacts?: {
        select: (
          props: string[],
          opts: { multiple: boolean }
        ) => Promise<{ name?: string[]; tel?: string[] }[]>;
      };
    };
    if (nav.contacts && typeof nav.contacts.select === 'function') {
      try {
        const picked = await nav.contacts.select(['name', 'tel'], {
          multiple: false,
        });
        if (picked && picked.length > 0 && picked[0].tel?.[0]) {
          const rawTel = toEnglishDigits(picked[0].tel[0]).replace(/\D/g, '');
          const cleanNine = rawTel.slice(-9);
          if (cleanNine.length === 9) {
            setPhone(`0${cleanNine}`);
            setSelectedContactName(picked[0].name?.[0] || '');
            setErrorMessage('');
            return;
          }
        }
      } catch {
        // Fallback to in-app contact sheet
      }
    }
    setContactSearch('');
    setShowContactsSheet(true);
  };

  // Law 9: Validate first, then open Thumb-Zone Final Confirmation Bottom Sheet (no immediate irreversible execution)
  const requestPaymentConfirmation = (params: {
    amount: number;
    counterpartyName: string;
    recipientLineFa: string;
    recipientCodeLtr?: string;
    detailLineFa?: string;
    description: string;
    shariaLabelFa: string;
    receiptTitle: string;
    receiptSubtitle: string;
    extraLineFa?: string;
    dabsBillNo?: string;
    markBillPaidId?: string;
    txType: 'mobile_topup' | 'merchant_payment';
    requireValidPhone?: boolean;
  }) => {
    setErrorMessage('');

    if (kycLevel < 2) {
      triggerHaptic('warning');
      onExecuteServiceTx({
        type: params.txType,
        direction: 'out',
        amount: params.amount,
        fee: 0,
        counterpartyName: params.counterpartyName,
        shariaContract: 'Wakalah',
        shariaLabelFa: params.shariaLabelFa,
        status: 'completed',
        description: params.description,
        createdAt: 'همین الان',
        amlScore: 2,
      });
      return;
    }

    if (params.requireValidPhone && !phoneCheck.valid) {
      setErrorMessage(
        phoneCheck.errorFa || 'شماره موبایل معتبر نیست (مثال: ۰۷۹۹۱۲۳۴۵۶).'
      );
      return;
    }

    const validation = validateTransfer({
      amount: params.amount,
      balance,
      kycLevel,
      monthlySpent,
      txType: params.txType,
    });

    if (!validation.valid) {
      setErrorMessage(validation.errorMessageFa || 'موجودی حساب کافی نیست.');
      return;
    }

    setPendingConfirm(params);
  };

  // Law 9: Double-Submit-Locked Execution after Final Review
  const commitConfirmedPayment = () => {
    if (!pendingConfirm || isSubmittingPayment) return;
    const params = pendingConfirm;
    setIsSubmittingPayment(true);

    setTimeout(() => {
      const refCode = `PB-${Math.floor(100000 + Math.random() * 900000)}`;

      onExecuteServiceTx({
        type: params.txType,
        direction: 'out',
        amount: params.amount,
        fee: 0,
        counterpartyName: params.counterpartyName,
        counterpartyPhone: params.requireValidPhone
          ? phoneCheck.formatted
          : undefined,
        provider: params.requireValidPhone
          ? operator.nameEn || 'Telecom'
          : 'DABS',
        shariaContract: 'Wakalah',
        shariaLabelFa: params.shariaLabelFa,
        status: 'completed',
        description: params.description,
        createdAt: 'همین الان',
        amlScore: 2,
      });

      if (params.markBillPaidId) {
        setDabsBills((prev) =>
          prev.map((bill) =>
            bill.id === params.markBillPaidId ? { ...bill, isPaid: true } : bill
          )
        );
      }

      setIsSubmittingPayment(false);
      setPendingConfirm(null);
      setDoneReceipt({
        title: params.receiptTitle,
        subtitle: params.receiptSubtitle,
        amount: params.amount,
        refCode,
        extraLineFa: params.extraLineFa,
        dabsBillNo: params.dabsBillNo,
      });
    }, 300);
  };

  const handleToggleAutoMonthlyBill = (billId: string) => {
    setDabsBills((prev) =>
      prev.map((b) =>
        b.id === billId
          ? { ...b, autoMonthlyReceive: !b.autoMonthlyReceive }
          : b
      )
    );
  };

  const handleQueryBillByNumber = () => {
    const clean = toEnglishDigits(billLookupQuery).replace(/\D/g, '');
    if (!clean) {
      setBillModalTab('photo');
      setShowFullBillModal(true);
      return;
    }
    if (clean.length < 5) {
      setErrorMessage(
        'شماره بل، نمبر اشتراک (مانند ۱۳۶۴۷۸) یا میتر را وارد کنید.'
      );
      return;
    }
    setErrorMessage('');
    const existing = dabsBills.find(
      (b) =>
        b.subscriptionNo === clean ||
        b.meterNo === clean ||
        clean.includes(b.subscriptionNo) ||
        clean.includes(b.meterNo)
    );
    if (existing) {
      setSelectedBillId(existing.id);
    } else {
      const subCode = clean.slice(0, 6);
      const meterCode = clean.length >= 8 ? clean.slice(0, 8) : `${clean}92`.slice(0, 8);
      const dynamicTotal = 680 + (Number(subCode.slice(-2)) % 9) * 45;
      const newBillId = `custom-${subCode}`;
      const newBill: AuthenticDabsBill = {
        id: newBillId,
        shortTitleFa: `اشتراک ${toPersianDigits(subCode)}`,
        billNumberFa: toPersianDigits(`1016119140502200${subCode}77`),
        cycleFa: 'دوره ۰۲ (ثور ۱۴۰۵)',
        issueDateFa: '۱۴۰۵-۰۳-۱۵',
        dueDateFa: '۱۴۰۵-۰۳-۲۹',
        meterNo: meterCode,
        tariffTypeFa: 'تعمیر (مسکونی)',
        provinceFa: 'کابل',
        prevAccountNo: `100${subCode} / 060801993`,
        subscriptionNo: subCode,
        customerNameFa: 'مشترک برشنا',
        fatherNameFa: 'کابل مرکزی',
        addressFa: 'کابل، ناحیه ثبت‌شده در سامانه برشنا',
        junctionFa: 'جنکشن-3',
        currReadingDateFa: '۱۴۰۵-۰۲-۳۱',
        currReadingKwh: 14220,
        prevReadingDateFa: '۱۴۰۵-۰۲-۰۱',
        prevReadingKwh: 14030,
        totalKwh: 190,
        tier1KwhSummary: '۰ - ۱۰۰ کیلووات ساعت',
        tier1RateFa: '۲.۵۰',
        tier1AmountAFN: 250,
        tier2KwhSummary: '۱۰۱ - ۲۰۰ کیلووات ساعت',
        tier2RateFa: '۳.۷۵',
        tier2AmountAFN: dynamicTotal - 275,
        tier3KwhSummary: '۲۰۱ - ۳۵۰ کیلووات ساعت',
        tier3RateFa: '۶.۲۵',
        tier3AmountAFN: 0,
        energySubtotalAFN: dynamicTotal - 25,
        bankCommissionAFN: 15,
        stationeryFeeAFN: 10,
        miscTotalAFN: 25,
        arrearsAFN: 0,
        totalPayableAFN: dynamicTotal,
        amountWordsFa: `${numberToPersianWords(dynamicTotal)} افغانی`,
        autoMonthlyReceive: true,
        isPaid: false,
      };
      setDabsBills((prev) => [newBill, ...prev]);
      setSelectedBillId(newBillId);
    }
    setBillLookupQuery('');
    setBreshnaMode('saved');
  };

  // ============================================================================
  // VIEW 0: AFGHAN DAILY TOOLS HUB (`ابزارهای پیشگام`)
  // ============================================================================
  if (activeAfghanTool !== null) {
    return (
      <AfghanToolDetailView
        activeTool={activeAfghanTool}
        onSelectTool={(toolId) => setActiveAfghanTool(toolId)}
        onBackToServices={() => setActiveAfghanTool(null)}
      />
    );
  }

  // ============================================================================
  // VIEW 1: SERVICES HUB (`activeView === 'grid'`)
  // Uses real photographic previews for Mobile Credit & Breshna Electricity Bill
  // ============================================================================
  if (activeView === 'grid') {
    return (
      <div className="pt-4 space-y-4">
        <div className="flex items-center justify-between px-0.5">
          <h1 className="text-[22px] font-black text-[#111512] dark:text-[#F3F5F2] tracking-tight">
            پرداخت و خدمات
          </h1>
        </div>

        {/* 1. TOP SECTION: AFGHAN DAILY TOOLS */}
        <AfghanToolsShowcaseCard
          onSelectTool={(toolId) => {
            triggerHaptic('selection');
            setActiveAfghanTool(toolId);
          }}
        />

        {/* 2. PHOTOGRAPHIC SERVICE CARDS: ۱. کریدیت موبایل | ۲. صرفیه برق برشنا */}
        <div className="space-y-3">
          {/* Card 1: کریدیت موبایل (Real 5 Afghan Credit Cards Photo Preview) */}
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              openService('mobile_credit');
            }}
            className="w-full rounded-[24px] p-3.5 pbank-surface-card hover:bg-[#FAFBF9] dark:hover:bg-[#191F1C] active:scale-[0.99] flex items-center justify-between gap-3.5 text-right transition-all focus:outline-none"
          >
            <div className="flex items-center gap-3.5 min-w-0">
              <div className="w-[72px] h-[58px] rounded-[16px] overflow-hidden bg-[#ECEEEB] dark:bg-[#1C221F] shrink-0 border border-[#DCE0DA] dark:border-[#272F2A]">
                <img
                  src="/assets/real-credit-cards-hero.png"
                  alt="کارت‌های کریدیت موبایل افغانستان"
                  className="w-full h-full object-cover object-center scale-110"
                />
              </div>

              <div className="min-w-0 space-y-1">
                <div className="text-[16px] font-black text-[#111512] dark:text-[#F3F5F2] tracking-tight">
                  کریدیت موبایل
                </div>
                <div className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9EA9A1] truncate">
                  روشن · اتصالات · بیسیم · اتوما · سلام
                </div>
              </div>
            </div>

            <ChevronLeft className="w-4.5 h-4.5 text-[#66716A] shrink-0" />
          </button>

          {/* Card 2: صرفیه برق برشنا (Real Breshna Paper Bill Photo Preview) */}
          <button
            type="button"
            onClick={() => {
              triggerHaptic('selection');
              openService('electricity_bill');
            }}
            className="w-full rounded-[24px] p-3.5 pbank-surface-card hover:bg-[#FAFBF9] dark:hover:bg-[#191F1C] active:scale-[0.99] flex items-center justify-between gap-3.5 text-right transition-all focus:outline-none"
          >
            <div className="flex items-center gap-3.5 min-w-0">
              <div className="w-[72px] h-[58px] rounded-[16px] overflow-hidden bg-[#ECEEEB] dark:bg-[#1C221F] shrink-0 border border-[#DCE0DA] dark:border-[#272F2A]">
                <img
                  src={breshnaHeroImg}
                  alt="میتر هوشمند و برگه بل برق برشنا"
                  referrerPolicy="no-referrer"
                  className="w-full h-full object-cover object-center"
                />
              </div>

              <div className="min-w-0 space-y-1">
                <div className="text-[16px] font-black text-[#111512] dark:text-[#F3F5F2] tracking-tight">
                  صرفیه برق برشنا
                </div>
                <div className="text-[12.5px] font-medium text-[#505A53] dark:text-[#9EA9A1] truncate">
                  {unpaidBillsCount > 0
                    ? `${toPersianDigits(unpaidBillsCount)} بل جدید · اسکن کیوآر و پرداخت`
                    : 'اسکن کیوآر و دریافت خودکار بل ماهانه'}
                </div>
              </div>
            </div>

            <ChevronLeft className="w-4.5 h-4.5 text-[#66716A] shrink-0" />
          </button>
        </div>
      </div>
    );
  }

  // ============================================================================
  // VIEW 2: MINIMAL OFFICIAL RECEIPT (`رسید رسمی پی‌بانک`)
  // ============================================================================
  if (doneReceipt) {
    return (
      <div className="pt-4 space-y-4">
        <div className="pbank-surface-card rounded-[28px] p-6 text-center space-y-4">
          <div className="w-15 h-15 rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/16 text-[#215928] dark:text-[#A8E66B] flex items-center justify-center mx-auto">
            <Check className="w-7.5 h-7.5" strokeWidth={2.6} />
          </div>

          <div>
            <h2 className="text-[18px] font-black text-[#111512] dark:text-[#F3F5F2]">
              {doneReceipt.title}
            </h2>
            <p className="text-[13px] text-[#505A53] dark:text-[#9EA9A1] mt-1">
              {doneReceipt.subtitle}
            </p>
          </div>

          <div className="py-4 px-4 rounded-[20px] bg-[#ECEEEB] dark:bg-[#1C221F] space-y-1">
            <div className="text-[30px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] leading-none">
              {formatAFN(doneReceipt.amount)}{' '}
              <span className="text-sm font-extrabold text-[#215928] dark:text-[#A8E66B]">
                افغانی
              </span>
            </div>
            <div className="text-[12px] font-bold text-[#215928] dark:text-[#A8E66B]">
              تسویه فوری · کارمزد پی‌بانک: ۰ افغانی
            </div>
          </div>

          <div className="pt-2 border-t border-[#ECEEEB] dark:border-[#202723] space-y-2.5 text-[13px]">
            <div className="flex items-center justify-between">
              <span className="text-[#505A53] dark:text-[#9EA9A1]">
                کد پیگیری
              </span>
              <span
                className="font-mono-tabular font-extrabold text-[#111512] dark:text-[#F3F5F2]"
                dir="ltr"
              >
                {doneReceipt.refCode}
              </span>
            </div>
            {doneReceipt.dabsBillNo && (
              <div className="flex items-center justify-between">
                <span className="text-[#505A53] dark:text-[#9EA9A1]">
                  نمبر اشتراک برشنا
                </span>
                <span
                  className="font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2]"
                  dir="ltr"
                >
                  {doneReceipt.dabsBillNo}
                </span>
              </div>
            )}
            {doneReceipt.extraLineFa && (
              <div className="flex items-center justify-between">
                <span className="text-[#505A53] dark:text-[#9EA9A1]">
                  جزئیات
                </span>
                <span className="font-bold text-[#111512] dark:text-[#F3F5F2]">
                  {doneReceipt.extraLineFa}
                </span>
              </div>
            )}
            <div className="flex items-center justify-between">
              <span className="text-[#505A53] dark:text-[#9EA9A1]">
                موجودی باقی‌مانده
              </span>
              <span className="font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2]">
                {formatAFN(balance)} افغانی
              </span>
            </div>
          </div>

          <div className="grid grid-cols-2 gap-2.5 pt-2">
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                if (navigator.clipboard) {
                  navigator.clipboard
                    .writeText(doneReceipt.refCode)
                    .catch(() => {});
                }
                setCopiedRef(true);
                setTimeout(() => setCopiedRef(false), 1800);
              }}
              className="h-12 rounded-full pbank-btn-secondary text-[13px] font-extrabold flex items-center justify-center gap-1.5"
            >
              <Copy className="w-3.5 h-3.5 text-[#215928] dark:text-[#A8E66B]" />
              <span>{copiedRef ? 'کپی شد' : 'کپی کد پیگیری'}</span>
            </button>

            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                setDoneReceipt(null);
                setActiveView('grid');
              }}
              className="h-12 rounded-full pbank-btn-primary font-extrabold text-[13px]"
            >
              بازگشت به خدمات
            </button>
          </div>
        </div>
      </div>
    );
  }

  // ============================================================================
  // VIEW 3: FULL-BLEED PHOTOGRAPHIC & ULTRA-MINIMAL SUB-VIEWS
  // ============================================================================
  return (
    <div className="space-y-4">
      {/* =================================================================== */}
      {/* 1) MOBILE CREDIT (`کریدیت موبایل`)                                   */}
      {/* Full-bleed real 5 Afghan credit cards photo hero + minimal flow     */}
      {/* =================================================================== */}
      {activeView === 'mobile_credit' && (
        <div className="space-y-4">
          {/* Edge-to-Edge Real Photo Hero Banner with Floating Back Button */}
          <div className="relative -mx-5 -mt-1 overflow-hidden">
            <img
              src="/assets/real-credit-cards-hero.png"
              alt="کارت‌های کریدیت شبکه‌های مخابراتی افغانستان"
              className="w-full h-[210px] object-cover object-center select-none"
            />
            {/* Seamless Bottom Blend into Light/Dark Platinum Canvas */}
            <div className="absolute inset-x-0 bottom-0 h-14 bg-gradient-to-t from-[#F4F5F3] dark:from-[#0B0D0C] to-transparent pointer-events-none" />

            {/* Floating Translucent Back Button (44x44px touch target) */}
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                setActiveView('grid');
              }}
              className="absolute top-4 right-4 w-11 h-11 rounded-full bg-white/90 dark:bg-[#141816]/85 backdrop-blur-md border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center shadow-sm active:scale-95 transition-transform"
              aria-label="بازگشت به خدمات"
            >
              <ArrowRight className="w-5 h-5" />
            </button>
          </div>

          {/* Minimal Centered Title & 1-Line Subtitle */}
          <div className="text-center space-y-1 -mt-2">
            <h1 className="text-[22px] font-black text-[#111512] dark:text-[#F3F5F2] tracking-tight">
              خرید کریدیت موبایل
            </h1>
            <p className="text-[13px] text-[#505A53] dark:text-[#9EA9A1]">
              ارسال مستقیم به تمام شبکه‌های مخابراتی افغانستان بدون کارمزد
            </p>
          </div>

          <form
            onSubmit={(e) => {
              e.preventDefault();
              triggerHaptic('medium');
              const opLabel = operator.nameFa || 'موبایل';

              requestPaymentConfirmation({
                amount: payableCreditAFN,
                counterpartyName: `کریدیت ${opLabel}`,
                recipientLineFa: selectedContactName
                  ? `${selectedContactName} (${opLabel})`
                  : `سیم‌کارت ${opLabel}`,
                recipientCodeLtr: phoneCheck.formatted,
                detailLineFa: `ارسال مستقیم کریدت شبکه ${opLabel} · کارمزد ۰ افغانی`,
                description: `خرید کریدت شماره ${toPersianDigits(phoneCheck.formatted)}`,
                shariaLabelFa: 'خرید کریدت موبایل',
                receiptTitle: 'کریدت موبایل ارسال شد',
                receiptSubtitle: `${opLabel} · ${toPersianDigits(phoneCheck.formatted)}`,
                extraLineFa: `ارسال مستقیم روی سیم‌کارت ${opLabel}`,
                txType: 'mobile_topup',
                requireValidPhone: true,
              });
            }}
            className="space-y-3.5"
          >
            {/* Surface 1: Clean Phone Input + Contacts Picker */}
            <div className="rounded-[24px] p-4 pbank-surface-card space-y-2.5">
              <div className="flex items-center justify-between text-[13px]">
                <div className="flex items-center gap-1.5 min-w-0">
                  <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                    شماره موبایل
                  </span>
                  {operator.nameFa && (
                    <span className="inline-flex items-center gap-1 text-[12px] font-extrabold text-[#505A53] dark:text-[#9EA9A1]">
                      <span
                        className="w-2 h-2 rounded-full shrink-0"
                        style={{
                          backgroundColor:
                            OPERATOR_DOT_COLORS[operator.id || ''] || '#215928',
                        }}
                      />
                      {operator.nameFa}
                    </span>
                  )}
                  {selectedContactName && (
                    <span className="text-[12px] text-[#505A53] truncate">
                      · {selectedContactName}
                    </span>
                  )}
                </div>

                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('light');
                    handleOpenContactsPicker();
                  }}
                  className="inline-flex items-center gap-1 text-[12.5px] font-extrabold text-[#215928] dark:text-[#A8E66B] shrink-0 active:opacity-75"
                >
                  <Users className="w-3.5 h-3.5" />
                  <span>انتخاب از مخاطبین</span>
                </button>
              </div>

              <div
                className="w-full h-14 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] border-[1.5px] border-transparent focus-within:border-[#215928] dark:focus-within:border-[#A8E66B] focus-within:bg-white dark:focus-within:bg-[#141816] px-3.5 flex items-center transition-all"
                dir="ltr"
              >
                <div className="flex items-center gap-2 pr-3 border-r border-[#DCE0DA] dark:border-[#272F2A] shrink-0 select-none">
                  <AfghanistanFlagMini />
                  <span className="text-[15.5px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]">
                    +93
                  </span>
                </div>
                <input
                  id="credit-phone-input"
                  type="tel"
                  dir="ltr"
                  value={subscriberDisplay}
                  onChange={(e) => {
                    const raw = toEnglishDigits(e.target.value).replace(
                      /\D/g,
                      ''
                    );
                    if (!raw) {
                      setPhone('');
                    } else if (raw.startsWith('0')) {
                      setPhone(raw.slice(0, 10));
                    } else {
                      setPhone(`0${raw.slice(0, 9)}`);
                    }
                    setSelectedContactName('');
                    setErrorMessage('');
                  }}
                  placeholder="799 123 456"
                  className="w-full min-w-0 flex-1 bg-transparent pl-3 text-[18px] font-black font-mono-tabular tracking-[0.06em] text-left text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#9EA9A1] focus:outline-none"
                />
                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('light');
                    handleSmartPastePhone();
                  }}
                  aria-label="چسباندن شماره از کلیپ‌بورد"
                  className="h-8.5 px-2.5 rounded-lg bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#215928] dark:text-[#A8E66B] text-[11.5px] font-extrabold inline-flex items-center gap-1 shrink-0 active:scale-95 transition-transform"
                  dir="rtl"
                >
                  <Clipboard className="w-3 h-3" />
                  <span>چسباندن</span>
                </button>
              </div>
            </div>

            {/* Surface 2: Clean Credit Amount */}
            <div className="rounded-[24px] p-4 pbank-surface-card space-y-3">
              <div className="flex items-center justify-between text-[13px]">
                <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                  مبلغ کریدیت
                </span>
                <span className="text-[12px] font-mono-tabular font-bold text-[#505A53] dark:text-[#9EA9A1]">
                  موجودی: {formatAFN(balance)} افغانی
                </span>
              </div>

              <div className="flex items-baseline justify-between gap-2 pb-1">
                <span className="text-[14.5px] font-extrabold text-[#505A53] dark:text-[#9EA9A1] shrink-0">
                  افغانی
                </span>
                <input
                  type="text"
                  inputMode="numeric"
                  dir="ltr"
                  value={creditInputText}
                  onChange={(e) => {
                    const raw = toEnglishDigits(e.target.value)
                      .replace(/\D/g, '')
                      .slice(0, 5);
                    setCreditInputText(raw);
                    setBaseCreditAmount(raw ? Number(raw) : 0);
                    setErrorMessage('');
                  }}
                  placeholder="100"
                  className="w-full bg-transparent text-left text-[32px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#9EA9A1] focus:outline-none leading-none"
                />
              </div>

              {/* 4 Airy Quick Amounts */}
              <div className="grid grid-cols-4 gap-2">
                {CREDIT_PRESETS.map((amt) => {
                  const active = baseCreditAmount === amt;
                  return (
                    <button
                      key={amt}
                      type="button"
                      onClick={() => {
                        triggerHaptic('selection');
                        setBaseCreditAmount(amt);
                        setCreditInputText(String(amt));
                        setErrorMessage('');
                      }}
                      className={`h-11 rounded-xl font-mono-tabular text-[13.5px] font-extrabold transition-all ${
                        active
                          ? 'bg-[#111512] dark:bg-[#F3F5F2] text-[#F3F5F2] dark:text-[#111512]'
                          : 'bg-[#ECEEEB] dark:bg-[#1C221F] text-[#505A53] dark:text-[#9EA9A1]'
                      }`}
                    >
                      {formatAFN(amt)}
                    </button>
                  );
                })}
              </div>
            </div>

            {errorMessage && (
              <p
                role="alert"
                className="text-[13px] text-[#B91C1C] dark:text-[#F87171] font-bold text-center"
              >
                {errorMessage}
              </p>
            )}

            <button
              type="submit"
              disabled={baseCreditAmount < 20}
              className="w-full h-[54px] rounded-full pbank-btn-primary disabled:opacity-40 font-extrabold text-[15px]"
            >
              ارسال کریدیت · {formatAFN(payableCreditAFN)} افغانی
            </button>
          </form>

          {/* Clean Hairline FAQ Accordion */}
          <div className="rounded-[24px] p-4 pbank-surface-card space-y-2">
            <div className="flex items-center gap-2 text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
              <HelpCircle className="w-4 h-4 text-[#215928] dark:text-[#A8E66B]" />
              <span>آموزش و سوالات متداول</span>
            </div>

            <div className="divide-y divide-[#ECEEEB] dark:divide-[#202723]">
              {MOBILE_CREDIT_FAQS.map((item, idx) => {
                const isOpen = openCreditFaqIdx === idx;
                return (
                  <div key={item.q} className="py-2.5 first:pt-1 last:pb-0">
                    <button
                      type="button"
                      aria-expanded={isOpen}
                      onClick={() =>
                        setOpenCreditFaqIdx(isOpen ? null : idx)
                      }
                      className="w-full flex items-center justify-between gap-2 text-right"
                    >
                      <span className="text-[12.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        {item.q}
                      </span>
                      {isOpen ? (
                        <ChevronUp className="w-4 h-4 text-[#215928] dark:text-[#A8E66B] shrink-0" />
                      ) : (
                        <ChevronDown className="w-4 h-4 text-[#505A53] shrink-0" />
                      )}
                    </button>
                    {isOpen && (
                      <p className="mt-1.5 text-[12px] leading-relaxed text-[#505A53] dark:text-[#9EA9A1]">
                        {item.a}
                      </p>
                    )}
                  </div>
                );
              })}
            </div>
          </div>

          {/* Contacts Picker Bottom Sheet */}
          {showContactsSheet && (
            <div
              onClick={() => setShowContactsSheet(false)}
              className="fixed inset-0 z-[60] bg-[#0B0D0C]/62 backdrop-blur-[3px] flex items-end justify-center p-0 sm:p-3"
            >
              <div
                onClick={(e) => e.stopPropagation()}
                className="w-full max-w-[420px] rounded-t-[28px] sm:rounded-[26px] bg-white dark:bg-[#141816] border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] px-4 pt-3 pb-safe-bottom space-y-3 shadow-2xl"
              >
                <div className="w-10 h-1 rounded-full bg-[#111512]/15 dark:bg-white/20 mx-auto" />
                <div className="flex items-center justify-between">
                  <span className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    انتخاب شماره از مخاطبین
                  </span>
                  <button
                    type="button"
                    onClick={() => setShowContactsSheet(false)}
                    className="w-11 h-11 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#505A53]"
                    aria-label="بستن"
                  >
                    <X className="w-4 h-4" />
                  </button>
                </div>

                <input
                  type="text"
                  value={contactSearch}
                  onChange={(e) => setContactSearch(e.target.value)}
                  placeholder="جستجوی نام یا شماره..."
                  className="w-full h-11 px-3.5 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-[13px] font-bold text-[#111512] dark:text-[#F3F5F2] focus:outline-none"
                />

                <div className="max-h-60 overflow-y-auto divide-y divide-[#ECEEEB] dark:divide-[#202723]">
                  {PHONE_CONTACTS.filter(
                    (c) =>
                      !contactSearch.trim() ||
                      c.nameFa.includes(contactSearch.trim()) ||
                      c.phone.includes(toEnglishDigits(contactSearch.trim()))
                  ).map((c) => (
                    <button
                      key={c.id}
                      type="button"
                      onClick={() => {
                        triggerHaptic('selection');
                        setPhone(c.phone);
                        setSelectedContactName(c.nameFa);
                        setShowContactsSheet(false);
                        setErrorMessage('');
                      }}
                      className="w-full py-2.5 px-1 flex items-center justify-between text-right hover:bg-[#F4F5F3] dark:hover:bg-[#1C221F] transition-colors"
                    >
                      <div>
                        <div className="text-[13.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                          {c.nameFa}
                        </div>
                        <div className="text-[11.5px] text-[#505A53] dark:text-[#9EA9A1]">
                          {c.operatorFa}
                        </div>
                      </div>
                      <span
                        className="text-[13px] font-mono-tabular font-extrabold text-[#215928] dark:text-[#A8E66B]"
                        dir="ltr"
                      >
                        {c.phone}
                      </span>
                    </button>
                  ))}
                </div>
              </div>
            </div>
          )}
        </div>
      )}

      {/* =================================================================== */}
      {/* 2) BRESHNA ELECTRICITY BILL (`صرفیه برق برشنا`)                      */}
      {/* Redesigned Single-Flow Digital Utility Bill Wallet (Zero Duplication) */}
      {/* =================================================================== */}
      {activeView === 'electricity_bill' && (
        <div className="space-y-4">
          {/* Edge-to-Edge Architectural Smart Meter & QR Bill Hero Banner */}
          <div className="relative -mx-5 -mt-1 overflow-hidden">
            <img
              src={breshnaHeroImg}
              alt="میتر دیجیتال برق و برگه بل برشنا"
              referrerPolicy="no-referrer"
              onClick={() => {
                setBillModalTab('photo');
                setShowFullBillModal(true);
              }}
              className="w-full h-[204px] object-cover object-center select-none cursor-pointer"
            />
            <div className="absolute inset-x-0 bottom-0 h-16 bg-gradient-to-t from-[#F4F5F3] dark:from-[#0B0D0C] to-transparent pointer-events-none" />

            {/* Floating Translucent Back Button (44x44px touch target) */}
            <button
              type="button"
              onClick={() => {
                triggerHaptic('light');
                setActiveView('grid');
              }}
              className="absolute top-4 right-4 w-11 h-11 rounded-full bg-white/90 dark:bg-[#141816]/85 backdrop-blur-md border border-[#DCE0DA] dark:border-[#272F2A] text-[#111512] dark:text-[#F3F5F2] flex items-center justify-center shadow-sm active:scale-95 transition-transform"
              aria-label="بازگشت به خدمات"
            >
              <ArrowRight className="w-5 h-5" />
            </button>
          </div>

          {/* Clean Header Strip: Title + Available Balance */}
          <div className="flex items-end justify-between gap-3 -mt-3 px-0.5">
            <div>
              <h1 className="text-[22px] font-black text-[#111512] dark:text-[#F3F5F2] tracking-tight">
                پرداخت بل برق برشنا
              </h1>
              <p className="text-[12.5px] text-[#505A53] dark:text-[#9EA9A1] mt-0.5">
                د افغانستان برشنا شرکت · تسویه فوری بدون کارمزد
              </p>
            </div>
            <div className="text-left shrink-0">
              <div className="text-[11px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
                موجودی حساب
              </div>
              <div className="text-[13.5px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]">
                {formatAFN(balance)}{' '}
                <span className="text-[11px] font-bold text-[#215928] dark:text-[#A8E66B]">
                  ؋
                </span>
              </div>
            </div>
          </div>

          {/* ONE UNIFIED SELECTION STRIP: Saved Meters + "+ بل جدید" */}
          <div className="space-y-2">
            <div className="flex items-center justify-between px-0.5">
              <span className="text-[13px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                میترهای ثبت‌شده شما
              </span>
              <span className="text-[12px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
                {toPersianDigits(dabsBills.length)} اشتراک فعال
              </span>
            </div>

            <div className="flex items-stretch gap-2.5 overflow-x-auto no-scrollbar snap-x snap-mandatory -mx-5 px-5 pb-0.5">
              {dabsBills.map((b) => {
                const isSelected =
                  breshnaMode === 'saved' && b.id === activeBreshnaBill.id;
                return (
                  <button
                    key={b.id}
                    type="button"
                    onClick={() => {
                      triggerHaptic('selection');
                      setSelectedBillId(b.id);
                      setBreshnaMode('saved');
                      setErrorMessage('');
                    }}
                    className={`w-[42%] shrink-0 snap-start rounded-[20px] p-3 text-right border transition-all ${
                      isSelected
                        ? 'bg-[#111512] dark:bg-[#F3F5F2] text-[#F3F5F2] dark:text-[#111512] border-transparent shadow-sm'
                        : 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] border-[#DCE0DA] dark:border-[#272F2A]'
                    }`}
                  >
                    <div className="flex items-center justify-between gap-1">
                      <span className="text-[12.5px] font-black truncate">
                        {b.shortTitleFa}
                      </span>
                      <span
                        className={`w-2 h-2 rounded-full shrink-0 ${
                          b.isPaid ? 'bg-[#A3E063]' : 'bg-[#D97706]'
                        }`}
                      />
                    </div>
                    <div
                      className={`text-[11.5px] font-mono-tabular font-bold mt-1.5 ${
                        isSelected
                          ? 'text-[#F3F5F2]/80 dark:text-[#111512]/75'
                          : 'text-[#505A53] dark:text-[#9EA9A1]'
                      }`}
                    >
                      {b.isPaid
                        ? 'تسویه شده ✓'
                        : `${formatAFN(b.totalPayableAFN)} افغانی`}
                    </div>
                  </button>
                );
              })}

              {/* Peeking 3rd Card: Switch to New Bill / QR Scan */}
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('selection');
                  setBreshnaMode('new');
                  setErrorMessage('');
                }}
                className={`w-[42%] shrink-0 snap-start rounded-[20px] p-3 text-right border transition-all flex flex-col justify-between ${
                  breshnaMode === 'new'
                    ? 'bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E] border-transparent'
                    : 'bg-white dark:bg-[#141816] border-dashed border-[#215928]/45 dark:border-[#A8E66B]/45 text-[#215928] dark:text-[#A8E66B]'
                }`}
              >
                <div className="flex items-center gap-1 text-[12.5px] font-black">
                  <Plus className="w-4 h-4 shrink-0" />
                  <span className="truncate">بل جدید</span>
                </div>
                <div
                  className={`text-[11px] font-semibold mt-1.5 truncate ${
                    breshnaMode === 'new' ? 'opacity-85' : 'opacity-80'
                  }`}
                >
                  اسکن کیوآر یا شماره
                </div>
              </button>
            </div>
          </div>

          {/* SINGLE FOCUSED WORKSPACE: Either Selected Digital Bill Pass OR New Bill Inquiry */}
          {breshnaMode === 'saved' ? (
            <div className="space-y-3.5">
              {/* Digital Utility Statement Card */}
              <div className="rounded-[26px] pbank-surface-card overflow-hidden">
                {/* 1. Customer & Billing Cycle Header */}
                <div className="px-4 pt-4 pb-3 flex items-start justify-between gap-2">
                  <div className="min-w-0">
                    <div className="text-[15.5px] font-black text-[#111512] dark:text-[#F3F5F2] truncate">
                      {activeBreshnaBill.customerNameFa} فرزند{' '}
                      {activeBreshnaBill.fatherNameFa}
                    </div>
                    <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] truncate mt-0.5">
                      {activeBreshnaBill.addressFa}
                    </div>
                  </div>
                  <span className="px-2.5 py-1 rounded-xl bg-[#ECEEEB] dark:bg-[#1C221F] text-[11px] font-extrabold text-[#505A53] dark:text-[#9EA9A1] shrink-0 whitespace-nowrap">
                    {activeBreshnaBill.cycleFa}
                  </span>
                </div>

                {/* 2. Hero Payable Statement Block */}
                <div className="mx-4 rounded-[20px] bg-[#ECEEEB] dark:bg-[#1C221F] p-4 space-y-3">
                  <div className="flex items-baseline justify-between gap-2">
                    <span className="text-[12.5px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
                      مبلغ قابل تادیه
                    </span>
                    <div className="text-left">
                      <span className="text-[30px] leading-none font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]">
                        {formatAFN(activeBreshnaBill.totalPayableAFN)}
                      </span>{' '}
                      <span className="text-[13.5px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                        افغانی
                      </span>
                    </div>
                  </div>

                  {/* Clean 3-Column Utility Metadata Strip */}
                  <div className="grid grid-cols-3 gap-2 pt-2.5 border-t border-[#DCE0DA] dark:border-[#272F2A] text-center">
                    <div>
                      <div className="text-[11px] font-semibold text-[#505A53] dark:text-[#9EA9A1]">
                        مصرف دوره
                      </div>
                      <div className="text-[12.5px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] mt-0.5">
                        {toPersianDigits(activeBreshnaBill.totalKwh)} کیلووات
                      </div>
                    </div>
                    <div className="border-x border-[#DCE0DA] dark:border-[#272F2A] px-1">
                      <div className="text-[11px] font-semibold text-[#505A53] dark:text-[#9EA9A1]">
                        مهلت پرداخت
                      </div>
                      <div className="text-[12.5px] font-black font-mono-tabular text-[#92400E] dark:text-[#FBBF24] mt-0.5">
                        {activeBreshnaBill.dueDateFa}
                      </div>
                    </div>
                    <div>
                      <div className="text-[11px] font-semibold text-[#505A53] dark:text-[#9EA9A1]">
                        نمبر اشتراک
                      </div>
                      <div
                        dir="ltr"
                        className="text-[12.5px] font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2] mt-0.5"
                      >
                        {groupDigitsLTR(activeBreshnaBill.subscriptionNo, 3)}
                      </div>
                    </div>
                  </div>
                </div>

                {/* 3. Document Inspection Actions */}
                <div className="px-4 pt-3 pb-3 grid grid-cols-2 gap-2">
                  <button
                    type="button"
                    onClick={() => {
                      triggerHaptic('light');
                      setBillModalTab('photo');
                      setShowFullBillModal(true);
                    }}
                    className="h-11 rounded-2xl bg-[#EAF6DF] dark:bg-[#A8E66B]/14 hover:bg-[#DDF1CA] text-[#215928] dark:text-[#A8E66B] text-[12px] font-extrabold flex items-center justify-center gap-1.5 transition-colors"
                  >
                    <Eye className="w-4 h-4 shrink-0" />
                    <span>تصویر واقعی بل</span>
                  </button>

                  <button
                    type="button"
                    onClick={() => {
                      triggerHaptic('light');
                      setBillModalTab('table');
                      setShowFullBillModal(true);
                    }}
                    className="h-11 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] hover:bg-[#E2E6E0] dark:hover:bg-[#232B26] text-[#111512] dark:text-[#F3F5F2] text-[12px] font-extrabold flex items-center justify-center gap-1.5 transition-colors"
                  >
                    <FileText className="w-4 h-4 text-[#505A53] dark:text-[#9EA9A1] shrink-0" />
                    <span>ریز درجات و پلکان</span>
                  </button>
                </div>

                {/* 4. Quiet Monthly In-App Auto-Delivery Toggle Row */}
                <div className="px-4 py-3 border-t border-[#ECEEEB] dark:border-[#202723] flex items-center justify-between gap-3">
                  <div className="flex items-center gap-2 min-w-0">
                    <BellRing className="w-4 h-4 text-[#215928] dark:text-[#A8E66B] shrink-0" />
                    <span className="text-[12.5px] font-bold text-[#111512] dark:text-[#F3F5F2] truncate">
                      دریافت خودکار بل ماهانه در اپ
                    </span>
                  </div>
                  <button
                    type="button"
                    role="switch"
                    aria-checked={activeBreshnaBill.autoMonthlyReceive}
                    aria-label="دریافت خودکار بل ماهانه در اپ"
                    onClick={() => {
                      triggerHaptic('selection');
                      handleToggleAutoMonthlyBill(activeBreshnaBill.id);
                    }}
                    className={`w-11 h-6.5 rounded-full p-0.5 transition-colors shrink-0 flex items-center ${
                      activeBreshnaBill.autoMonthlyReceive
                        ? 'bg-[#215928] dark:bg-[#A8E66B] justify-start'
                        : 'bg-[#CBD2C9] dark:bg-[#2D3631] justify-end'
                    }`}
                  >
                    <span className="w-5.5 h-5.5 rounded-full bg-white dark:bg-[#0B0D0C] shadow-xs block" />
                  </button>
                </div>
              </div>

              {errorMessage && (
                <p
                  role="alert"
                  className="text-[13px] text-[#B91C1C] dark:text-[#F87171] font-bold text-center"
                >
                  {errorMessage}
                </p>
              )}

              {/* Primary Thumb-Zone Pay CTA */}
              {!activeBreshnaBill.isPaid ? (
                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('medium');
                    requestPaymentConfirmation({
                      amount: activeBreshnaBill.totalPayableAFN,
                      counterpartyName: `برشنا (اشتراک ${toPersianDigits(activeBreshnaBill.subscriptionNo)})`,
                      recipientLineFa: `${activeBreshnaBill.customerNameFa} فرزند ${activeBreshnaBill.fatherNameFa} (${activeBreshnaBill.shortTitleFa})`,
                      recipientCodeLtr: groupDigitsLTR(
                        activeBreshnaBill.meterNo,
                        4
                      ),
                      detailLineFa: `${activeBreshnaBill.cycleFa} · مصرف ${toPersianDigits(activeBreshnaBill.totalKwh)} کیلووات ساعت`,
                      description: `تسویه بل برق ${activeBreshnaBill.cycleFa} — میتر ${activeBreshnaBill.meterNo}`,
                      shariaLabelFa: 'پرداخت بل برشنا',
                      receiptTitle: 'بل برق برشنا تسویه شد',
                      receiptSubtitle: `${activeBreshnaBill.customerNameFa} فرزند ${activeBreshnaBill.fatherNameFa} · میتر ${toPersianDigits(activeBreshnaBill.meterNo)}`,
                      extraLineFa: `${activeBreshnaBill.cycleFa} · مصرف ${toPersianDigits(activeBreshnaBill.totalKwh)} کیلووات`,
                      dabsBillNo: activeBreshnaBill.subscriptionNo,
                      markBillPaidId: activeBreshnaBill.id,
                      txType: 'merchant_payment',
                    });
                  }}
                  className="w-full h-[54px] rounded-full pbank-btn-primary font-extrabold text-[15px]"
                >
                  پرداخت بل برق · {formatAFN(activeBreshnaBill.totalPayableAFN)}{' '}
                  افغانی
                </button>
              ) : (
                <div className="h-[52px] rounded-full bg-[#EAF6DF] dark:bg-[#A8E66B]/16 text-[#215928] dark:text-[#A8E66B] font-extrabold text-[14px] flex items-center justify-center gap-1.5">
                  <Check className="w-4.5 h-4.5" />
                  <span>این دوره تسویه شده است</span>
                </div>
              )}
            </div>
          ) : (
            /* STATE B: Focused New Bill Inquiry & QR Scan Card (Zero Competing Forms) */
            <div className="rounded-[26px] p-4 pbank-surface-card space-y-4">
              {/* 1. Primary 1-Tap QR Scan Action */}
              <button
                type="button"
                onClick={() => {
                  triggerHaptic('light');
                  setShowQrScannerModal(true);
                }}
                className="w-full p-4 rounded-[20px] bg-[#EAF6DF] dark:bg-[#A8E66B]/12 border border-[#215928]/15 dark:border-[#A8E66B]/25 flex items-center justify-between gap-3 text-right active:scale-[0.99] transition-transform"
              >
                <div className="flex items-center gap-3 min-w-0">
                  <div className="w-11 h-11 rounded-2xl bg-[#A3E063] dark:bg-[#A8E66B] text-[#0E2412] dark:text-[#0B1F0E] flex items-center justify-center shrink-0">
                    <QrCode className="w-5.5 h-5.5" />
                  </div>
                  <div className="min-w-0">
                    <div className="text-[14px] font-black text-[#111512] dark:text-[#F3F5F2]">
                      اسکن کد کیوآر بل کاغذی
                    </div>
                    <div className="text-[12px] text-[#505A53] dark:text-[#9EA9A1] mt-0.5 truncate">
                      خواندن خودکار شماره و مبلغ از روی برگه بل
                    </div>
                  </div>
                </div>
                <ChevronLeft className="w-4.5 h-4.5 text-[#215928] dark:text-[#A8E66B] shrink-0" />
              </button>

              {/* Quiet Divider */}
              <div className="flex items-center gap-3">
                <div className="h-px flex-1 bg-[#ECEEEB] dark:bg-[#272F2A]" />
                <span className="text-[12px] font-bold text-[#505A53] dark:text-[#9EA9A1]">
                  یا ورود دستی شماره
                </span>
                <div className="h-px flex-1 bg-[#ECEEEB] dark:bg-[#272F2A]" />
              </div>

              {/* 2. Manual Subscription / Meter / Bill Number Lookup */}
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  triggerHaptic('medium');
                  handleQueryBillByNumber();
                }}
                className="space-y-3"
              >
                <div className="space-y-1.5">
                  <label
                    htmlFor="breshna-new-bill-input"
                    className="block text-[13px] font-extrabold text-[#111512] dark:text-[#F3F5F2]"
                  >
                    نمبر اشتراک، میتر یا نمبر بل
                  </label>
                  <div className="w-full h-14 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] border-[1.5px] border-transparent focus-within:border-[#215928] dark:focus-within:border-[#A8E66B] focus-within:bg-white dark:focus-within:bg-[#141816] px-3.5 flex items-center gap-2 transition-all">
                    <input
                      id="breshna-new-bill-input"
                      type="text"
                      dir="ltr"
                      value={billLookupQuery}
                      onChange={(e) => {
                        setBillLookupQuery(e.target.value);
                        setErrorMessage('');
                      }}
                      placeholder="136478"
                      aria-label="شماره بل یا نمبر اشتراک"
                      className="w-full min-w-0 flex-1 bg-transparent text-[17px] font-black font-mono-tabular text-left text-[#111512] dark:text-[#F3F5F2] placeholder:text-[#9EA9A1] focus:outline-none"
                    />
                    <button
                      type="button"
                      onClick={() => {
                        triggerHaptic('light');
                        handleSmartPasteBill();
                      }}
                      aria-label="چسباندن شماره بل از کلیپ‌بورد"
                      className="h-9 px-2.5 rounded-xl bg-white dark:bg-[#141816] border border-[#DCE0DA] dark:border-[#272F2A] text-[#215928] dark:text-[#A8E66B] text-[11.5px] font-extrabold inline-flex items-center gap-1 shrink-0 active:scale-95 transition-transform"
                    >
                      <Clipboard className="w-3.5 h-3.5" />
                      <span>چسباندن</span>
                    </button>
                  </div>
                </div>

                {errorMessage && (
                  <p
                    role="alert"
                    className="text-[13px] text-[#B91C1C] dark:text-[#F87171] font-bold text-center"
                  >
                    {errorMessage}
                  </p>
                )}

                <button
                  type="submit"
                  className="w-full h-[52px] rounded-full pbank-btn-primary font-extrabold text-[14.5px] flex items-center justify-center gap-2"
                >
                  <Search className="w-4 h-4" />
                  <span>استعلام و افزودن به میترها</span>
                </button>
              </form>
            </div>
          )}

          {/* Clean Hairline FAQ Accordion */}
          <div className="rounded-[24px] p-4 pbank-surface-card space-y-2">
            <div className="flex items-center gap-2 text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
              <HelpCircle className="w-4 h-4 text-[#215928] dark:text-[#A8E66B]" />
              <span>آموزش و سوالات متداول</span>
            </div>

            <div className="divide-y divide-[#ECEEEB] dark:divide-[#202723]">
              {BRESHNA_FAQS.map((item, idx) => {
                const isOpen = openBreshnaFaqIdx === idx;
                return (
                  <div key={item.q} className="py-2.5 first:pt-1 last:pb-0">
                    <button
                      type="button"
                      aria-expanded={isOpen}
                      onClick={() =>
                        setOpenBreshnaFaqIdx(isOpen ? null : idx)
                      }
                      className="w-full flex items-center justify-between gap-2 text-right"
                    >
                      <span className="text-[12.5px] font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                        {item.q}
                      </span>
                      {isOpen ? (
                        <ChevronUp className="w-4 h-4 text-[#215928] dark:text-[#A8E66B] shrink-0" />
                      ) : (
                        <ChevronDown className="w-4 h-4 text-[#505A53] shrink-0" />
                      )}
                    </button>
                    {isOpen && (
                      <p className="mt-1.5 text-[12px] leading-relaxed text-[#505A53] dark:text-[#9EA9A1]">
                        {item.a}
                      </p>
                    )}
                  </div>
                );
              })}
            </div>
          </div>

          {/* MODAL A: QR SCANNER THUMB-ZONE BOTTOM SHEET */}
          {showQrScannerModal && (
            <div
              role="dialog"
              aria-modal="true"
              aria-label="اسکن کد کیوآر بل برشنا"
              onClick={() => setShowQrScannerModal(false)}
              className="fixed inset-0 z-[60] bg-[#0B0D0C]/62 backdrop-blur-[3px] flex items-end justify-center p-0 sm:p-4"
            >
              <div
                onClick={(e) => e.stopPropagation()}
                className="w-full max-w-[420px] rounded-t-[28px] sm:rounded-[28px] bg-white dark:bg-[#141816] border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] px-5 pt-3.5 pb-safe-bottom space-y-4 text-center shadow-2xl"
              >
                <div className="w-10 h-1 rounded-full bg-[#111512]/15 dark:bg-white/20 mx-auto" />
                <div className="flex items-center justify-between">
                  <span className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    اسکن کد کیوآر بل برشنا
                  </span>
                  <button
                    type="button"
                    onClick={() => setShowQrScannerModal(false)}
                    aria-label="بستن اسکنر"
                    className="w-11 h-11 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#505A53]"
                  >
                    <X className="w-4 h-4" />
                  </button>
                </div>

                <div className="relative w-52 h-52 mx-auto rounded-3xl bg-[#0B0D0C] flex flex-col items-center justify-center overflow-hidden border-2 border-[#A8E66B]">
                  <QrCode
                    className="w-24 h-24 text-[#F3F5F2]/90"
                    strokeWidth={1.6}
                  />
                  <div className="mt-2 text-[11px] font-bold text-[#A8E66B] flex items-center gap-1">
                    <ScanLine className="w-3.5 h-3.5" />
                    <span>کد کیوآر پایین بل برق را در کادر بگیرید</span>
                  </div>
                </div>

                <button
                  type="button"
                  onClick={() => {
                    triggerHaptic('success');
                    setSelectedBillId('qala-alimardan');
                    setBreshnaMode('saved');
                    setBillLookupQuery('');
                    setShowQrScannerModal(false);
                  }}
                  className="w-full h-[52px] rounded-full pbank-btn-primary text-[14px] font-extrabold"
                >
                  خواندن کد کیوآر بل (۹۵۰ افغانی)
                </button>
              </div>
            </div>
          )}

          {/* MODAL B: REAL PAPER BILL PHOTO + DIGITAL BREAKDOWN BOTTOM SHEET */}
          {showFullBillModal && (
            <div
              role="dialog"
              aria-modal="true"
              aria-label="برگه رسمی بل برق برشنا"
              onClick={() => setShowFullBillModal(false)}
              className="fixed inset-0 z-[60] bg-[#0B0D0C]/65 backdrop-blur-[3px] flex items-end justify-center p-0 sm:p-3"
            >
              <div
                onClick={(e) => e.stopPropagation()}
                className="w-full max-w-[420px] max-h-[90dvh] overflow-y-auto rounded-t-[28px] sm:rounded-[28px] bg-white dark:bg-[#141816] border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] px-4 pt-3.5 pb-safe-bottom space-y-3.5 shadow-2xl"
              >
                <div className="w-10 h-1 rounded-full bg-[#111512]/15 dark:bg-white/20 mx-auto" />
                <div className="flex items-center justify-between">
                  <span className="text-[15px] font-black text-[#111512] dark:text-[#F3F5F2]">
                    برگه رسمی بل برق برشنا
                  </span>
                  <button
                    type="button"
                    onClick={() => setShowFullBillModal(false)}
                    className="w-11 h-11 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#505A53]"
                    aria-label="بستن"
                  >
                    <X className="w-4 h-4" />
                  </button>
                </div>

                {/* Switch between Real Paper Photo & Digital Breakdown Table */}
                <div className="grid grid-cols-2 gap-1.5 p-1 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F]">
                  <button
                    type="button"
                    onClick={() => setBillModalTab('photo')}
                    className={`h-9.5 rounded-xl text-[12px] font-extrabold inline-flex items-center justify-center gap-1.5 transition-all ${
                      billModalTab === 'photo'
                        ? 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] shadow-2xs'
                        : 'text-[#505A53] dark:text-[#9EA9A1]'
                    }`}
                  >
                    <ImageIcon className="w-3.5 h-3.5" />
                    <span>تصویر برگه بل</span>
                  </button>
                  <button
                    type="button"
                    onClick={() => setBillModalTab('table')}
                    className={`h-9.5 rounded-xl text-[12px] font-extrabold inline-flex items-center justify-center gap-1.5 transition-all ${
                      billModalTab === 'table'
                        ? 'bg-white dark:bg-[#141816] text-[#111512] dark:text-[#F3F5F2] shadow-2xs'
                        : 'text-[#505A53] dark:text-[#9EA9A1]'
                    }`}
                  >
                    <FileText className="w-3.5 h-3.5" />
                    <span>جدول ارقام و پلکان</span>
                  </button>
                </div>

                {billModalTab === 'photo' ? (
                  <div className="rounded-2xl overflow-hidden border border-[#DCE0DA] dark:border-[#272F2A] bg-[#ECEEEB]">
                    <img
                      src="/assets/real-breshna-paper-bill.jpg"
                      alt="تصویر برگه واقعی بل برق برشنا"
                      className="w-full h-auto block"
                    />
                  </div>
                ) : (
                  <div className="space-y-3 text-[12px]">
                    <div className="p-3 rounded-2xl bg-[#ECEEEB] dark:bg-[#1C221F] space-y-1.5">
                      <div className="flex items-center justify-between">
                        <span className="text-[#505A53] dark:text-[#9EA9A1]">نمبر بل:</span>
                        <span
                          dir="ltr"
                          className="font-mono-tabular font-extrabold text-[#111512] dark:text-[#F3F5F2]"
                        >
                          {groupDigitsLTR(activeBreshnaBill.billNumberFa, 4)}
                        </span>
                      </div>
                      <div className="flex items-center justify-between">
                        <span className="text-[#505A53] dark:text-[#9EA9A1]">اسم مشترک:</span>
                        <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2]">
                          {activeBreshnaBill.customerNameFa} فرزند{' '}
                          {activeBreshnaBill.fatherNameFa}
                        </span>
                      </div>
                      <div className="flex items-center justify-between">
                        <span className="text-[#505A53] dark:text-[#9EA9A1]">
                          نمبر اشتراک و میتر:
                        </span>
                        <span className="font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2]">
                          {toPersianDigits(activeBreshnaBill.subscriptionNo)} ·{' '}
                          {toPersianDigits(activeBreshnaBill.meterNo)}
                        </span>
                      </div>
                      <div className="flex items-center justify-between">
                        <span className="text-[#505A53] dark:text-[#9EA9A1]">سکونت و جنکشن:</span>
                        <span className="font-bold text-[#111512] dark:text-[#F3F5F2]">
                          {activeBreshnaBill.junctionFa} ·{' '}
                          {activeBreshnaBill.provinceFa}
                        </span>
                      </div>
                    </div>

                    <div className="rounded-2xl border border-[#DCE0DA] dark:border-[#272F2A] p-3 space-y-2">
                      <div className="flex items-center justify-between font-extrabold text-[#111512] dark:text-[#F3F5F2] pb-1.5 border-b border-[#ECEEEB] dark:border-[#202723]">
                        <span>
                          گذشته: {formatAFN(activeBreshnaBill.prevReadingKwh)}
                        </span>
                        <span>
                          حالیه: {formatAFN(activeBreshnaBill.currReadingKwh)}
                        </span>
                        <span className="text-[#215928] dark:text-[#A8E66B]">
                          {toPersianDigits(activeBreshnaBill.totalKwh)} kWh
                        </span>
                      </div>

                      <div className="space-y-1.5">
                        <div className="flex justify-between">
                          <span className="text-[#505A53] dark:text-[#9EA9A1]">
                            {activeBreshnaBill.tier1KwhSummary} (فی{' '}
                            {activeBreshnaBill.tier1RateFa})
                          </span>
                          <span className="font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2]">
                            {formatAFN(activeBreshnaBill.tier1AmountAFN)} افغانی
                          </span>
                        </div>
                        <div className="flex justify-between">
                          <span className="text-[#505A53] dark:text-[#9EA9A1]">
                            {activeBreshnaBill.tier2KwhSummary} (فی{' '}
                            {activeBreshnaBill.tier2RateFa})
                          </span>
                          <span className="font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2]">
                            {formatAFN(activeBreshnaBill.tier2AmountAFN)} افغانی
                          </span>
                        </div>
                        <div className="flex justify-between">
                          <span className="text-[#505A53] dark:text-[#9EA9A1]">
                            {activeBreshnaBill.tier3KwhSummary} (فی{' '}
                            {activeBreshnaBill.tier3RateFa})
                          </span>
                          <span className="font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2]">
                            {formatAFN(activeBreshnaBill.tier3AmountAFN)} افغانی
                          </span>
                        </div>
                      </div>

                      <div className="pt-1.5 border-t border-[#ECEEEB] dark:border-[#202723] flex justify-between">
                        <span className="text-[#505A53] dark:text-[#9EA9A1]">
                          کمیشن بانکی و قرطاسیه
                        </span>
                        <span className="font-mono-tabular font-bold text-[#111512] dark:text-[#F3F5F2]">
                          {formatAFN(activeBreshnaBill.miscTotalAFN)} افغانی
                        </span>
                      </div>

                      <div className="pt-2 border-t border-[#DCE0DA] dark:border-[#272F2A] flex justify-between text-[13.5px] font-black text-[#111512] dark:text-[#F3F5F2]">
                        <span>مبلغ قابل تادیه</span>
                        <span className="text-[#215928] dark:text-[#A8E66B]">
                          {formatAFN(activeBreshnaBill.totalPayableAFN)} افغانی
                        </span>
                      </div>
                    </div>
                  </div>
                )}

                <button
                  type="button"
                  onClick={() => setShowFullBillModal(false)}
                  className="w-full h-[50px] rounded-full pbank-btn-primary text-[14px] font-extrabold"
                >
                  بستن
                </button>
              </div>
            </div>
          )}
        </div>
      )}

      {/* =================================================================== */}
      {/* SHARED FINAL PAYMENT CONFIRMATION BOTTOM SHEET                      */}
      {/* Mandatory Intentional Friction + Amount in Words + Double-Submit Lock */}
      {/* =================================================================== */}
      {pendingConfirm && (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="تأیید نهایی پرداخت"
          onClick={() => !isSubmittingPayment && setPendingConfirm(null)}
          className="fixed inset-0 z-[60] bg-[#0B0D0C]/62 backdrop-blur-[3px] flex items-end justify-center p-0 sm:p-4"
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-[420px] rounded-t-[28px] sm:rounded-[28px] bg-white dark:bg-[#141816] border-t sm:border border-[#DCE0DA] dark:border-[#272F2A] px-5 pt-3.5 pb-safe-bottom space-y-4 shadow-2xl"
          >
            <div className="w-10 h-1 rounded-full bg-[#111512]/15 dark:bg-white/20 mx-auto" />

            <div className="flex items-center justify-between">
              <h2 className="text-[16px] font-black text-[#111512] dark:text-[#F3F5F2]">
                تأیید نهایی پرداخت
              </h2>
              <button
                type="button"
                disabled={isSubmittingPayment}
                onClick={() => setPendingConfirm(null)}
                aria-label="انصراف از پرداخت"
                className="w-11 h-11 rounded-full bg-[#ECEEEB] dark:bg-[#1C221F] flex items-center justify-center text-[#505A53] disabled:opacity-40"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            {/* Amount in Tabular Digits + Persian Words */}
            <div className="rounded-[20px] p-4 bg-[#ECEEEB] dark:bg-[#1C221F] text-center space-y-1.5">
              <div className="text-[32px] leading-none font-black font-mono-tabular text-[#111512] dark:text-[#F3F5F2]">
                {formatAFN(pendingConfirm.amount)}{' '}
                <span className="text-sm font-extrabold text-[#215928] dark:text-[#A8E66B]">
                  افغانی
                </span>
              </div>
              <div className="text-[12.5px] font-extrabold text-[#215928] dark:text-[#A8E66B]">
                به حروف: {numberToPersianWords(pendingConfirm.amount)} افغانی
              </div>
            </div>

            {/* Verified Financial Details */}
            <div className="space-y-2.5 text-[13px]">
              <div className="flex items-center justify-between gap-2">
                <span className="text-[#505A53] dark:text-[#9EA9A1]">
                  ذینفع / خدمت
                </span>
                <span className="font-extrabold text-[#111512] dark:text-[#F3F5F2] text-left">
                  {pendingConfirm.recipientLineFa}
                </span>
              </div>

              {pendingConfirm.recipientCodeLtr && (
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[#505A53] dark:text-[#9EA9A1]">
                    شماره / شناسه
                  </span>
                  <span
                    dir="ltr"
                    className="font-mono-tabular font-extrabold text-[#111512] dark:text-[#F3F5F2]"
                  >
                    {pendingConfirm.recipientCodeLtr}
                  </span>
                </div>
              )}

              {pendingConfirm.detailLineFa && (
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[#505A53] dark:text-[#9EA9A1]">
                    جزئیات
                  </span>
                  <span className="font-bold text-[#111512] dark:text-[#F3F5F2] text-left text-[12px]">
                    {pendingConfirm.detailLineFa}
                  </span>
                </div>
              )}

              <div className="flex items-center justify-between gap-2 pt-2 border-t border-[#ECEEEB] dark:border-[#202723]">
                <span className="text-[#505A53] dark:text-[#9EA9A1]">
                  حساب مبدأ
                </span>
                <span className="font-bold text-[#111512] dark:text-[#F3F5F2]">
                  پی‌بانک ·{' '}
                  <span dir="ltr" className="font-mono-tabular">
                    AF93 •••• 9040
                  </span>
                </span>
              </div>

              <div className="flex items-center justify-between gap-2">
                <span className="text-[#505A53] dark:text-[#9EA9A1]">
                  کارمزد پی‌بانک
                </span>
                <span className="font-extrabold text-[#215928] dark:text-[#A8E66B]">
                  ۰ افغانی (رایگان)
                </span>
              </div>
            </div>

            <div className="space-y-2 pt-1">
              <button
                type="button"
                disabled={isSubmittingPayment}
                onClick={() => {
                  triggerHaptic('success');
                  commitConfirmedPayment();
                }}
                className="w-full h-[54px] rounded-full pbank-btn-primary disabled:opacity-65 font-black text-[14.5px] flex items-center justify-center gap-2"
              >
                {isSubmittingPayment ? (
                  <>
                    <Loader2 className="w-4.5 h-4.5 animate-spin" />
                    <span>در حال تأیید و ثبت امن پرداخت...</span>
                  </>
                ) : (
                  <>
                    <ShieldCheck className="w-4.5 h-4.5" />
                    <span>
                      تأیید و پرداخت امن {formatAFN(pendingConfirm.amount)}{' '}
                      افغانی
                    </span>
                  </>
                )}
              </button>

              <button
                type="button"
                disabled={isSubmittingPayment}
                onClick={() => setPendingConfirm(null)}
                className="w-full h-11.5 rounded-full pbank-btn-secondary font-extrabold text-[13px] disabled:opacity-40"
              >
                بازگشت و ویرایش
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
