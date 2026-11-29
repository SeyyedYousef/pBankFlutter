import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/security/native_security_bridge.dart';
import '../../../shared/security/secure_screen_guard.dart';
import '../../../shared/ui/pbank_tokens.dart';

/// AfPay `9704` White Card Screen:
/// - Brushed Metallic Platinum surface (`145deg: #252B27 -> #151917 -> #0E110F`)
/// - Instant Freeze/Unfreeze toggle, DAB daily POS/ATM limit sliders, and `SecureScreenGuard` protection
class WhiteCardScreen extends StatefulWidget {
  const WhiteCardScreen({super.key});

  @override
  State<WhiteCardScreen> createState() => _WhiteCardScreenState();
}

class _WhiteCardScreenState extends State<WhiteCardScreen> {
  bool _isFrozen = false;
  bool _onlineEnabled = true;
  double _dailyPosLimitAfn = 100000;

  Future<void> _toggleFreeze() async {
    await NativeSecurityBridge.instance.triggerHaptic('heavy');
    setState(() => _isFrozen = !_isFrozen);
  }

  @override
  Widget build(BuildContext context) {
    return SecureScreenGuard(
      child: Scaffold(
        backgroundColor: PBankColors.lightCanvas,
        appBar: AppBar(
          backgroundColor: PBankColors.lightCanvas,
          elevation: 0,
          title: const Text(
            'کارت سفید AfPay',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: PBankColors.lightTextPrimary,
            ),
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Container(
                height: 204,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: PBankColors.platinumCardGradient,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: _isFrozen ? const Color(0xFFF97066) : PBankColors.darkBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        const Text(
                          'پی‌بانک • پلاتینیوم',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: PBankColors.darkTextPrimary,
                          ),
                        ),
                        Text(
                          _isFrozen ? 'منجمد شده' : 'AfPay فعال',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _isFrozen
                                ? const Color(0xFFFDA29B)
                                : PBankColors.pistachioInkDark,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      AfghanDariFormatters.formatMaskedAfPayPan('4829'),
                      style: const TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 20,
                        letterSpacing: 1.5,
                        color: PBankColors.darkTextPrimary,
                      ),
                    ),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'احمد فواد صافی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            color: PBankColors.darkTextSecondary,
                          ),
                        ),
                        Text(
                          'AFN • 09/29',
                          style: TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 12,
                            color: PBankColors.darkTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.snowflake),
                      title: const Text(
                        'انجماد فوری کارت',
                        style: TextStyle(fontFamily: 'Vazirmatn', fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'مسدودسازی موقت تمام خریدها و خودپردازها در کمتر از ۱ ثانیه',
                        style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 12),
                      ),
                      value: _isFrozen,
                      onChanged: (_) => _toggleFreeze(),
                    ),
                    const Divider(color: PBankColors.lightBorder),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.globe),
                      title: const Text(
                        'خرید آنلاین (eCom)',
                        style: TextStyle(fontFamily: 'Vazirmatn', fontWeight: FontWeight.w600),
                      ),
                      value: _onlineEnabled,
                      onChanged: (bool val) => setState(() => _onlineEnabled = val),
                    ),
                    const Divider(color: PBankColors.lightBorder),
                    const SizedBox(height: 12),
                    Text(
                      'سقف خرید روزانه (POS): ${AfghanDariFormatters.formatAfn(_dailyPosLimitAfn.round())}',
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: PBankColors.lightTextPrimary,
                      ),
                    ),
                    Slider(
                      value: _dailyPosLimitAfn,
                      min: 10000,
                      max: 250000,
                      divisions: 24,
                      activeColor: PBankColors.pistachioInkLight,
                      onChanged: (double v) => setState(() => _dailyPosLimitAfn = v),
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
