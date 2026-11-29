/**
 * Pure business logic for PBank's physical AfPay Card ("کارت فیزیکی پی‌بانک · شبکه ملی AfPay")
 * - Pre-manufactured cards purchased by users with QR-encoded factory color (Pistachio, Lapis Blue, Obsidian Black, Pearl White)
 * - Authentic BluBank-style 4x4 vertical stacked PAN formatting for the back of the card
 * - Weak PIN detection (ISO 9564 / APS standard)
 * - Statutory transaction & ATM withdrawal limits compliant with Da Afghanistan Bank (د افغانستان بانک) & APS (Afghanistan Payments System)
 */

export type WhiteCardQrValidationCode =
  | 'VALID'
  | 'EMPTY'
  | 'INVALID_FORMAT'
  | 'ALREADY_LINKED'
  | 'EXPIRED_CARD';

export type FactoryCardColorCode = 'pistachio' | 'lapis' | 'obsidian' | 'white';

export interface WhiteCardQrValidationResult {
  valid: boolean;
  code: WhiteCardQrValidationCode;
  serial?: string;
  cardNumber?: string;
  expiry?: string;
  cvv2?: string;
  colorCode?: FactoryCardColorCode;
  colorNameFa?: string;
  networkScheme?: string;
  errorFa?: string;
}

const ENGLISH_DIGIT_MAP: Record<string, string> = {
  '۰': '0',
  '۱': '1',
  '۲': '2',
  '۳': '3',
  '۴': '4',
  '۵': '5',
  '۶': '6',
  '۷': '7',
  '۸': '8',
  '۹': '9',
  '٠': '0',
  '١': '1',
  '٢': '2',
  '٣': '3',
  '٤': '4',
  '٥': '5',
  '٦': '6',
  '٧': '7',
  '٨': '8',
  '٩': '9',
};

export function normalizeCardInput(raw: string): string {
  return raw
    .trim()
    .replace(/[۰-۹٠-٩]/g, (ch) => ENGLISH_DIGIT_MAP[ch] ?? ch)
    .toUpperCase();
}

/**
 * Determines the factory-manufactured physical card color from the QR payload or serial prefix.
 * Users buy a card of their desired color at a PBank kiosk/merchant, and the QR code encodes that color:
 * - `PST` (or default) -> پسته‌ای پیشگام (Pistachio Green)
 * - `BLU` or `LAP`     -> آبی لاجوردی (Lapis Blue)
 * - `BLK` or `OBS`     -> مشکی ابسیدین (Obsidian Black)
 * - `WHT`              -> سفید صدفی (Pearl White)
 */
export function resolveFactoryColorFromSerial(normalizedInput: string): {
  colorCode: FactoryCardColorCode;
  colorPrefix: 'PST' | 'BLU' | 'BLK' | 'WHT';
  colorNameFa: string;
} {
  if (normalizedInput.includes('BLU') || normalizedInput.includes('LAP')) {
    return {
      colorCode: 'lapis',
      colorPrefix: 'BLU',
      colorNameFa: 'آبی لاجوردی (تعیین‌شده از کد کارت)',
    };
  }
  if (normalizedInput.includes('BLK') || normalizedInput.includes('OBS')) {
    return {
      colorCode: 'obsidian',
      colorPrefix: 'BLK',
      colorNameFa: 'مشکی ابسیدین (تعیین‌شده از کد کارت)',
    };
  }
  if (normalizedInput.includes('WHT')) {
    return {
      colorCode: 'white',
      colorPrefix: 'WHT',
      colorNameFa: 'سفید صدفی (تعیین‌شده از کد کارت)',
    };
  }
  return {
    colorCode: 'pistachio',
    colorPrefix: 'PST',
    colorNameFa: 'پسته‌ای پیشگام (تعیین‌شده از کد کارت)',
  };
}

/**
 * Formats a 16-digit card number into 4 vertical rows of 4 digits (`۴ تایی زیر هم`),
 * matching the authentic vertical back layout of BluBank cards.
 */
