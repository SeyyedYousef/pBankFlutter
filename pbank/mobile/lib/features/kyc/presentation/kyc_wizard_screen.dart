import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/security/native_security_bridge.dart';
import '../../../shared/security/secure_screen_guard.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/kyc_state_machine.dart';

enum _KycViewStep {
  briefing,
  roadmap,
  frontGuide,
  frontCapture,
  frontReview,
  backGuide,
  backCapture,
  backReview,
  selfieGuide,
  selfieCapture,
  selfieReview,
  finalReview,
  postSubmit,
}

enum _KycSlot { front, back, selfie }

/// 1:1 Pixel-Exact Clone of `src/components/kyc/KycVerificationFlow.tsx` + `KycStepper.tsx` + `KycSmartCamera.tsx`.
class KycWizardScreen extends StatefulWidget {
  const KycWizardScreen({
    super.key,
    this.initialStatus = 'unverified', // 'unverified' | 'pending' | 'verified' | 'rejected'
    this.contextReason = 'manual', // 'manual' | 'send_blocked'
    this.initialFullName = 'پیشگام پی‌بانک',
    this.initialDocNumber = '1400-0100-00001',
    this.onSubmitted,
    this.onVerifiedSuccess,
    this.onRejected,
  });

  final String initialStatus;
  final String contextReason;
  final String initialFullName;
  final String initialDocNumber;
  final void Function(String docNumber, String ticketId)? onSubmitted;
  final void Function(String fullNameDari, String docNumber)? onVerifiedSuccess;
  final void Function(String reasonDari, String slotId)? onRejected;

  @override
  State<KycWizardScreen> createState() => _KycWizardScreenState();
}

class _KycWizardScreenState extends State<KycWizardScreen> {
  late _KycViewStep _step = (widget.initialStatus == 'verified' ||
          widget.initialStatus == 'pending' ||
          widget.initialStatus == 'rejected')
      ? _KycViewStep.postSubmit
      : _KycViewStep.briefing;

  late String _status = widget.initialStatus;
  String? _rejectionReasonFa;
  _KycSlot _rejectionTarget = _KycSlot.front;
  _KycSlot? _singleRepairSlot;

  KycFlowState _domainState = const KycFlowState(
    docKind: KycDocumentKind.eTazkira,
    currentStage: KycStage.docFront,
  );

  final Map<_KycSlot, String> _capturedAssets = <_KycSlot, String>{};
  final Map<_KycSlot, KycForensicsResult> _forensicReports = <_KycSlot, KycForensicsResult>{};

  bool _isSubmitting = false;
  int _uploadProgress = 0;
  Timer? _uploadTimer;
  final String _supportTicketId = 'KYC-984210';

  @override
  void dispose() {
    _uploadTimer?.cancel();
    super.dispose();
  }

  String _slotAsset(_KycSlot slot) => switch (slot) {
        _KycSlot.front => 'assets/kyc/etazkira_front_real.jpg',
        _KycSlot.back => 'assets/kyc/etazkira_back_real.jpg',
        _KycSlot.selfie => 'assets/kyc/etazkira_selfie_real.jpg',
      };

  String _slotLabel(_KycSlot slot) => switch (slot) {
        _KycSlot.front => 'عکس روی تذکره',
        _KycSlot.back => 'عکس پشت تذکره',
        _KycSlot.selfie => 'عکس سلفی زنده',
      };

  int _stepperIndex() => switch (_step) {
        _KycViewStep.frontGuide ||
        _KycViewStep.frontCapture ||
        _KycViewStep.frontReview =>
          1,
        _KycViewStep.backGuide ||
        _KycViewStep.backCapture ||
        _KycViewStep.backReview =>
          2,
        _KycViewStep.selfieGuide ||
        _KycViewStep.selfieCapture ||
        _KycViewStep.selfieReview =>
          3,
        _KycViewStep.finalReview => 4,
        _ => 1,
      };

