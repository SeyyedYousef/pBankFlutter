/// ============================================================================
/// GOOGLE PLAY & APPLE APP STORE 2026 COMPLIANCE & PERMISSION POLICY GUARD
/// ============================================================================
/// Pure Dart shared module (zero Flutter/feature dependencies).
/// Enforces 2026 mobile store rules for financial/banking apps:
/// - Google Play 2026: targetSdk >= 36 (Android 16), 16 KB ELF page alignment,
///   zero banned/restricted permissions (SMS/Contacts/CallLog/QUERY_ALL_PACKAGES/Overlays),
///   mandatory In-App Account Deletion flow.
/// - Apple App Store 2026: Guideline 5.1.1(v) In-App Account Deletion with legal AML
///   retention notice, PrivacyInfo.xcprivacy Required Reason APIs, ATS TLS 1.3 + >=2 SPKI pins,
///   purpose strings for Face ID / Camera / NFC, zero third-party tracking.

class StoreAuditFinding {
  const StoreAuditFinding({
    required this.code,
    required this.platform,
    required this.messageDari,
  });

  final String code;
  final String platform;
  final String messageDari;
}

class AccountDeletionEligibility {
  const AccountDeletionEligibility({
    required this.eligible,
    required this.statutoryRetentionYears,
    required this.retentionDisclosureDari,
    this.blockerReasonDari,
  });

  final bool eligible;
  final int statutoryRetentionYears;
  final String retentionDisclosureDari;
  final String? blockerReasonDari;
}

class StoreCompliancePolicyAuditor {
  const StoreCompliancePolicyAuditor._();

  /// Minimum Google Play targetSdkVersion required from August 31, 2026 onward.
  static const int minGooglePlayTargetSdk2026 = 36;

  /// High-risk Android permissions that trigger automatic Google Play rejection for banking apps
  /// unless approved as Default SMS/Phone/Accessibility handler (never needed by PBank).
  static const Set<String> forbiddenPlayBankingPermissions = <String>{
    'android.permission.READ_SMS',
    'android.permission.RECEIVE_SMS',
    'android.permission.SEND_SMS',
    'android.permission.READ_CALL_LOG',
    'android.permission.READ_CONTACTS',
    'android.permission.WRITE_CONTACTS',
    'android.permission.QUERY_ALL_PACKAGES',
    'android.permission.SYSTEM_ALERT_WINDOW',
    'android.permission.BIND_ACCESSIBILITY_SERVICE',
    'android.permission.ACCESS_FINE_LOCATION',
    'android.permission.ACCESS_BACKGROUND_LOCATION',
    'android.permission.REQUEST_INSTALL_PACKAGES',
  };

  /// Audits Android configuration and declared permissions against Google Play 2026 rules.
  static List<StoreAuditFinding> auditAndroidConfig({
    required int targetSdk,
    required bool supports16KbPageSize,
    required bool allowBackup,
    required bool usesCleartextTraffic,
    required List<String> declaredPermissions,
  }) {
    final findings = <StoreAuditFinding>[];

    if (targetSdk < minGooglePlayTargetSdk2026) {
      findings.add(
        const StoreAuditFinding(
          code: 'ANDROID_TARGET_SDK_OUTDATED',
          platform: 'android',
          messageDari: 'نسخه هدف اندروید باید حداقل API 36 (اندروید ۱۶) مطابق قوانین ۲۰۲۶ گوگل‌پلی باشد.',
        ),
      );
    }
    if (!supports16KbPageSize) {
      findings.add(
        const StoreAuditFinding(
          code: 'ANDROID_16KB_PAGE_SIZE_MISSING',
          platform: 'android',
          messageDari: 'هم‌ترازی ۱۶ کیلوبایتی کتابخانه‌های بومی برای اندروید ۱۵ و ۱۶ الزامی است.',
        ),
      );
    }
    if (allowBackup) {
      findings.add(
        const StoreAuditFinding(
          code: 'ANDROID_BACKUP_ENABLED',
          platform: 'android',
          messageDari: 'پشتیبان‌گیری خودکار (allowBackup) در اپ بانکی باید غیرفعال باشد.',
        ),
      );
    }
    if (usesCleartextTraffic) {
      findings.add(
        const StoreAuditFinding(
          code: 'ANDROID_CLEARTEXT_ALLOWED',
          platform: 'android',
          messageDari: 'ترافیک رمزنگاری‌نشده HTTP باید در اندروید کاملاً مسدود باشد.',
        ),
      );
    }
    for (final perm in declaredPermissions) {
      if (forbiddenPlayBankingPermissions.contains(perm)) {
        findings.add(
          StoreAuditFinding(
            code: 'FORBIDDEN_PERMISSION:$perm',
            platform: 'android',
            messageDari: 'دسترسی محدودشده $perm با سیاست کمترین دسترسی گوگل‌پلی در تضاد است.',
          ),
        );
      }
    }
    return findings;
  }

