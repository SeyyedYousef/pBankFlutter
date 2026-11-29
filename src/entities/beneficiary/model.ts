/**
 * FSD Layer: entities/beneficiary
 * Clean Architecture Role: Enterprise Domain Entity — Beneficiary, Smart 5-People Ranking & Afghan Operator Detection
 */

import { toEnglishDigits } from '../../shared/lib/formatters';

export interface Beneficiary {
  id: string;
  name: string;
  username?: string;
  avatarUrl?: string;
  phone: string;
  city: string;
  tag: 'family' | 'friend' | 'business';
  avatarColor: string;
  isPBankMember: boolean;
  isFavorite?: boolean;
  memberSince?: string;
  /** Smart TikTok/Instagram-style affinity score (frequency + manual boost) */
  interactionScore?: number;
  /** Timestamp (ms) of most recent transfer or manual selection — rightmost slot (#1) has highest recency */
  lastInteractionAt?: number;
}

/**
 * Smart "5 People" (پنج مخاطب پیشگام) Ranking Algorithm:
 * - Automatically picks 5 PBank members from the user's contacts.
 * - Anyone the user recently sent money to or selected (`lastInteractionAt`) moves to index 0
 *   (the rightmost slot in RTL, right next to the "خرید پریمیوم" card).
 * - Falls back to `interactionScore` and default contact order when timestamps are equal.
 */
export function getSmartFiveContacts(beneficiaries: Beneficiary[]): Beneficiary[] {
  return beneficiaries
    .filter((b) => b.isPBankMember)
    .slice()
    .sort((a, b) => {
      const timeDiff = (b.lastInteractionAt || 0) - (a.lastInteractionAt || 0);
      if (timeDiff !== 0) return timeDiff;
      const scoreDiff = (b.interactionScore || 0) - (a.interactionScore || 0);
      if (scoreDiff !== 0) return scoreDiff;
      return 0;
    })
    .slice(0, 5);
}

export function detectAfghanOperator(phone: string): {
  id: 'roshan' | 'etisalat' | 'awcc' | 'atoma' | 'salaam' | 'unknown';
  nameFa: string;
  nameEn: string;
  color: string;
} {
  const clean = toEnglishDigits(phone).replace(/\D/g, '');
  const local = clean.startsWith('0093')
    ? '0' + clean.slice(4)
    : clean.startsWith('93')
      ? '0' + clean.slice(2)
      : clean.startsWith('7')
        ? '0' + clean
        : clean;

  if (local.startsWith('079') || local.startsWith('072')) {
    return { id: 'roshan', nameFa: 'روشن', nameEn: 'Roshan', color: '#E11D48' };
  }
  if (local.startsWith('078') || local.startsWith('073')) {
    return { id: 'etisalat', nameFa: 'اتصالات', nameEn: 'Etisalat', color: '#10B981' };
  }
  if (local.startsWith('070') || local.startsWith('071')) {
    return { id: 'awcc', nameFa: 'افغان بیسیم', nameEn: 'AWCC', color: '#3B82F6' };
  }
  if (local.startsWith('077') || local.startsWith('076')) {
    return { id: 'atoma', nameFa: 'اتوما', nameEn: 'ATOMA', color: '#F59E0B' };
  }
  if (local.startsWith('074')) {
    return { id: 'salaam', nameFa: 'سلام', nameEn: 'Salaam', color: '#8B5CF6' };
  }
  return { id: 'unknown', nameFa: '', nameEn: '', color: '#215928' };
}
