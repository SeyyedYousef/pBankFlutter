/**
 * Public Domain & Use-Case Barrel API
 * Re-exports strictly layered FSD v2.1 + Clean Architecture modules:
 *   shared/lib -> entities/{kyc,beneficiary,ledger} -> features/{p2p-transfer,islamic-finance}
 */

export {
  toPersianDigits,
  toEnglishDigits,
  formatAFN,
  groupDigitsLTR,
  numberToPersianWords,
  maskRecipientName,
  maskPhone,
  normalizeAfghanPhone,
  validateAfghanPhone,
  validateOtpCode,
  validateTelegramUsername,
  type PasswordValidationResult,
  validatePBankPassword,
} from '../shared/lib/formatters';

export {
  type KycLevel,
  type KycTierSpec,
  getKycLimits,
} from '../entities/kyc/model';

export {
  type Beneficiary,
  getSmartFiveContacts,
  detectAfghanOperator,
} from '../entities/beneficiary/model';

export {
  type TransactionType,
  type ShariaContract,
  type NetworkState,
  type TransactionRecord,
  getShariaContractForType,
  filterTransactions,
} from '../entities/ledger/model';

export {
  calculateServiceFee,
  type TransferValidationInput,
  type TransferValidationResult,
  validateTransfer,
  type AmlRiskInput,
  type AmlRiskEvaluation,
  evaluateTransactionRisk,
} from '../features/p2p-transfer/model/transferUseCase';

export {
  type ZakatInput,
  type ZakatResult,
  calculateZakat,
} from '../features/islamic-finance/model/zakatUseCase';