  /// Audits iOS configuration against Apple App Store 2026 financial app guidelines.
  static List<StoreAuditFinding> auditIosConfig({
    required bool allowsArbitraryLoads,
    required int pinnedSpkiKeyCount,
    required bool hasPrivacyManifest,
    required bool privacyTrackingEnabled,
    required bool hasFaceIdDescription,
    required bool hasCameraDescription,
    required bool hasNfcDescription,
    required bool hasExportComplianceKey,
  }) {
    final findings = <StoreAuditFinding>[];

    if (allowsArbitraryLoads) {
      findings.add(
        const StoreAuditFinding(
          code: 'IOS_ATS_ARBITRARY_LOADS',
          platform: 'ios',
          messageDari: 'گزینه NSAllowsArbitraryLoads در اپ بانکی iOS باید غیرفعال باشد.',
        ),
      );
    }
    if (pinnedSpkiKeyCount < 2) {
      findings.add(
        const StoreAuditFinding(
          code: 'IOS_INSUFFICIENT_SPKI_PINS',
          platform: 'ios',
          messageDari: 'برای پین‌کردن گواهینامه در iOS وجود حداقل دو کلید (اصلی و پشتیبان) الزامی است.',
        ),
      );
    }
    if (!hasPrivacyManifest) {
      findings.add(
        const StoreAuditFinding(
          code: 'IOS_PRIVACY_MANIFEST_MISSING',
          platform: 'ios',
          messageDari: 'فایل PrivacyInfo.xcprivacy برای پذیرش در اپ‌استور الزامی است.',
        ),
      );
    }
    if (privacyTrackingEnabled) {
      findings.add(
        const StoreAuditFinding(
          code: 'IOS_THIRD_PARTY_TRACKING_ENABLED',
          platform: 'ios',
          messageDari: 'ردیابی تبلیغاتی در اپلیکیشن بانکی مجاز نیست.',
        ),
      );
    }
    if (!hasFaceIdDescription || !hasCameraDescription || !hasNfcDescription) {
      findings.add(
        const StoreAuditFinding(
          code: 'IOS_USAGE_DESCRIPTION_MISSING',
          platform: 'ios',
          messageDari: 'توضیح دسترسی Face ID، کمره و NFC باید به زبان واضح در Info.plist ثبت شود.',
        ),
      );
    }
    if (!hasExportComplianceKey) {
      findings.add(
        const StoreAuditFinding(
          code: 'IOS_EXPORT_COMPLIANCE_MISSING',
          platform: 'ios',
          messageDari: 'کلید ITSAppUsesNonExemptEncryption باید در Info.plist تعریف شود.',
        ),
      );
    }
    return findings;
  }

  /// Evaluates Apple Guideline 5.1.1(v) & Google Play In-App Account Deletion eligibility
  /// while transparently disclosing Afghanistan DAB / FinTRACA 10-year AML record retention.
  static AccountDeletionEligibility evaluateAccountDeletion({
    required int walletBalanceAfn,
    required int pendingUndoTransferCount,
    required bool hasActiveDispute,
  }) {
    const retentionDisclosure =
        'اطلاعات پروفایل، نشست‌های فعال و کلیدهای محلی بلافاصله پاک می‌شوند. طبق قانون مبارزه با پول‌شویی د افغانستان بانک و فینتراکا، سوابق دفترکل و احراز هویت به‌صورت آرشیو امن به مدت ۱۰ سال نگهداری می‌گردد.';

    if (walletBalanceAfn > 0) {
      return const AccountDeletionEligibility(
        eligible: false,
        statutoryRetentionYears: 10,
        retentionDisclosureDari: retentionDisclosure,
        blockerReasonDari:
            'پیش از حذف حساب، لطفاً موجودی افغانی باقی‌مانده خود را به حساب دیگری منتقل کنید تا موجودی صفر شود.',
      );
    }
    if (pendingUndoTransferCount > 0) {
      return const AccountDeletionEligibility(
        eligible: false,
        statutoryRetentionYears: 10,
        retentionDisclosureDari: retentionDisclosure,
        blockerReasonDari:
            'یک تراکنش در پنجره ۱۰ ثانیه‌ای در حال تسویه است؛ پس از تکمیل آن دوباره اقدام کنید.',
      );
    }
    if (hasActiveDispute) {
      return const AccountDeletionEligibility(
        eligible: false,
        statutoryRetentionYears: 10,
        retentionDisclosureDari: retentionDisclosure,
        blockerReasonDari:
            'به دلیل پرونده باز پیگیری مغایرت کارتی، امکان حذف حساب تا زمان بسته شدن پرونده وجود ندارد.',
      );
    }
    return const AccountDeletionEligibility(
      eligible: true,
      statutoryRetentionYears: 10,
      retentionDisclosureDari: retentionDisclosure,
    );
  }
}