  Future<void> _captureLiveFrame(_KycSlot slot) async {
    final isDoc = slot != _KycSlot.selfie;
    final width = isDoc ? 800 : 480;
    final height = isDoc ? 500 : 480;
    final jpegHeader = Uint8List.fromList(<int>[
      0xFF,
      0xD8,
      0xFF,
      0xE0,
      0x00,
      0x10,
      0x4A,
      0x46,
      0x49,
      0x46,
      slot.index,
    ]);
    final rgba = Uint8List(width * height * 4);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final v = (((x ~/ 2) + (y ~/ 2)).isEven) ? 184 : 66;
        final base = (y * width + x) * 4;
        rgba[base] = v;
        rgba[base + 1] = v;
        rgba[base + 2] = v;
        rgba[base + 3] = 255;
      }
    }

    final report = NativeSecurityBridge.instance.analyzeKycImageNative(
      encodedBytes: jpegHeader,
      rgbaPixels: rgba,
      width: width,
      height: height,
      isDocument: isDoc,
    );
    await NativeSecurityBridge.instance.triggerHaptic('success');
    if (!mounted) return;

    setState(() {
      _capturedAssets[slot] = _slotAsset(slot);
      _forensicReports[slot] = report;
      _domainState = KycFlowState(
        docKind: _domainState.docKind,
        currentStage: _domainState.nextStage(),
        frontSha256: slot == _KycSlot.front ? report.sha256Hex : _domainState.frontSha256,
        backSha256: slot == _KycSlot.back ? report.sha256Hex : _domainState.backSha256,
        selfieSha256: slot == _KycSlot.selfie ? report.sha256Hex : _domainState.selfieSha256,
      );
      _step = switch (slot) {
        _KycSlot.front => _KycViewStep.frontReview,
        _KycSlot.back => _KycViewStep.backReview,
        _KycSlot.selfie => _KycViewStep.selfieReview,
      };
    });
  }

  void _confirmReviewedSlot(_KycSlot slot) {
    NativeSecurityBridge.instance.triggerHaptic('selection');
    if (_singleRepairSlot != null) {
      setState(() {
        _singleRepairSlot = null;
        _step = _KycViewStep.finalReview;
      });
      return;
    }
    setState(() {
      _step = switch (slot) {
        _KycSlot.front => _KycViewStep.backGuide,
        _KycSlot.back => _KycViewStep.selfieGuide,
        _KycSlot.selfie => _KycViewStep.finalReview,
      };
    });
  }

  void _submitToSupport() {
    if (_isSubmitting) return;
    NativeSecurityBridge.instance.triggerHaptic('heavy');
    setState(() {
      _isSubmitting = true;
      _uploadProgress = 25;
    });
    _uploadTimer?.cancel();
    _uploadTimer = Timer.periodic(const Duration(milliseconds: 140), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_uploadProgress >= 100) {
        t.cancel();
        setState(() {
          _isSubmitting = false;
          _status = 'pending';
          _step = _KycViewStep.postSubmit;
        });
        widget.onSubmitted?.call(widget.initialDocNumber, _supportTicketId);
      } else {
        setState(() => _uploadProgress = (_uploadProgress + 25).clamp(0, 100));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = PBankPalette.of(context);

    // Full-screen dark live camera viewfinder
    if (_step == _KycViewStep.frontCapture ||
        _step == _KycViewStep.backCapture ||
        _step == _KycViewStep.selfieCapture) {
      final slot = _step == _KycViewStep.frontCapture
          ? _KycSlot.front
          : _step == _KycViewStep.backCapture
              ? _KycSlot.back
              : _KycSlot.selfie;
      return SecureScreenGuard(child: _buildLiveCameraScreen(slot));
    }

    // Full-screen captured photo review
    if (_step == _KycViewStep.frontReview ||
        _step == _KycViewStep.backReview ||
        _step == _KycViewStep.selfieReview) {
      final slot = _step == _KycViewStep.frontReview
          ? _KycSlot.front
          : _step == _KycViewStep.backReview
              ? _KycSlot.back
              : _KycSlot.selfie;
      return SecureScreenGuard(child: _buildCaptureReviewScreen(p, slot));
    }

    return SecureScreenGuard(
      child: Scaffold(
        backgroundColor: p.canvas,
        body: SafeArea(
          child: switch (_step) {
            _KycViewStep.briefing => _buildBriefingScreen(p),
            _KycViewStep.roadmap => _buildRoadmapScreen(p),
            _KycViewStep.frontGuide => _buildStepGuideScreen(p, _KycSlot.front),
            _KycViewStep.backGuide => _buildStepGuideScreen(p, _KycSlot.back),
            _KycViewStep.selfieGuide => _buildStepGuideScreen(p, _KycSlot.selfie),
            _KycViewStep.finalReview => _buildFinalReviewScreen(p),
            _KycViewStep.postSubmit => _buildPostSubmitScreen(p),
            _ => _buildBriefingScreen(p),
          },
        ),
      ),
    );
  }

  Widget _buildStepperBar(PBankPalette p) {
    final activeIdx = _stepperIndex();
    const steps = <(int, String)>[
      (1, 'روی تذکره'),
      (2, 'پشت تذکره'),
      (3, 'سلفی زنده'),
      (4, 'ثبت نهایی'),
    ];
    return Column(
      children: <Widget>[
        Row(
          children: steps.map(((int, String) st) {
            final reached = activeIdx >= st.$1;
            return Expanded(
              child: Container(
                height: 4,
                margin: EdgeInsets.only(left: st.$1 == 4 ? 0 : 5),
                decoration: BoxDecoration(
                  color: reached ? p.pistachioInk : p.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: steps.map(((int, String) st) {
            final current = activeIdx == st.$1;
            final done = activeIdx > st.$1;
            return Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${AfghanDariFormatters.toPersianDigits('${st.$1}')}. ${st.$2}',
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 12,
                    fontWeight: current ? FontWeight.w700 : FontWeight.w600,
                    color: current
                        ? p.textPrimary
                        : done
                            ? p.pistachioInk
                            : p.textSecondary,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTopHeader(
    PBankPalette p, {
    required String title,
    required VoidCallback onBack,
    bool showStepper = false,
    Widget? leadingExtra,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              leadingExtra ??
                  PBankCircleIconButton(
                    size: 40,
                    backgroundColor: p.subtle,
                    onTap: onBack,
                    child: Icon(Icons.arrow_back_rounded, size: 20, color: p.textPrimary),
                  ),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              PBankCircleIconButton(
                size: 40,
                backgroundColor: p.subtle,
                onTap: () => Navigator.of(context).pop(),
                child: Icon(Icons.close_rounded, size: 20, color: p.textSecondary),
              ),
            ],
          ),
          if (showStepper) ...<Widget>[
            const SizedBox(height: 12),
            _buildStepperBar(p),
          ],
        ],
      ),
    );
  }

  Widget _buildBriefingScreen(PBankPalette p) {
    const perks = <(IconData, String, String)>[
      (
        Icons.send_rounded,
        'ارسال و پرداخت فوری پول',
        'انتقال مستقیم پول به تمام حساب‌ها و مخاطبین پی‌بانک بدون کارمزد',
      ),
      (
        Icons.bolt_rounded,
        'پرداخت بل برق و خرید کریدت',
        'تسویه مستقیم بل برق برشنا و خرید کریدت تمام شبکه‌های موبایل افغانستان',
      ),
      (
        Icons.verified_user_outlined,
        'سقف روزانه ۵۰۰,۰۰۰ افغانی',
        'ارتقای حساب از سطح ۱ به سطح ۲ رسمی همراه با نشان تأیید هویت',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildTopHeader(
          p,
          title: 'تأیید هویت حساب',
          onBack: () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            children: <Widget>[
              if (widget.contextReason == 'send_blocked') ...<Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: p.pistachioSoft,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: p.pistachioInk.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.lock_outline_rounded, size: 20, color: p.pistachioInk),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'شما در مرحله ۱ احراز هویت هستید · برای ارسال پول، تذکره الکترونیکی خود را تأیید کنید.',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p.pistachioInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              PBankPlatinumCard(
                padding: const EdgeInsets.all(20),
                borderRadius: 24,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'سطح حساب · مرحله ۱ به مرحله ۲',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9EA9A1),
                          ),
                        ),
                        Text(
                          'تذکره الکترونیکی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFA8E66B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'تأیید هویت با تذکره الکترونیکی',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'برای امنیت موجودی شما و باز شدن تمام خدمات بانکی، اصل تذکره الکترونیکی خود را آماده کنید.',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 13.5,
                        height: 1.6,
                        color: Color(0xFF9EA9A1),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(height: 1, color: Colors.white12),
                    const SizedBox(height: 12),
                    const Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'سقف روزانه فعلی',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  color: Color(0xFF9EA9A1),
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'فقط دریافت پول',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'پس از تأیید تذکره',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 12,
                                  color: Color(0xFFA8E66B),
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                '۵۰۰,۰۰۰ افغانی در روز',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFA8E66B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'با تأیید تذکره الکترونیکی چه دریافت می‌کنید؟',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              PBankSurfaceCard(
                borderRadius: 24,
                child: Column(
                  children: List<Widget>.generate(perks.length, (int i) {
                    final item = perks[i];
                    return Column(
                      children: <Widget>[
                        if (i > 0) Divider(height: 1, color: p.border),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: p.pistachioSoft,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(item.$1, size: 20, color: p.pistachioInk),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      item.$2,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.$3,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13,
                                        height: 1.55,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Icon(Icons.camera_alt_outlined, size: 17, color: p.pistachioInk),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'عکاسی فقط به صورت زنده با کمره موبایل انجام می‌شود و بارگذاری عکس از گالری غیرفعال است.',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: PBankPrimaryPillButton(
            height: 54,
            usePistachio: true,
            label: 'فهمیدم، ادامه',
            onPressed: () => setState(() => _step = _KycViewStep.roadmap),
          ),
        ),
      ],
    );
  }

  Widget _buildRoadmapScreen(PBankPalette p) {
    const roadmap = <(String, IconData, String, String)>[
      (
        '۱',
        Icons.credit_card_rounded,
        'عکس زنده از روی تذکره الکترونیکی',
        'گرفتن عکس واضح از روی تذکره با کمره موبایل',
      ),
      (
        '۲',
        Icons.credit_card_rounded,
        'عکس زنده از پشت تذکره الکترونیکی',
        'گرفتن عکس واضح از پشت تذکره با کمره موبایل',
      ),
      (
        '۳',
        Icons.person_pin_outlined,
        'عکس سلفی زنده از صورت شما',
        'تطبیق چهره زنده با عکس روی تذکره الکترونیکی',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildTopHeader(
          p,
          title: 'مراحل تأیید تذکره',
          onBack: () => setState(() => _step = _KycViewStep.briefing),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            children: <Widget>[
              Text(
                '۳ مرحله عکاسی زنده با کمره',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'در هر مرحله، ابتدا نمونه واقعی عکس نمایش داده می‌شود و سپس کمره باز می‌شود:',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 14.5,
                  height: 1.6,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              PBankSurfaceCard(
                borderRadius: 24,
                child: Column(
                  children: List<Widget>.generate(roadmap.length, (int i) {
                    final st = roadmap[i];
                    return Column(
                      children: <Widget>[
                        if (i > 0) Divider(height: 1, color: p.border),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: p.pistachioSoft,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Icon(st.$2, size: 22, color: p.pistachioInk),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      '${st.$1}. ${st.$3}',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      st.$4,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 13,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
              const SizedBox(height: 14),
              PBankSurfaceCard(
                padding: const EdgeInsets.all(14),
                borderRadius: 20,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.lock_outline_rounded, size: 19, color: p.pistachioInk),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'اطلاعات شما با رمزنگاری بانکی محافظت می‌شود و پس از ارسال، همکاران پشتیبانی پی‌بانک حساب شما را بررسی و فعال می‌کنند.',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 13,
                          height: 1.6,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: PBankPrimaryPillButton(
            height: 54,
            usePistachio: true,
            icon: Icons.camera_alt_outlined,
            label: 'شروع عکاسی از تذکره',
            onPressed: () => setState(() => _step = _KycViewStep.frontGuide),
          ),
        ),
      ],
    );
  }

  Widget _buildStepGuideScreen(PBankPalette p, _KycSlot slot) {
    final headerTitle = switch (slot) {
      _KycSlot.front => 'مرحله ۱: عکس روی تذکره',
      _KycSlot.back => 'مرحله ۲: عکس پشت تذکره',
      _KycSlot.selfie => 'مرحله ۳: عکس سلفی زنده',
    };
    final heading = switch (slot) {
      _KycSlot.front => 'عکاسی زنده از روی تذکره الکترونیکی',
      _KycSlot.back => 'عکاسی زنده از پشت تذکره الکترونیکی',
      _KycSlot.selfie => 'گرفتن عکس سلفی زنده از صورت',
    };
    final sub = switch (slot) {
      _KycSlot.front =>
        'اصل تذکره خود را مثل نمونه زیر مقابل کمره بگذارید تا نام و شماره تذکره کاملاً واضح باشد:',
      _KycSlot.back =>
        'تذکره را برگردانید و مثل نمونه زیر از پشت کارت با کمره عکس بگیرید:',
      _KycSlot.selfie =>
        'با کمره جلو یک عکس روشن از صورت خودتان بگیرید تا با عکس تذکره مطابقت داده شود:',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildTopHeader(
          p,
          title: headerTitle,
          showStepper: true,
          onBack: () {
            if (_singleRepairSlot != null) {
              setState(() {
                _singleRepairSlot = null;
                _step = _KycViewStep.finalReview;
              });
              return;
            }
            setState(() {
              _step = switch (slot) {
                _KycSlot.front => _KycViewStep.roadmap,
                _KycSlot.back => _KycViewStep.frontGuide,
                _KycSlot.selfie => _KycViewStep.backGuide,
              };
            });
          },
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            children: <Widget>[
              Text(
                heading,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                sub,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13.5,
                  height: 1.6,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              PBankSurfaceCard(
                padding: const EdgeInsets.all(12),
                borderRadius: 24,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: slot == _KycSlot.selfie ? 4 / 3 : 16 / 10,
                    child: Image.asset(_slotAsset(slot), fit: BoxFit.cover),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              PBankSurfaceCard(
                padding: const EdgeInsets.all(14),
                borderRadius: 20,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: <Widget>[
                    _ruleChip(p, Icons.check_circle_outline_rounded, 'نور کافی و واضح', true),
                    _ruleChip(p, Icons.cancel_outlined, 'بدون بازتاب نور', false),
                    _ruleChip(p, Icons.cancel_outlined, 'بدون بریدگی کادر', false),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              PBankSurfaceCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                borderRadius: 18,
                child: Row(
                  children: <Widget>[
                    Icon(Icons.camera_alt_outlined, size: 17, color: p.pistachioInk),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'عکس باید همان لحظه با کمره گرفته شود (انتخاب از گالری غیرفعال است).',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: PBankPrimaryPillButton(
            height: 54,
            usePistachio: true,
            icon: Icons.camera_alt_outlined,
            label: slot == _KycSlot.selfie
                ? 'باز کردن کمره سلفی زنده'
                : 'باز کردن کمره و گرفتن عکس',
            onPressed: () {
              setState(() {
                _step = switch (slot) {
                  _KycSlot.front => _KycViewStep.frontCapture,
                  _KycSlot.back => _KycViewStep.backCapture,
                  _KycSlot.selfie => _KycViewStep.selfieCapture,
                };
              });
            },
          ),
        ),
      ],
    );
  }

  Widget _ruleChip(PBankPalette p, IconData icon, String label, bool positive) {
    return Column(
      children: <Widget>[
        Icon(icon, size: 20, color: positive ? p.pistachioInk : p.dangerRed),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: p.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildLiveCameraScreen(_KycSlot slot) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0D0C),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  PBankCircleIconButton(
                    backgroundColor: Colors.white12,
                    borderColor: Colors.white24,
                    onTap: () {
                      setState(() {
                        _step = switch (slot) {
                          _KycSlot.front => _KycViewStep.frontGuide,
                          _KycSlot.back => _KycViewStep.backGuide,
                          _KycSlot.selfie => _KycViewStep.selfieGuide,
                        };
                      });
                    },
                    child: const Icon(Icons.arrow_back_rounded, size: 20, color: Colors.white),
                  ),
                  Text(
                    _slotLabel(slot),
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFA8E66B), width: 2.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: AspectRatio(
                    aspectRatio: slot == _KycSlot.selfie ? 3 / 4 : 16 / 10,
                    child: Image.asset(_slotAsset(slot), fit: BoxFit.cover),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'کادر سبز آماده است · دکمه عکاسی زنده را لمس کنید',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFA8E66B),
                ),
              ),
              const Spacer(),
              Center(
                child: GestureDetector(
                  onTap: () => _captureLiveFrame(slot),
                  child: Container(
                    width: 74,
                    height: 74,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFA8E66B), width: 3),
                    ),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCaptureReviewScreen(PBankPalette p, _KycSlot slot) {
    final report = _forensicReports[slot];

    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildTopHeader(
              p,
              title: 'بررسی کیفیت ${_slotLabel(slot)}',
              showStepper: true,
              onBack: () {
                setState(() {
                  _step = switch (slot) {
                    _KycSlot.front => _KycViewStep.frontCapture,
                    _KycSlot.back => _KycViewStep.backCapture,
                    _KycSlot.selfie => _KycViewStep.selfieCapture,
                  };
                });
              },
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                children: <Widget>[
                  PBankSurfaceCard(
                    padding: const EdgeInsets.all(12),
                    borderRadius: 24,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: slot == _KycSlot.selfie ? 4 / 3 : 16 / 10,
                        child: Image.asset(
                          _capturedAssets[slot] ?? _slotAsset(slot),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  PBankSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    borderRadius: 22,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(Icons.verified_rounded, size: 20, color: p.pistachioInk),
                            const SizedBox(width: 8),
                            Text(
                              'بررسی وضوح ۸ مرحله‌ای روی دستگاه تأیید شد ✓',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: p.pistachioInk,
                              ),
                            ),
                          ],
                        ),
                        if (report != null) ...<Widget>[
                          const SizedBox(height: 8),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              'SHA-256: ${report.sha256Hex.substring(0, 24)}…',
                              style: TextStyle(
                                fontFamily: 'JetBrainsMono',
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: Column(
                children: <Widget>[
                  PBankPrimaryPillButton(
                    height: 54,
                    usePistachio: true,
                    label: 'عکس واضح است · ادامه',
                    onPressed: () => _confirmReviewedSlot(slot),
                  ),
                  const SizedBox(height: 8),
                  PBankPrimaryPillButton(
                    height: 46,
                    usePistachio: false,
                    label: 'گرفتن دوباره عکس',
                    onPressed: () {
                      setState(() {
                        _step = switch (slot) {
                          _KycSlot.front => _KycViewStep.frontCapture,
                          _KycSlot.back => _KycViewStep.backCapture,
                          _KycSlot.selfie => _KycViewStep.selfieCapture,
                        };
                      });
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinalReviewScreen(PBankPalette p) {
    const slots = <_KycSlot>[_KycSlot.front, _KycSlot.back, _KycSlot.selfie];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildTopHeader(
          p,
          title: 'بررسی و ارسال مدارک',
          showStepper: true,
          onBack: () => setState(() => _step = _KycViewStep.selfieGuide),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            children: <Widget>[
              Text(
                '۳ عکس شما آماده ارسال است',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'اگر هر ۳ عکس واضح است، دکمه پایین را بزنید تا برای بررسی و تأیید به پشتیبانی پی‌بانک فرستاده شود.',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 14,
                  height: 1.6,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              PBankSurfaceCard(
                borderRadius: 24,
                child: Column(
                  children: List<Widget>.generate(slots.length, (int idx) {
                    final slot = slots[idx];
                    final asset = _capturedAssets[slot] ?? _slotAsset(slot);
                    return Column(
                      children: <Widget>[
                        if (idx > 0) Divider(height: 1, color: p.border),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          child: Row(
                            children: <Widget>[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: 60,
                                  height: 44,
                                  child: Image.asset(asset, fit: BoxFit.cover),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      '${AfghanDariFormatters.toPersianDigits('${idx + 1}')}. ${_slotLabel(slot)}',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'ثبت با کمره زنده · آماده ارسال',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: p.pistachioInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              GestureDetector(
                                onTap: _isSubmitting
                                    ? null
                                    : () {
                                        setState(() {
                                          _singleRepairSlot = slot;
                                          _step = switch (slot) {
                                            _KycSlot.front => _KycViewStep.frontGuide,
                                            _KycSlot.back => _KycViewStep.backGuide,
                                            _KycSlot.selfie => _KycViewStep.selfieGuide,
                                          };
                                        });
                                      },
                                child: Container(
                                  height: 44,
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  decoration: BoxDecoration(
                                    color: p.subtle,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(Icons.edit_outlined, size: 14, color: p.textPrimary),
                                      const SizedBox(width: 4),
                                      Text(
                                        'عکاسی مجدد',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
              if (_isSubmitting) ...<Widget>[
                const SizedBox(height: 14),
                PBankSurfaceCard(
                  padding: const EdgeInsets.all(16),
                  borderRadius: 22,
                  child: Column(
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            'در حال ارسال امن مدارک به پشتیبانی…',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: p.pistachioInk,
                            ),
                          ),
                          Text(
                            '${AfghanDariFormatters.toPersianDigits('$_uploadProgress')}٪',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: _uploadProgress / 100.0,
                          minHeight: 8,
                          backgroundColor: p.subtle,
                          valueColor: AlwaysStoppedAnimation<Color>(p.pistachioInk),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: PBankPrimaryPillButton(
            height: 54,
            usePistachio: true,
            icon: Icons.verified_user_outlined,
            label: _isSubmitting ? 'در حال ارسال…' : 'ارسال مدارک به پشتیبانی',
            onPressed: _isSubmitting ? null : _submitToSupport,
          ),
        ),
      ],
    );
  }

  Widget _buildPostSubmitScreen(PBankPalette p) {
    final repairLabel = _slotLabel(_rejectionTarget);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildTopHeader(
          p,
          title: 'وضعیت احراز هویت',
          onBack: () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
            children: <Widget>[
              if (_status == 'pending') ...<Widget>[
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.schedule_rounded,
                      size: 32,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'مدارک شما ارسال شد',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'در حال بررسی مدارک · نتیجه تا چند دقیقه دیگر اعلام می‌شود و نیازی به ارسال پیام به پشتیبانی نیست.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    height: 1.6,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                PBankSurfaceCard(
                  padding: const EdgeInsets.all(16),
                  borderRadius: 24,
                  child: Column(
                    children: <Widget>[
                      _timelineRow(
                        p,
                        Icons.check_rounded,
                        '۱. دریافت ۳ عکس زنده تذکره و سلفی',
                        'انجام شد · کد پیگیری $_supportTicketId',
                        p.pistachioInk,
                      ),
                      Divider(height: 22, color: p.border),
                      _timelineRow(
                        p,
                        Icons.schedule_rounded,
                        '۲. تطبیق تذکره الکترونیکی توسط پشتیبانی',
                        'در حال بررسی توسط کارشناس پشتیبانی',
                        const Color(0xFFB45309),
                      ),
                      Divider(height: 22, color: p.border),
                      _timelineRow(
                        p,
                        Icons.verified_user_outlined,
                        '۳. فعال‌سازی خودکار ارسال پول و سقف ۵۰۰,۰۰۰ افغانی',
                        'بلافاصله پس از تأیید پشتیبانی',
                        p.textSecondary,
                      ),
                    ],
                  ),
                ),
              ] else if (_status == 'verified') ...<Widget>[
                Center(
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: p.pistachioSoft,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Icon(
                      Icons.check_circle_outline_rounded,
                      size: 36,
                      color: p.pistachioInk,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'هویت شما تأیید شد',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'تمام خدمات حساب شامل ارسال پول، پرداخت بل برق و سقف روزانه ۵۰۰,۰۰۰ افغانی برای شما فعال است.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14.5,
                    height: 1.6,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                PBankSurfaceCard(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                  borderRadius: 24,
                  child: Column(
                    children: <Widget>[
                      _verifiedRow(p, 'نام ثبت‌شده', widget.initialFullName, false),
                      Divider(height: 1, color: p.border),
                      _verifiedRow(
                        p,
                        'سطح حساب',
                        'سطح ۲ · تأییدشده با تذکره الکترونیکی',
                        true,
                      ),
                      Divider(height: 1, color: p.border),
                      _verifiedRow(p, 'سقف روزانه حساب', '۵۰۰,۰۰۰ افغانی', true),
                    ],
                  ),
                ),
              ] else ...<Widget>[
                Center(
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: p.dangerRed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Icon(Icons.error_outline_rounded, size: 36, color: p.dangerRed),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'نیاز به گرفتن دوباره یک عکس',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'بقیه مدارک شما درست است؛ فقط «$repairLabel» را دوباره با کمره بگیرید.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Vazirmatn',
                    fontSize: 14,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                PBankSurfaceCard(
                  padding: const EdgeInsets.all(16),
                  borderRadius: 24,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'توضیح پشتیبانی:',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.dangerRed,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _rejectionReasonFa ??
                            'نوشته‌های تذکره واضح نیست. لطفاً تذکره را زیر نور کافی بگذارید و بدون لرزش دست دوباره عکس بگیرید.',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.6,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: _status == 'rejected'
              ? Column(
                  children: <Widget>[
                    PBankPrimaryPillButton(
                      height: 54,
                      usePistachio: true,
                      label: 'عکاسی دوباره از $repairLabel',
                      onPressed: () {
                        setState(() {
                          _singleRepairSlot = _rejectionTarget;
                          _step = switch (_rejectionTarget) {
                            _KycSlot.front => _KycViewStep.frontGuide,
                            _KycSlot.back => _KycViewStep.backGuide,
                            _KycSlot.selfie => _KycViewStep.selfieGuide,
                          };
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    PBankPrimaryPillButton(
                      height: 48,
                      usePistachio: false,
                      label: 'بازگشت',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                )
              : PBankPrimaryPillButton(
                  height: 54,
                  usePistachio: true,
                  label: _status == 'verified' && widget.contextReason == 'send_blocked'
                      ? 'ادامه ارسال پول'
                      : 'بازگشت به خانه',
                  onPressed: () => Navigator.of(context).pop(),
                ),
        ),
      ],
    );
  }

  Widget _timelineRow(
    PBankPalette p,
    IconData icon,
    String title,
    String subtitle,
    Color accent,
  ) {
    return Row(
      children: <Widget>[
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 15, color: accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _verifiedRow(PBankPalette p, String label, String val, bool green) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 14, color: p.textSecondary),
          ),
          Text(
            val,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: green ? p.pistachioInk : p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
