import 'dart:async';

import 'package:flutter/material.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/security/native_security_bridge.dart';
import '../../../shared/security/secure_screen_guard.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/onboarding_validator.dart';

enum _AuthStep { welcome, phone, otp, profilePhoto }

/// 1:1 Pixel-Exact Clone of `src/components/OnboardingFlow.tsx`.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onAuthenticated,
    this.onProfileConfigured,
    this.onToggleTheme,
  });

  final VoidCallback onAuthenticated;
  final void Function({
    required String phone,
    required String username,
    required String avatarAsset,
  })? onProfileConfigured;
  final VoidCallback? onToggleTheme;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final OnboardingValidator _validator = const OnboardingValidator();

  _AuthStep _step = _AuthStep.welcome;
  String _nineDigits = '';
  String _otpDigits = '';
  int _otpResendSeconds = 60;
  bool _otpResentNotice = false;
  Timer? _resendTimer;
  String _defaultUserHandle = 'user1243';
  String? _customAvatarAsset;
  String? _errorDari;

  static const List<(AfghanTelecomCarrier, String)> _operators = <(AfghanTelecomCarrier, String)>[
    (AfghanTelecomCarrier.roshan, 'روشن'),
    (AfghanTelecomCarrier.etisalat, 'اتصالات'),
    (AfghanTelecomCarrier.awcc, 'افغان بیسیم'),
    (AfghanTelecomCarrier.atoma, 'اتوما'),
    (AfghanTelecomCarrier.salaam, 'سلام'),
  ];

  @override
  void dispose() {
    _resendTimer?.cancel();
    super.dispose();
  }

  void _startOtpCountdown() {
    _resendTimer?.cancel();
    setState(() {
      _otpResendSeconds = 60;
      _otpResentNotice = false;
    });
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_otpResendSeconds <= 1) {
        t.cancel();
        setState(() => _otpResendSeconds = 0);
      } else {
        setState(() => _otpResendSeconds -= 1);
      }
    });
  }

  String _subscriberDisplay() {
    final d = _nineDigits;
    if (d.isEmpty) return '';
    if (d.length <= 3) return d;
    if (d.length <= 6) return '${d.substring(0, 3)} ${d.substring(3)}';
    return '${d.substring(0, 3)} ${d.substring(3, 6)} ${d.substring(6)}';
  }

  int get _progressStepIndex => switch (_step) {
        _AuthStep.welcome => 0,
        _AuthStep.phone => 1,
        _AuthStep.otp => 2,
        _AuthStep.profilePhoto => 3,
      };

  void _handleDigitTap(String digit) {
    NativeSecurityBridge.instance.triggerHaptic('selection');
    setState(() {
      _errorDari = null;
      if (_step == _AuthStep.phone) {
        if (_nineDigits.length < 9) {
          _nineDigits = '$_nineDigits$digit';
        }
      } else if (_step == _AuthStep.otp) {
        if (_otpDigits.length < 5) {
          _otpDigits = '$_otpDigits$digit';
        }
      }
    });
  }

  void _handleBackspace() {
    NativeSecurityBridge.instance.triggerHaptic('selection');
    setState(() {
      _errorDari = null;
      if (_step == _AuthStep.phone && _nineDigits.isNotEmpty) {
        _nineDigits = _nineDigits.substring(0, _nineDigits.length - 1);
      } else if (_step == _AuthStep.otp && _otpDigits.isNotEmpty) {
        _otpDigits = _otpDigits.substring(0, _otpDigits.length - 1);
      }
    });
  }

  Future<void> _submitPhone() async {
    final err = _validator.validateAfghanPhone(_nineDigits);
    if (err != null) {
      await NativeSecurityBridge.instance.triggerHaptic('error');
      setState(() => _errorDari = err);
      return;
    }
    setState(() => _errorDari = null);
    if (!mounted) return;
    final p = PBankPalette.of(context);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetCtx) {
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.border)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'آیا این شماره موبایل درست است؟',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '+93 ${_subscriberDisplay()}',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: p.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: PBankPrimaryPillButton(
                      height: 52,
                      usePistachio: true,
                      label: 'بله، ارسال کد تأیید',
                      onPressed: () => Navigator.of(sheetCtx).pop(true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 52,
                    child: TextButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(false),
                      style: TextButton.styleFrom(
                        backgroundColor: p.subtle,
                        foregroundColor: p.textPrimary,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'ویرایش شماره',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );

    if (confirmed == true && mounted) {
      _startOtpCountdown();
      setState(() => _step = _AuthStep.otp);
    }
  }

  void _submitOtp() {
    if (_otpDigits.length != 5) {
      setState(() => _errorDari = 'کد ۵ رقمی را کامل وارد کنید.');
      return;
    }
    final last4 = _nineDigits.length >= 4
        ? _nineDigits.substring(_nineDigits.length - 4)
        : '1243';
    setState(() {
      _errorDari = null;
      _defaultUserHandle = last4 == '3456' ? 'user1243' : 'user$last4';
      _step = _AuthStep.profilePhoto;
    });
  }

  void _finishLogin() {
    NativeSecurityBridge.instance.triggerHaptic('success');
    widget.onProfileConfigured?.call(
      phone: '0${_subscriberDisplay()}',
      username: _defaultUserHandle,
      avatarAsset: _customAvatarAsset ?? '',
    );
    widget.onAuthenticated();
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SecureScreenGuard(
      child: Scaffold(
        backgroundColor: p.canvas,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Top Minimal Navigation Bar (`OnboardingFlow.tsx`)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    if (_step != _AuthStep.welcome)
                      PBankCircleIconButton(
                        semanticLabel: 'بازگشت',
                        onTap: () {
                          setState(() {
                            _errorDari = null;
                            if (_step == _AuthStep.phone) {
                              _step = _AuthStep.welcome;
                            } else if (_step == _AuthStep.otp) {
                              _step = _AuthStep.phone;
                            } else if (_step == _AuthStep.profilePhoto) {
                              _step = _AuthStep.otp;
                            }
                          });
                        },
                        child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                      )
                    else
                      const SizedBox(width: 44, height: 44),
                    PBankCircleIconButton(
                      semanticLabel: isDark ? 'تغییر به تم روشن' : 'تغییر به تم تاریک',
                      onTap: () => widget.onToggleTheme?.call(),
                      child: Icon(
                        isDark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
                        size: 20,
                        color: p.pistachioInk,
                      ),
                    ),
                  ],
                ),

                // Connected 3-Step Onboarding Progress Bar
                if (_progressStepIndex > 0) ...<Widget>[
                  const SizedBox(height: 12),
                  _buildProgressHeader(p),
                ],

                // Active Step Content (Overflow-safe across all viewport heights)
                Expanded(
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      return SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints.maxHeight),
                          child: IntrinsicHeight(
                            child: switch (_step) {
                              _AuthStep.welcome => _buildWelcomeStep(p),
                              _AuthStep.phone => _buildPhoneStep(p),
                              _AuthStep.otp => _buildOtpStep(p),
                              _AuthStep.profilePhoto => _buildProfilePhotoStep(p),
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressHeader(PBankPalette p) {
    const items = <(int, String)>[
      (1, 'شماره موبایل'),
      (2, 'کد تأیید'),
      (3, 'پروفایل'),
    ];
    return Row(
      children: <Widget>[
        for (var idx = 0; idx < items.length; idx++) ...<Widget>[
          if (idx > 0)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                height: 2,
                decoration: BoxDecoration(
                  color: _progressStepIndex >= items[idx].$1 ? p.pistachioInk : p.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          Flexible(
            flex: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 112),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _progressStepIndex > items[idx].$1
                            ? p.pistachioInk
                            : _progressStepIndex == items[idx].$1
                                ? const Color(0xFFA3E063)
                                : p.surface,
                        border: _progressStepIndex < items[idx].$1
                            ? Border.all(color: p.border)
                            : null,
                      ),
                      child: _progressStepIndex > items[idx].$1
                          ? Icon(
                              Icons.check_rounded,
                              size: 13,
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? const Color(0xFF0B1F0E)
                                  : const Color(0xFFA3E063),
                            )
                          : Text(
                              AfghanDariFormatters.toPersianDigits('${items[idx].$1}'),
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _progressStepIndex == items[idx].$1
                                      ? const Color(0xFF0E2412)
                                      : p.textSecondary,
                                ),
                            ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      items[idx].$2,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        fontWeight: _progressStepIndex == items[idx].$1
                            ? FontWeight.w700
                            : _progressStepIndex > items[idx].$1
                                ? FontWeight.w700
                                : FontWeight.w500,
                        color: _progressStepIndex == items[idx].$1
                            ? p.textPrimary
                            : _progressStepIndex > items[idx].$1
                                ? p.pistachioInk
                                : p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildWelcomeStep(PBankPalette p) {
    return Column(
      children: <Widget>[
        const Spacer(),
        const Center(child: PBankVaultHeroSvg(size: 144)),
        const SizedBox(height: 26),
        Text(
          'پی‌بانک',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 36,
            fontWeight: FontWeight.w700,
            height: 1.05,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'برای پیشگامان · For Pioneers',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: p.pistachioInk,
          ),
        ),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Text(
            'حساب افغانی، انتقال فوری پول و پرداخت بل برق بدون کارمزد',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 15,
              fontWeight: FontWeight.w500,
              height: 1.65,
              color: p.textSecondary,
            ),
          ),
        ),
        const Spacer(),
        PBankPrimaryPillButton(
          height: 56,
          usePistachio: true,
          label: 'شروع با شماره موبایل',
          icon: Icons.arrow_forward_rounded,
          onPressed: () => setState(() => _step = _AuthStep.phone),
        ),
      ],
    );
  }

  Widget _buildPhoneStep(PBankPalette p) {
    final activeCarrier = _validator.detectCarrier(_nineDigits);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 18),
        Text(
          'ورود به پی‌بانک',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'شماره موبایل خود را برای دریافت کد تأیید وارد کنید.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 14.5,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(height: 20),

        // Unified Single-Elevation Phone Number Bar (`+93 | 799 123 456`)
        Directionality(
          textDirection: TextDirection.ltr,
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.pistachioInk.withValues(alpha: 0.65), width: 1.5),
            ),
            child: Row(
              children: <Widget>[
                Text(
                  '+93',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: p.pistachioInk,
                  ),
                ),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  width: 1,
                  height: 24,
                  color: p.border,
                ),
                Expanded(
                  child: Text(
                    _subscriberDisplay().isEmpty ? '79 123 4567' : _subscriberDisplay(),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: _subscriberDisplay().isEmpty ? p.textSecondary : p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Quiet Unboxed Operator Line (`روشن · اتصالات · افغان بیسیم · اتوما · سلام`)
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: <Widget>[
            for (var i = 0; i < _operators.length; i++) ...<Widget>[
              if (i > 0)
                Text(
                  '·',
                  style: TextStyle(fontSize: 13, color: p.textSecondary),
                ),
              Text(
                _operators[i].$2,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12.5,
                  fontWeight:
                      activeCarrier == _operators[i].$1 ? FontWeight.w700 : FontWeight.w500,
                  color: activeCarrier == _operators[i].$1 ? p.pistachioInk : p.textSecondary,
                ),
              ),
            ],
          ],
        ),

        if (_errorDari != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _errorDari!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: p.dangerRed,
            ),
          ),
        ],

        const SizedBox(height: 18),
        PBankPrimaryPillButton(
          height: 54,
          usePistachio: true,
          label: 'دریافت کد تأیید',
          onPressed: _submitPhone,
        ),
        const Spacer(),
        _buildFlushKeypad(p),
      ],
    );
  }

  Widget _buildOtpStep(PBankPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 18),
        Text(
          'کد تأیید را وارد کنید',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              'کد ۵ رقمی به شماره ',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 14,
                color: p.textSecondary,
              ),
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '+93 ${_subscriberDisplay()}',
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
            ),
            Text(
              ' ارسال شد.',
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 14,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),

        // 5-Digit OTP Boxes (LTR)
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 290),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: List<Widget>.generate(5, (int idx) {
                  final hasChar = idx < _otpDigits.length;
                  final ch = hasChar ? _otpDigits[idx] : '';
                  final focused = _otpDigits.length == idx || (_otpDigits.length == 5 && idx == 4);
                  return Expanded(
                    child: Container(
                      height: 56,
                      margin: EdgeInsets.only(left: idx == 0 ? 0 : 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: hasChar
                              ? p.pistachioInk
                              : focused
                                  ? p.pistachioInk.withValues(alpha: 0.6)
                                  : p.border,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        hasChar ? AfghanDariFormatters.toPersianDigits(ch) : '',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Resend Countdown / Action
        Center(
          child: _otpResendSeconds > 0
              ? Text(
                  'ارسال دوباره کد تا ${AfghanDariFormatters.toPersianDigits('$_otpResendSeconds')} ثانیه دیگر',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                )
              : GestureDetector(
                  onTap: () {
                    _startOtpCountdown();
                    setState(() => _otpResentNotice = true);
                  },
                  child: Text(
                    'ارسال دوباره کد تأیید',
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: p.pistachioInk,
                    ),
                  ),
                ),
        ),
        if (_otpResentNotice) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            'کد تأیید جدید ارسال شد ✓',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: p.pistachioInk,
            ),
          ),
        ],
        if (_errorDari != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _errorDari!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: p.dangerRed,
            ),
          ),
        ],
        const SizedBox(height: 18),
        PBankPrimaryPillButton(
          height: 54,
          usePistachio: true,
          label: 'تأیید و ورود',
          onPressed: _submitOtp,
        ),
        const Spacer(),
        _buildFlushKeypad(p),
      ],
    );
  }

  Widget _buildProfilePhotoStep(PBankPalette p) {
    return Column(
      children: <Widget>[
        const Spacer(),
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            GestureDetector(
              onTap: () {
                setState(() {
                  _customAvatarAsset = _customAvatarAsset == null
                      ? 'assets/avatars/user-yousef.jpg'
                      : null;
                });
              },
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.border,
                  shape: BoxShape.circle,
                ),
                child: UserAvatarRender(
                  customPhotoAsset: _customAvatarAsset,
                  fallbackName: _defaultUserHandle,
                  size: 104,
                ),
              ),
            ),
            Positioned(
              left: 0,
              bottom: 0,
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _customAvatarAsset = 'assets/avatars/user-yousef.jpg';
                  });
                },
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFA3E063),
                    shape: BoxShape.circle,
                    border: Border.all(color: p.canvas, width: 2),
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    size: 16,
                    color: Color(0xFF0E2412),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            _defaultUserHandle,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'شناسه پیش‌فرض · تغییر خودکار نام پس از احراز هویت',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 13,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        // Real Bundled Avatar Portrait Picker Strip
        SizedBox(
          height: 54,
          child: Center(
            child: ListView(
              shrinkWrap: true,
              scrollDirection: Axis.horizontal,
              children: const <String>[
                'assets/avatars/user-yousef.jpg',
                'assets/avatars/preset-2.jpg',
                'assets/avatars/preset-3.jpg',
                'assets/avatars/preset-4.jpg',
                'assets/avatars/preset-5.jpg',
                'assets/avatars/preset-6.jpg',
              ].map((String assetPath) {
                final selected = _customAvatarAsset == assetPath;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: GestureDetector(
                    onTap: () => setState(() => _customAvatarAsset = assetPath),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 48,
                      height: 48,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? p.pistachioInk : p.border,
                          width: selected ? 2.4 : 1.0,
                        ),
                      ),
                      child: ClipOval(
                        child: Image.asset(assetPath, fit: BoxFit.cover),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            GestureDetector(
              onTap: () {
                const gallery = <String>[
                  'assets/avatars/user-yousef.jpg',
                  'assets/avatars/preset-2.jpg',
                  'assets/avatars/preset-3.jpg',
                  'assets/avatars/preset-4.jpg',
                  'assets/avatars/preset-5.jpg',
                  'assets/avatars/preset-6.jpg',
                ];
                final currentIdx =
                    _customAvatarAsset == null ? -1 : gallery.indexOf(_customAvatarAsset!);
                setState(() {
                  _customAvatarAsset = gallery[(currentIdx + 1) % gallery.length];
                });
              },
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.border),
                ),
                child: Text(
                  _customAvatarAsset != null ? 'تغییر عکس از گالری' : 'انتخاب عکس از گالری',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.pistachioInk,
                  ),
                ),
              ),
            ),
            if (_customAvatarAsset != null) ...<Widget>[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => setState(() => _customAvatarAsset = null),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.border),
                  ),
                  child: Icon(Icons.delete_outline_rounded, size: 19, color: p.dangerRed),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Text(
            'تا زمان تأیید هویت با تذکره الکترونیکی، دریافت پول و تنظیم عکس پروفایل فعال است.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13.5,
              height: 1.6,
              color: p.textSecondary,
            ),
          ),
        ),
        const Spacer(),
        PBankPrimaryPillButton(
          height: 56,
          usePistachio: true,
          label: 'ورود به پی‌بانک',
          onPressed: _finishLogin,
        ),
      ],
    );
  }

  Widget _buildFlushKeypad(PBankPalette p) {
    const rows = <List<String>>[
      <String>['1', '2', '3'],
      <String>['4', '5', '6'],
      <String>['7', '8', '9'],
      <String>['', '0', 'back'],
    ];

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: rows.map((List<String> row) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: row.map((String key) {
                if (key.isEmpty) {
                  return const Expanded(child: SizedBox(height: 48));
                }
                if (key == 'back') {
                  return Expanded(
                    child: InkWell(
                      onTap: _handleBackspace,
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        height: 48,
                        child: Icon(Icons.backspace_outlined, size: 20, color: p.textPrimary),
                      ),
                    ),
                  );
                }
                return Expanded(
                  child: InkWell(
                    onTap: () => _handleDigitTap(key),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      child: Text(
                        key,
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }
}
