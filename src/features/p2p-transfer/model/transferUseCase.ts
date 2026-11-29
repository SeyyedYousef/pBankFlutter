/**
 * FSD Layer: features/p2p-transfer/model
 * Clean Architecture Role: Application Use-Case — Transfer Validation, Service Fees & Real-Time AML Engine
 */

import { formatAFN } from '../../../shared/lib/formatters';
import { getKycLimits, type KycLevel } from '../../../entities/kyc/model';
import type { TransactionType } from '../../../entities/ledger/model';

export function calculateServiceFee(type: TransactionType, _amount: number): number {
  switch (type) {
    case 'p2p_transfer':
    case 'deposit':
    case 'mobile_topup':
    case 'tax':
    case 'charity':
    case 'zakat':
    case 'merchant_payment':
      return 0;
    case 'utility_bill':
      return 5; // 5 AFN per Chapter 10
    case 'ticket':
      return 50; // 50 AFN per Chapter 10
    default:
      return 0;
  }
}

export interface TransferValidationInput {
  amount: number;
  balance: number;
  kycLevel: KycLevel;
  monthlySpent: number;
  txType?: TransactionType;
}

export interface TransferValidationResult {
  valid: boolean;
  errorCode?:
    | 'INVALID_AMOUNT'
    | 'INSUFFICIENT_BALANCE'
    | 'KYC_LIMIT_EXCEEDED'
    | 'MONTHLY_LIMIT_EXCEEDED';
  errorMessageFa?: string;
  shortage?: number;
  fee: number;
  total: number;
}

export function validateTransfer(input: TransferValidationInput): TransferValidationResult {
  const txType = input.txType ?? 'p2p_transfer';
  const fee = calculateServiceFee(txType, input.amount);
  const total = input.amount + fee;

  if (!Number.isFinite(input.amount) || input.amount < 10) {
    return {
      valid: false,
      errorCode: 'INVALID_AMOUNT',
      errorMessageFa: 'حداقل مبلغ قابل انتقال ۱۰ افغانی است.',
      fee,
      total,
    };
  }

  if (total > input.balance) {
    const shortage = total - input.balance;
    return {
      valid: false,
      errorCode: 'INSUFFICIENT_BALANCE',
      errorMessageFa: `موجودی کافی نیست. کسری: ${formatAFN(shortage)} افغانی.`,
      shortage,
      fee,
      total,
    };
  }

  const limits = getKycLimits(input.kycLevel);
  if (input.amount > limits.maxPerTx) {
    return {
      valid: false,
      errorCode: 'KYC_LIMIT_EXCEEDED',
      errorMessageFa: `سقف هر تراکنش در ${limits.titleFa} حداکثر ${formatAFN(limits.maxPerTx)} افغانی است. برای مبالغ بالاتر سطح KYC را ارتقا دهید.`,
      fee,
      total,
    };
  }

  if (input.monthlySpent + input.amount > limits.maxMonthly) {
    return {
      valid: false,
      errorCode: 'MONTHLY_LIMIT_EXCEEDED',
      errorMessageFa: `سقف ماهانه شما (${formatAFN(limits.maxMonthly)} افغانی) تکمیل شده است.`,
      fee,
      total,
    };
  }

  return {
    valid: true,
    fee,
    total,
  };
}

export interface AmlRiskInput {
  amount: number;
  isNewRecipient: boolean;
  recentTxCount5Min: number;
  avgTransactionAmount: number;
}

export interface AmlRiskEvaluation {
  score: number;
  action: 'AUTO_APPROVE' | 'ENHANCED_MONITORING' | 'MANUAL_REVIEW' | 'AUTO_BLOCK';
  labelFa: string;
  triggeredRules: string[];
}

export function evaluateTransactionRisk(input: AmlRiskInput): AmlRiskEvaluation {
  let score = 8; // baseline safe score
  const triggeredRules: string[] = [];

  if (input.recentTxCount5Min > 10) {
    score += 25;
    triggeredRules.push('V1: تعداد تراکنش بالا در ۵ دقیقه');
  }
  if (input.isNewRecipient && input.amount > 5000) {
    score += 20;
    triggeredRules.push('B2: گیرنده جدید با مبلغ بالای ۵,۰۰۰ افغانی');
  }
  if (input.avgTransactionAmount > 0 && input.amount > 10 * input.avgTransactionAmount) {
    score += 30;
    triggeredRules.push('B1: مبلغ بیش از ۱۰ برابر میانگین کاربر');
  }
  if (input.amount >= 9000 && input.amount <= 10000) {
    score += 15;
    triggeredRules.push('V4: الگوی نزدیک به سقف گزارش‌دهی');
  }

  score = Math.min(100, score);

  if (score <= 30) {
    return {
      score,
      action: 'AUTO_APPROVE',
      labelFa: 'تأیید خودکار (ریسک پایین)',
      triggeredRules,
    };
  }
  if (score <= 50) {
    return {
      score,
      action: 'ENHANCED_MONITORING',
      labelFa: 'پایش هوشمند (تأیید با ثبت لاگ)',
      triggeredRules,
    };
  }
  if (score <= 70) {
    return {
      score,
      action: 'MANUAL_REVIEW',
      labelFa: 'نیازمند تأیید بیومتریک مضاعف',
      triggeredRules,
    };
  }
  return {
    score,
    action: 'AUTO_BLOCK',
    labelFa: 'مسدود شده توسط موتور ضدتقلب',
    triggeredRules,
  };
}
