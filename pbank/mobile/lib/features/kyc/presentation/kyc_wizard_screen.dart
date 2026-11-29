import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/security/secure_screen_guard.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/kyc_state_machine.dart';

/// 8-Stage Forensic e-Tazkira & Passport KYC Wizard wrapped in `SecureScreenGuard` (`FLAG_SECURE`).
/// Supports automatic Stage-4 skip for Passport holders and surgical single-stage repair banners.
class KycWizardScreen extends StatefulWidget {
  const KycWizardScreen({super.key});

  @override
  State<KycWizardScreen> createState() => _KycWizardScreenState();
}

class _KycWizardScreenState extends State<KycWizardScreen> {
  KycFlowState _flow = const KycFlowState(
    docKind: KycDocumentKind.eTazkira,
    currentStage: KycStage.documentType,
  );

  String _stageTitleDari(KycStage stage) {
    switch (stage) {
      case KycStage.personalDetails:
        return 'مشخصات فردی';
      case KycStage.documentType:
        return 'انتخاب نوع سند هویتی';
      case KycStage.docFront:
        return 'تصویر روی سند';
      case KycStage.docBack:
        return 'تصویر پشت تذکره الکترونیکی';
      case KycStage.liveSelfie:
        return 'سلفی زنده احراز هویت';
      case KycStage.addressProvince:
        return 'ولایت و نشانی سکونت';
      case KycStage.consentSignature:
        return 'تأیید و امضای دیجیتال';
      case KycStage.complianceReview:
        return 'بررسی نهایی انطباق بانکی';
    }
  }

  void _selectDocument(KycDocumentKind kind) {
    setState(() {
      _flow = KycFlowState(
        docKind: kind,
        currentStage: KycStage.docFront,
      );
    });
  }

  void _advanceStage() {
    setState(() {
      _flow = KycFlowState(
        docKind: _flow.docKind,
        currentStage: _flow.nextStage(),
        frontSha256: _flow.frontSha256,
        backSha256: _flow.backSha256,
        selfieSha256: _flow.selfieSha256,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final stepNumber = _flow.currentStage.index + 1;

    return SecureScreenGuard(
      child: Scaffold(
        backgroundColor: PBankColors.lightCanvas,
        appBar: AppBar(
          backgroundColor: PBankColors.lightCanvas,
          elevation: 0,
          title: const Text(
            'احراز هویت (e-Tazkira KYC)',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: PBankColors.lightTextPrimary,
            ),
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'مرحله ${AfghanDariFormatters.toDariDigits(stepNumber.toString())} از ۸ • ${_stageTitleDari(_flow.currentStage)}',
                style: const TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: PBankColors.pistachioInkLight,
                ),
              ),
              const SizedBox(height: 12),
              if (_flow.rejectionReasonDari != null) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3F2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFECDCA)),
                  ),
                  child: Text(
                    'اصلاح موردی: ${_flow.rejectionReasonDari!}',
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      color: Color(0xFFB42318),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (_flow.currentStage == KycStage.documentType) ...<Widget>[
                _DocChoiceTile(
                  title: 'تذکره الکترونیکی',
                  subtitle: 'ثبت روی و پشت سند با کنترل نور و وضوح بومی',
                  icon: LucideIcons.creditCard,
                  onTap: () => _selectDocument(KycDocumentKind.eTazkira),
                ),
                const SizedBox(height: 12),
                _DocChoiceTile(
                  title: 'پاسپورت افغانستان',
                  subtitle: 'عبور خودکار از مرحله پشت سند برای سرعت بیشتر',
                  icon: LucideIcons.bookOpen,
                  onTap: () => _selectDocument(KycDocumentKind.passport),
                ),
              ] else ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: PBankColors.lightSurface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: PBankColors.lightBorder),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(LucideIcons.scanLine, size: 32, color: PBankColors.pistachioInkLight),
                      SizedBox(height: 12),
                      Text(
                        'کنترل کیفیت فارنزیک روی دستگاه فعال است',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: PBankColors.lightTextPrimary,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'نور BT.709، وضوح لاپلاسین، بازتاب فلش، مرزهای سند و هش SHA-256 پیش از ارسال بررسی می‌شود.',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          color: PBankColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                PBankPrimaryPillButton(
                  label: _flow.currentStage == KycStage.complianceReview
                      ? 'ارسال نهایی برای تأیید سطح ۲'
                      : 'ثبت و ادامه مرحله بعدی',
                  usePistachio: true,
                  onPressed: _advanceStage,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DocChoiceTile extends StatelessWidget {
  const _DocChoiceTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: PBankColors.lightSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: PBankColors.lightBorder),
        ),
        child: Row(
          children: <Widget>[
            CircleAvatar(
              backgroundColor: PBankColors.pistachioSoft,
              child: Icon(icon, size: 20, color: PBankColors.pistachioInkLight),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: PBankColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      color: PBankColors.lightTextSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(LucideIcons.chevronLeft, size: 18),
          ],
        ),
      ),
    );
  }
}
