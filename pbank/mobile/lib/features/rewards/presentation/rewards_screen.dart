import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';

/// Minimal Rewards Screen matching Home & Services Platinum Daylight visual grammar:
/// - Top calm canvas with 44px claimable AFN vault, dual 52px pills, 7-day Streak Shield strip
/// - Edge-to-edge white `32px` rounded sheet with hairline rows for 3-1-4 Pulse & Season 1 (164 AFN cap)
class RewardsScreen extends StatelessWidget {
  const RewardsScreen({
    super.key,
    required this.snapshot,
    required this.onInstantClaim,
  });

  final RewardsSnapshotEntity snapshot;
  final VoidCallback onInstantClaim;

  @override
  Widget build(BuildContext context) {
    final progressRatio = (snapshot.season1ClaimedAfn / snapshot.season1CapAfn).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: PBankColors.lightCanvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'پاداش‌ها • ${snapshot.tierNameDari}',
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: PBankColors.lightTextPrimary,
                        ),
                      ),
                      Text(
                        'بازگشت نقدی ${snapshot.cashbackPercentLabel}',
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: PBankColors.pistachioInkLight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'آماده انتقال به موجودی',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      color: PBankColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AfghanDariFormatters.formatAfn(snapshot.claimableVaultAfn),
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 44,
                      fontWeight: FontWeight.w700,
                      height: 1.05,
                      color: PBankColors.lightTextPrimary,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 18),
                  PBankPrimaryPillButton(
                    label: 'برداشت فوری به موجودی',
                    icon: LucideIcons.sparkles,
                    usePistachio: true,
                    onPressed: snapshot.claimableVaultAfn > 0 ? onInstantClaim : null,
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'زنجیره فعالیت: ${AfghanDariFormatters.toDariDigits(snapshot.streakDays.toString())} روز',
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: PBankColors.lightTextPrimary,
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          const Icon(
                            LucideIcons.shieldCheck,
                            size: 15,
                            color: PBankColors.pistachioInkLight,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${AfghanDariFormatters.toDariDigits(snapshot.streakShields.toString())} سپر محافظت',
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              color: PBankColors.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: PBankColors.lightSurface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                ),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: <Widget>[
                    const Text(
                      'چرخه پالس ۳-۱-۴ هفته',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: PBankColors.lightTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _PulseRow(
                      title: 'انتقال پول به دوستان',
                      progress: '${AfghanDariFormatters.toDariDigits(snapshot.p2pDone.toString())} از ۳',
                      done: snapshot.p2pDone >= 3,
                    ),
                    const Divider(color: PBankColors.lightBorder, height: 1),
                    _PulseRow(
                      title: 'پرداخت بل برق یا کریدت موبایل',
                      progress: '${AfghanDariFormatters.toDariDigits(snapshot.billsDone.toString())} از ۱',
                      done: snapshot.billsDone >= 1,
                    ),
                    const Divider(color: PBankColors.lightBorder, height: 1),
                    _PulseRow(
                      title: 'حضور فعال هفتگی',
                      progress: '${AfghanDariFormatters.toDariDigits(snapshot.activeDaysDone.toString())} از ۴',
                      done: snapshot.activeDaysDone >= 4,
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'سقف فصل اول: ${AfghanDariFormatters.formatAfn(snapshot.season1ClaimedAfn)} از ${AfghanDariFormatters.formatAfn(snapshot.season1CapAfn)}',
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13,
                        color: PBankColors.lightTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progressRatio,
                        minHeight: 8,
                        backgroundColor: PBankColors.lightSurfaceMuted,
                        color: PBankColors.pistachioFill,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PulseRow extends StatelessWidget {
  const _PulseRow({
    required this.title,
    required this.progress,
    required this.done,
  });

  final String title;
  final String progress;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: <Widget>[
          Icon(
            done ? LucideIcons.checkCircle2 : LucideIcons.circle,
            size: 18,
            color: done ? PBankColors.pistachioInkLight : PBankColors.lightTextMuted,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: PBankColors.lightTextPrimary,
              ),
            ),
          ),
          Text(
            progress,
            style: const TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: PBankColors.lightTextSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
