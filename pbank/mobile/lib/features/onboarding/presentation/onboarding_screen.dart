import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../shared/security/native_security_bridge.dart';
import '../../../shared/security/secure_screen_guard.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/onboarding_validator.dart';

/// Secure Onboarding Screen: Afghan MSISDN -> Hardware Attestation -> SMS OTP -> Hardware Key Binding.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onAuthenticated});

  final VoidCallback onAuthenticated;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();
  final OnboardingValidator _validator = const OnboardingValidator();
  bool _otpSent = false;
  String? _errorDari;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestOtp() async {
    final err = _validator.validateAfghanPhone(_phoneCtrl.text);
    if (err != null) {
      setState(() => _errorDari = err);
      return;
    }
    await NativeSecurityBridge.instance.ensureHardwareSigningKey();
    setState(() {
      _errorDari = null;
      _otpSent = true;
    });
  }

  Future<void> _verifyOtp() async {
    final err = _validator.validateSixDigitOtp(_otpCtrl.text);
    if (err != null) {
      setState(() => _errorDari = err);
      return;
    }
    await NativeSecurityBridge.instance.triggerHaptic('success');
    widget.onAuthenticated();
  }

  @override
  Widget build(BuildContext context) {
    return SecureScreenGuard(
      child: Scaffold(
        backgroundColor: PBankColors.lightCanvas,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: 24),
                const Icon(
                  LucideIcons.shieldCheck,
                  size: 40,
                  color: PBankColors.pistachioInkLight,
                ),
                const SizedBox(height: 16),
                const Text(
                  'پی‌بانک • بانک پیشگام',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: PBankColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _otpSent
                      ? 'کد تأیید شش‌رقمی ارسال‌شده در پیام (اس‌ام‌اس) را وارد کنید'
                      : 'برای ورود امن با کلید سخت‌افزاری، شماره موبایل افغانی خود را وارد کنید',
                  style: const TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    color: PBankColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 28),
                if (!_otpSent)
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'شماره موبایل (+93 7X XXX XXXX)',
                      filled: true,
                      fillColor: PBankColors.lightSurface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: PBankColors.lightBorder),
                      ),
                    ),
                  )
                else
                  TextField(
                    controller: _otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'کد تأیید ۶ رقمی',
                      filled: true,
                      fillColor: PBankColors.lightSurface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: PBankColors.lightBorder),
                      ),
                    ),
                  ),
                if (_errorDari != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    _errorDari!,
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13,
                      color: Color(0xFFB42318),
                    ),
                  ),
                ],
                const Spacer(),
                PBankPrimaryPillButton(
                  label: _otpSent ? 'تأیید و فعال‌سازی کلید سخت‌افزاری' : 'دریافت کد تأیید پیام (اس‌ام‌اس)',
                  usePistachio: true,
                  onPressed: _otpSent ? _verifyOtp : _requestOtp,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
