/**
 * FSD Layer: shared/lib
 * Clean Architecture Role: Pure Cross-Cutting Utilities (Zero Domain or UI Dependencies)
 */

const PERSIAN_DIGITS = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

export function toPersianDigits(value: string | number): string {
  return String(value).replace(/\d/g, (d) => PERSIAN_DIGITS[Number(d)] ?? d);
}

export function toEnglishDigits(value: string): string {
  return value
    .replace(/[۰-۹]/g, (d) => String(PERSIAN_DIGITS.indexOf(d)))
    .replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)));
}

export function formatAFN(amount: number, persianDigits = true): string {
  const rounded = Math.round(amount);
  const formatted = rounded.toLocaleString('en-US');
  return persianDigits ? toPersianDigits(formatted) : formatted;
}

export function groupDigitsLTR(value: string, groupSize = 4): string {
  const clean = toEnglishDigits(value).replace(/\s+/g, '');
  if (!clean) return '';
  const regex = new RegExp(`.{1,${groupSize}}`, 'g');
  return (clean.match(regex) || [clean]).join(' ');
}

const ONES_FA = ['', 'یک', 'دو', 'سه', 'چهار', 'پنج', 'شش', 'هفت', 'هشت', 'نه'];
const TEENS_FA = [
  'ده',
  'یازده',
  'دوازده',
  'سیزده',
  'چهارده',
  'پانزده',
  'شانزده',
  'هفده',
  'هجده',
  'نوزده',
];
const TENS_FA = ['', '', 'بیست', 'سی', 'چهل', 'پنجاه', 'شصت', 'هفتاد', 'هشتاد', 'نود'];
const HUNDREDS_FA = [
  '',
  'یکصد',
  'دویست',
  'سیصد',
  'چهارصد',
  'پانصد',
  'ششصد',
  'هفتصد',
  'هشتصد',
  'نهصد',
];
const SCALES_FA = ['', 'هزار', 'میلیون', 'میلیارد'];

function threeDigitsToPersianWords(n: number): string {
  const parts: string[] = [];
  const h = Math.floor(n / 100);
  const rem = n % 100;
  if (h > 0) parts.push(HUNDREDS_FA[h]);
  if (rem >= 10 && rem < 20) {
    parts.push(TEENS_FA[rem - 10]);
  } else {
    const t = Math.floor(rem / 10);
    const o = rem % 10;
    if (t > 0) parts.push(TENS_FA[t]);
    if (o > 0) parts.push(ONES_FA[o]);
  }
  return parts.join(' و ');
}

export function numberToPersianWords(amount: number): string {
  const rounded = Math.floor(Math.abs(amount));
  if (!Number.isFinite(rounded) || rounded === 0) return 'صفر';
  const groups: string[] = [];
  let remaining = rounded;
  let scaleIdx = 0;
  while (remaining > 0 && scaleIdx < SCALES_FA.length) {
    const chunk = remaining % 1000;
    if (chunk > 0) {
      const chunkWords = threeDigitsToPersianWords(chunk);
      const scale = SCALES_FA[scaleIdx];
      groups.unshift(scale ? `${chunkWords} ${scale}` : chunkWords);
    }
    remaining = Math.floor(remaining / 1000);
    scaleIdx += 1;
  }
  return groups.join(' و ');
}

export function maskRecipientName(name: string): string {
  const parts = name.trim().split(/\s+/);
  if (parts.length <= 1) {
    return name;
  }
  const first = parts[0];
  const second = parts[1];
  return `${first} ${second.charAt(0)}***`;
}

export function maskPhone(phone: string): string {
  const clean = toEnglishDigits(phone).replace(/\s/g, '');
  if (clean.length < 7) return clean;
  return `${clean.slice(0, 6)}***${clean.slice(-3)}`;
}

export function normalizeAfghanPhone(raw: string): string {
  const digits = toEnglishDigits(raw).replace(/\D/g, '');
  if (digits.startsWith('93') && digits.length >= 11) {
    return '0' + digits.slice(2, 11);
  }
  if (digits.startsWith('7') && digits.length === 9) {
    return '0' + digits;
  }
  return digits.slice(0, 10);
}

