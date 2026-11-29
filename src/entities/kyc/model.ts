/**
 * FSD Layer: entities/kyc
 * Clean Architecture Role: Enterprise Domain Entity — Progressive 3-Tier KYC Rules (Chapter 13)
 */

export type KycLevel = 1 | 2 | 3;

export interface KycTierSpec {
  level: KycLevel;
  titleFa: string;
  titleEn: string;
  maxBalance: number;
  maxPerTx: number;
  maxMonthly: number;
  requirementsFa: string[];
}

export function getKycLimits(level: KycLevel): KycTierSpec {
  switch (level) {
    case 1:
      return {
        level: 1,
        titleFa: 'سطح ۱ — سبک (Light)',
        titleEn: 'Level 1 — Light',
        maxBalance: 5000,
        maxPerTx: 500,
        maxMonthly: 10000,
        requirementsFa: ['شماره موبایل + کد تایید OTP', 'نام کامل کاربر'],
      };
    case 2:
      return {
        level: 2,
        titleFa: 'سطح ۲ — استاندارد (Standard)',
        titleEn: 'Level 2 — Standard',
        maxBalance: 500000,
        maxPerTx: 100000,
        maxMonthly: 1000000,
        requirementsFa: [
          'اسکن دو طرف تذکره الکترونیکی (OCR)',
          'تطبیق چهره و ویدیوی Liveness',
          'بررسی لیست تحریم‌ها (Sanctions Clean)',
        ],
      };
    case 3:
      return {
        level: 3,
        titleFa: 'سطح ۳ — پیشرفته (Enhanced)',
        titleEn: 'Level 3 — Enhanced',
        maxBalance: Number.MAX_SAFE_INTEGER,
        maxPerTx: Number.MAX_SAFE_INTEGER,
        maxMonthly: Number.MAX_SAFE_INTEGER,
        requirementsFa: [
          'تماس ویدیویی ۵ دقیقه‌ای با افسر انطباق',
          'مدرک آدرس و گواهی درآمد',
          'حساب تجاری PBank Pay و حواله بین‌المللی',
        ],
      };
  }
}
