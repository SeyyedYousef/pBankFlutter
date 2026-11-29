/**
 * FSD Layer: features/islamic-finance/model
 * Clean Architecture Role: Application Use-Case — Sharia Zakat Nisab & 2.5% Calculation (Chapter 15)
 */

export interface ZakatInput {
  cashAFN: number;
  goldGrams: number;
  silverGrams: number;
  goldPricePerGramAFN?: number;
  silverPricePerGramAFN?: number;
}

export interface ZakatResult {
  totalWealthAFN: number;
  nisabAFN: number;
  isEligible: boolean;
  zakatDueAFN: number;
}

export function calculateZakat(input: ZakatInput): ZakatResult {
  const goldPrice = input.goldPricePerGramAFN ?? 7000; // ~7,000 AFN per gram
  const silverPrice = input.silverPricePerGramAFN ?? 85; // ~85 AFN per gram
  const cash = Math.max(0, input.cashAFN || 0);
  const goldVal = Math.max(0, input.goldGrams || 0) * goldPrice;
  const silverVal = Math.max(0, input.silverGrams || 0) * silverPrice;

  const totalWealthAFN = Math.round(cash + goldVal + silverVal);
  // Sharia Nisab = 85 grams of gold
  const nisabAFN = Math.round(85 * goldPrice);
  const isEligible = totalWealthAFN >= nisabAFN;
  const zakatDueAFN = isEligible ? Math.round(totalWealthAFN * 0.025) : 0;

  return {
    totalWealthAFN,
    nisabAFN,
    isEligible,
    zakatDueAFN,
  };
}