export function formatVerticalFourByFourPan(
  cardNumber: string,
  masked: boolean
): [string, string, string, string] {
  const clean = cardNumber.replace(/\D/g, '').padEnd(16, '0').slice(0, 16);
  const g1 = clean.slice(0, 4);
  const g2 = masked ? '••••' : clean.slice(4, 8);
  const g3 = masked ? '••••' : clean.slice(8, 12);
  const g4 = clean.slice(12, 16);
  return [g1, g2, g3, g4];
}

/**
 * Validates a scanned QR payload or manually entered PBank AfPay Card serial.
 * Accepted formats:
 * - Official PBank QR URL/URI: `pbank://card/PB-PST-9040`, `pbank://white-card/PB-WHT-9040`
 * - Factory serial code printed under the QR on the back of the card: `PB-PST-XXXX`, `PB-BLU-XXXX`, `PB-BLK-XXXX`, `PB-WHT-XXXX`
 * Edge cases simulated for transparency:
 * - Contains `USED` or `0000` -> ALREADY_LINKED
 * - Contains `EXP` or `9999` -> EXPIRED_CARD
 */
export function validateWhiteCardQrOrSerial(
  rawInput: string
): WhiteCardQrValidationResult {
  const normalized = normalizeCardInput(rawInput);
  if (!normalized) {
    return {
      valid: false,
      code: 'EMPTY',
      errorFa:
        'لطفاً کد QR پشت کارت خریداری‌شده را اسکن کنید یا کد سریال درج‌شده زیر QR را وارد نمایید.',
    };
  }

  if (normalized.includes('USED') || normalized.endsWith('0000')) {
    return {
      valid: false,
      code: 'ALREADY_LINKED',
      errorFa:
        'این کارت قبلاً به یک کیف پول دیگر متصل شده است. طبق مقررات امنیتی سوئیچ ملی AfPay، هر کارت فیزیکی فقط یک‌بار قابل اتصال است.',
    };
  }

  if (normalized.includes('EXP') || normalized.endsWith('9999')) {
    return {
      valid: false,
      code: 'EXPIRED_CARD',
      errorFa:
        'تاریخ اعتبار اولیه این پاکت کارت منقضی شده است. لطفاً یک کارت پلمپ‌شده جدید از نمایندگی پی‌بانک دریافت کنید.',
    };
  }

  const uriMatch = normalized.match(
    /(?:PBANK:\/\/(?:WHITE-)?CARD\/|PBANK\.AF\/CARD\/|PB-(?:PST|BLU|BLK|WHT)-|PB-)([A-Z0-9-]{4,14})/
  );
  const digitsOnly = normalized.replace(/[^0-9]/g, '');

  if (!uriMatch && digitsOnly.length < 4) {
    return {
      valid: false,
      code: 'INVALID_FORMAT',
      errorFa:
        'کد اسکن‌شده معتبر نیست. لطفاً فقط کد QR درج‌شده در پشت کارت فیزیکی پی‌بانک (شبکه ملی AfPay) را اسکن کنید.',
    };
  }

  const { colorCode, colorPrefix, colorNameFa } =
    resolveFactoryColorFromSerial(normalized);
  const suffix = (digitsOnly.slice(-4) || '9040').padStart(4, '4');
  const serial = `PB-${colorPrefix}-${suffix}`;
  // 9704 = National AfPay / APS domestic card BIN prefix in Afghanistan
  const cardNumber = `970429104821${suffix}`;

  return {
    valid: true,
    code: 'VALID',
    serial,
    cardNumber,
    expiry: '09/30',
    cvv2: '842',
    colorCode,
    colorNameFa,
    networkScheme: 'AfPay · APS',
  };
}

export interface CardPinValidationResult {
  valid: boolean;
  errorFa?: string;
}

/**
 * Validates a 4-digit physical AfPay card PIN and blocks weak/trivial combinations
 * (e.g. 1111, 0000, 1234, 4321).
 */
