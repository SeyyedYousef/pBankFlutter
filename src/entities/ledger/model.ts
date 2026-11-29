/**
 * FSD Layer: entities/ledger
 * Clean Architecture Role: Enterprise Domain Entity — TigerBeetle Double-Entry Ledger & Sharia Contracts
 */

import { toEnglishDigits } from '../../shared/lib/formatters';

export type TransactionType =
  | 'p2p_transfer'
  | 'deposit'
  | 'mobile_topup'
  | 'utility_bill'
  | 'tax'
  | 'ticket'
  | 'charity'
  | 'zakat'
  | 'merchant_payment';

export type ShariaContract =
  | 'Wadiah' // ودیعه — امانت بدون سود، با ضمانت
  | 'Wakalah' // وکالت — پرداخت و خدمات با کارمزد مشخص
  | 'Hawala' // حواله — انتقال وجه اسلامی
  | 'Mudarabah' // مضاربه — مشارکت در سود واقعی
  | 'Tabarru'; // تبرع — خیریه، زکات و صدقه

export type NetworkState = 'online' | 'slow' | 'offline';

export interface TransactionRecord {
  id: string;
  referenceId: string;
  tbTransferId: string;
  type: TransactionType;
  direction: 'in' | 'out';
  amount: number; // in AFN
  fee: number; // in AFN
  counterpartyName: string;
  counterpartyPhone?: string;
  provider?: string;
  shariaContract: ShariaContract;
  shariaLabelFa: string;
  status: 'completed' | 'pending' | 'queued_offline';
  description: string;
  createdAt: string;
  timestampMs: number;
  amlScore: number;
}

export function getShariaContractForType(type: TransactionType): {
  contract: ShariaContract;
  labelFa: string;
} {
  switch (type) {
    case 'p2p_transfer':
      return { contract: 'Hawala', labelFa: 'عقد حواله اسلامی (بدون کارمزد)' };
    case 'deposit':
      return { contract: 'Wadiah', labelFa: 'عقد ودیعه (امانت بدون ربا با ضمانت ۱۰۰٪)' };
    case 'charity':
    case 'zakat':
      return { contract: 'Tabarru', labelFa: 'عقد تبرع و زکات شرعی (کمیسیون صفر)' };
    case 'mobile_topup':
    case 'utility_bill':
    case 'tax':
    case 'ticket':
    case 'merchant_payment':
    default:
      return { contract: 'Wakalah', labelFa: 'عقد وکالت در پرداخت' };
  }
}

export function filterTransactions(
  transactions: TransactionRecord[],
  filter: 'all' | 'in' | 'out' | 'services',
  searchQuery: string
): TransactionRecord[] {
  const q = toEnglishDigits(searchQuery.trim().toLowerCase());
  return transactions.filter((tx) => {
    if (filter === 'in' && tx.direction !== 'in') return false;
    if (filter === 'out' && tx.direction !== 'out') return false;
    if (
      filter === 'services' &&
      !['mobile_topup', 'utility_bill', 'tax', 'ticket', 'charity', 'zakat'].includes(tx.type)
    ) {
      return false;
    }

    if (!q) return true;
    const haystack = toEnglishDigits(
      `${tx.counterpartyName} ${tx.description} ${tx.referenceId} ${tx.provider ?? ''} ${tx.amount}`
    ).toLowerCase();
    return haystack.includes(q);
  });
}
