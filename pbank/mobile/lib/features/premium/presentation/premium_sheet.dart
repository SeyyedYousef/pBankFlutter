import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';

/// PBank Premium Sheet: 2026 Behavioral Decoy Pricing (`590 AFN / 6 months` Hero Anchor)
/// and all 9 native capabilities.
class PremiumSubscriptionSheet extends StatelessWidget {
  const PremiumSubscriptionSheet({super.key, required this.onActivateSixMonth});

  final VoidCallback onActivateSixMonth;

  static const List<String> _nineEntitlements = <String>[
    'تیک تأیید پیشگام کنار نام شما در تمام تراکنش‌ها',
    'کارت پلاتینیوم اختصاصی با طراحی فلزی برس‌خورده',
    'نمایش وضعیت «دیده شد» برای انتقال‌های پول',
    'شناسه کوتاه اختصاصی پی‌بانک (@name)',
    'کارمزد صفر برای پرداخت بل برق برشنا',
    'بازگشت نقدی ۳.۱۴٪ روی خدمات و کریدت موبایل',
    'دو سپر محافظت زنجیره فعالیت در هر ماه',
    'پشتیبانی اولویت‌دار ۲۴ ساعته در کابل',
    'خروجی PDF صورت‌حساب رسمی با مهر دیجیتال',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: PBankColors.lightSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'اشتراک پلاتینیوم پی‌بانک',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: PBankColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: PBankColors.platinumCardGradient,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'پیشنهاد ویژه ۶ ماهه',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: PBankColors.pistachioInkDark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AfghanDariFormatters.formatAfn(590),
                  style: const TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    color: PBankColors.darkTextPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'معادل ۹۸ افغانی در ماه • صرفه‌جویی ۳۴٪ نسبت به پلن ماهانه ۱۴۹ افغانی',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    color: PBankColors.darkTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ..._nineEntitlements.map(
            (String perk) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.check,
                    size: 16,
                    color: PBankColors.pistachioInkLight,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      perk,
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        color: PBankColors.lightTextPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          PBankPrimaryPillButton(
            label: 'فعال‌سازی پلن ۶ ماهه (۵۹۰ افغانی)',
            usePistachio: true,
            onPressed: onActivateSixMonth,
          ),
        ],
      ),
    );
  }
}