export function validateAfghanPhone(raw: string): {
  valid: boolean;
  normalized: string;
  formatted: string;
  errorFa?: string;
} {
  const normalized = normalizeAfghanPhone(raw);
  if (!/^07\d{8}$/.test(normalized)) {
    return {
      valid: false,
      normalized,
      formatted: normalized,
      errorFa: 'شماره موبایل باید ۱۰ رقم و با ۰۷ شروع شود (مثال: ۰۷۹۹۱۲۳۴۵۶)',
    };
  }
  const formatted = `${normalized.slice(0, 4)} ${normalized.slice(4, 7)} ${normalized.slice(7, 10)}`;
  return { valid: true, normalized, formatted };
}

export function validateOtpCode(raw: string): boolean {
  const digits = toEnglishDigits(raw).replace(/\D/g, '');
  return digits.length === 5;
}

const TAKEN_USERNAMES = new Set([
  'admin',
  'pbank',
  'pishgam',
  'support',
  'kabul',
  'wallet',
  'satoshi',
  'ahmad',
]);

export function validateTelegramUsername(raw: string): {
  valid: boolean;
  normalized: string;
  isUnique: boolean;
  errorFa?: string;
} {
  const cleaned = raw.trim().replace(/^@+/, '').toLowerCase();
  if (!cleaned) {
    return {
      valid: false,
      normalized: '',
      isUnique: false,
      errorFa: 'لطفاً یک نام کاربری انگلیسی وارد کنید.',
    };
  }
  if (/[^a-z0-9_]/.test(cleaned)) {
    return {
      valid: false,
      normalized: cleaned,
      isUnique: false,
      errorFa: 'نام کاربری فقط می‌تواند شامل حروف انگلیسی، اعداد و _ باشد.',
    };
  }
  if (!/^[a-z]/.test(cleaned)) {
    return {
      valid: false,
      normalized: cleaned,
      isUnique: false,
      errorFa: 'نام کاربری باید با یک حرف انگلیسی شروع شود.',
    };
  }
  if (cleaned.length < 4 || cleaned.length > 24) {
    return {
      valid: false,
      normalized: cleaned,
      isUnique: false,
      errorFa: 'نام کاربری باید حداقل ۴ و حداکثر ۲۴ کاراکتر باشد.',
    };
  }
  if (TAKEN_USERNAMES.has(cleaned)) {
    return {
      valid: false,
      normalized: cleaned,
      isUnique: false,
      errorFa: 'این نام کاربری قبلاً در پی‌بانک ثبت شده است؛ نام دیگری انتخاب کنید.',
    };
  }
  return {
    valid: true,
    normalized: cleaned,
    isUnique: true,
  };
}

export interface PasswordValidationResult {
  valid: boolean;
  isEnglishOnly: boolean;
  hasMinLength: boolean;
  hasLowerAndUpper: boolean;
  hasDigit: boolean;
  errorFa?: string;
}

export function validatePBankPassword(raw: string): PasswordValidationResult {
  const isEnglishOnly = raw.length > 0 && /^[\x21-\x7E]+$/.test(raw);
  const hasMinLength = raw.length >= 6;
  const hasLowerAndUpper = /[a-z]/.test(raw) && /[A-Z]/.test(raw);
  const hasDigit = /\d/.test(raw);
  const valid =
    isEnglishOnly && hasMinLength && hasLowerAndUpper && hasDigit;

  let errorFa: string | undefined;
  if (!valid) {
    if (!isEnglishOnly) {
      errorFa = 'رمز عبور باید فقط شامل کاراکترهای انگلیسی (بدون فاصله) باشد.';
    } else if (!hasMinLength) {
      errorFa = 'رمز عبور باید حداقل ۶ کاراکتر باشد.';
    } else if (!hasLowerAndUpper) {
      errorFa = 'رمز عبور باید شامل حروف کوچک و بزرگ انگلیسی (a-z و A-Z) باشد.';
    } else if (!hasDigit) {
      errorFa = 'در رمز عبور باید حداقل از یک عدد (0-9) استفاده شود.';
    }
  }

  return {
    valid,
    isEnglishOnly,
    hasMinLength,
    hasLowerAndUpper,
    hasDigit,
    errorFa,
  };
}