export function validatePhysicalCardPin(rawPin: string): CardPinValidationResult {
  const clean = normalizeCardInput(rawPin).replace(/\D/g, '');
  if (clean.length !== 4) {
    return {
      valid: false,
      errorFa: 'رمز اول کارت خودپرداز (ATM) باید دقیقاً ۴ رقم باشد.',
    };
  }

  if (/^(\d)\1{3}$/.test(clean)) {
    return {
      valid: false,
      errorFa:
        'برای امنیت کارت شما در خودپردازها، انتخاب ۴ رقم تکراری (مانند ۱۱۱۱ یا ۰۰۰۰) مجاز نیست.',
    };
  }

  const ascending = '0123456789';
  const descending = '9876543210';
  if (ascending.includes(clean) || descending.includes(clean)) {
    return {
      valid: false,
      errorFa:
        'برای محافظت از موجودی شما در برابر حدس رمز، استفاده از اعداد پشت‌سرهم (مانند ۱۲۳۴) مجاز نیست.',
    };
  }

  return { valid: true };
}

export interface TierLimitSpec {
  tier: 1 | 2 | 3;
  titleFa: string;
  regulationNoteFa: string;
  dailyTransferAfn: number;
  dailyAtmCashAfn: number;
  weeklyAtmCashAfn: number;
  dailyPosPurchaseAfn: number;
  dailyOnlinePurchaseAfn: number;
  monthlyTotalAfn: number;
}

/**
 * Statutory transaction & withdrawal limits aligned with Da Afghanistan Bank (د افغانستان بانک - DAB)
 * and Afghanistan Payments System (سیستم تادیات افغانستان - APS / AfPay) regulations.
 */
export function getWhiteCardLimitsByTier(tier: 1 | 2 | 3): TierLimitSpec {
  if (tier === 3) {
    return {
      tier: 3,
      titleFa: 'سطح ۳ · حساب تجاری و پیشگام (دارای جواز صنفی / شرکتی)',
      regulationNoteFa:
        'مطابق لایحه حساب‌های تجاری د افغانستان بانک و سقف ویژه سوئیچ ملی تادیات (APS / AfPay)',
      dailyTransferAfn: 1_000_000,
      dailyAtmCashAfn: 100_000,
      weeklyAtmCashAfn: 350_000,
      dailyPosPurchaseAfn: 500_000,
      dailyOnlinePurchaseAfn: 300_000,
      monthlyTotalAfn: 2_500_000,
    };
  }
  if (tier === 2) {
    return {
      tier: 2,
      titleFa: 'سطح ۲ · حساب حقیقی تأییدشده با تذکره الکترونیکی',
      regulationNoteFa:
        'مطابق بخشنامه سقف برداشت حساب‌های شخصی د افغانستان بانک (۱۵۰,۰۰۰ افغانی هفتگی / ۵۰۰,۰۰۰ افغانی ماهانه در شبکه ملی AfPay)',
      dailyTransferAfn: 250_000,
      dailyAtmCashAfn: 50_000,
      weeklyAtmCashAfn: 150_000,
      dailyPosPurchaseAfn: 150_000,
      dailyOnlinePurchaseAfn: 100_000,
      monthlyTotalAfn: 500_000,
    };
  }
  return {
    tier: 1,
    titleFa: 'سطح ۱ · حساب پایه پول الکترونیکی (پیش از تأیید تذکره)',
    regulationNoteFa:
      'مطابق مقرره مؤسسات پول الکترونیکی (EMI) د افغانستان بانک؛ برداشت نقدی خودپرداز AfPay نیازمند تأیید تذکره الکترونیکی است.',
    dailyTransferAfn: 20_000,
    dailyAtmCashAfn: 10_000,
    weeklyAtmCashAfn: 35_000,
    dailyPosPurchaseAfn: 25_000,
    dailyOnlinePurchaseAfn: 15_000,
    monthlyTotalAfn: 100_000,
  };
}
