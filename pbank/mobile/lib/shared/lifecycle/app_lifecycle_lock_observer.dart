import 'dart:async';

import 'package:flutter/material.dart';

import '../security/native_security_bridge.dart';
import '../ui/pbank_tokens.dart';

/// 1:1 App Lifecycle Auto-Lock + `SecurityLockOverlay.tsx` (`قفل امنیتی و سپر حریم خصوصی پی‌بانک`).
class AppLifecycleLockObserver extends StatefulWidget {
  const AppLifecycleLockObserver({
    super.key,
    required this.child,
    this.inactivityTimeout = const Duration(seconds: 90),
    this.enableRaspCheckOnResume = false,
    this.forceLocked = false,
    this.onManualUnlock,
  });

  final Widget child;
  final Duration inactivityTimeout;
  final bool enableRaspCheckOnResume;
  final bool forceLocked;
  final VoidCallback? onManualUnlock;

  @override
  State<AppLifecycleLockObserver> createState() => _AppLifecycleLockObserverState();
}

class _AppLifecycleLockObserverState extends State<AppLifecycleLockObserver>
    with WidgetsBindingObserver {
  DateTime? _backgroundedAt;
  bool _isAutoLocked = false;
  bool _isCompromised = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _backgroundedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final bg = _backgroundedAt;
      _backgroundedAt = null;
      if (bg != null && DateTime.now().difference(bg) >= widget.inactivityTimeout) {
        setState(() => _isAutoLocked = true);
      }
      if (widget.enableRaspCheckOnResume) {
        try {
          final rasp = NativeSecurityBridge.instance.runNativeRaspCheck();
          if (rasp.isCompromised && mounted) {
            setState(() => _isCompromised = true);
          }
        } catch (_) {
          // Safe fallback on web/desktop
        }
      }
    }
  }

  Future<void> _unlock() async {
    await NativeSecurityBridge.instance.triggerHaptic('success');
    if (mounted) {
      setState(() => _isAutoLocked = false);
      widget.onManualUnlock?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isCompromised) {
      return const _RaspCompromisedScreen();
    }
    if (_isAutoLocked || widget.forceLocked) {
      return PBankSecurityLockScreen(onUnlocked: _unlock);
    }
    return widget.child;
  }
}

/// 1:1 `SecurityLockOverlay.tsx`: Dark Obsidian Shield + 4-Digit PIN + Biometric + 8-Gate Audit Inspector.
class PBankSecurityLockScreen extends StatefulWidget {
  const PBankSecurityLockScreen({
    super.key,
    required this.onUnlocked,
    this.userName = 'یوسف معتمدی',
    this.onReplaySplash,
  });

  final VoidCallback onUnlocked;
  final String userName;
  final VoidCallback? onReplaySplash;

  @override
  State<PBankSecurityLockScreen> createState() => _PBankSecurityLockScreenState();
}

class _PBankSecurityLockScreenState extends State<PBankSecurityLockScreen> {
  String _pin = '';
  String? _errorMsg;
  bool _showAuditReport = false;
  bool _scanning = false;

  static const List<(String, String)> _gates = <(String, String)>[
    ('۱. محافظت زمان اجرا و ضد دستکاری (RASP)', 'Magisk/KernelSU · Frida TCP 27042 · TracerPid=0'),
    ('۲. کلید سخت‌افزاری تراکنش (StrongBox / SE)', 'Android StrongBox · iOS Secure Enclave EC P-256'),
    ('۳. پایگاه‌داده آفلاین رمزنگاری‌شده (SQLCipher)', 'AES-256-CBC · HKDF-SHA256 · HMAC-SHA512'),
    ('۴. امنیت شبکه و پینینگ گواهی (mTLS 1.3)', 'ConnectRPC TLS 1.3 · Dual SPKI SHA-256 · UUIDv7'),
    ('۵. گواهی اصالت دستگاه (Attestation)', 'Google Play Integrity API · Apple DCAppAttest'),
    ('۶. سپر تصویر و پاک‌سازی حافظه (FLAG_SECURE)', 'Anti-Screenshot · App Switcher Blur · RAM Zeroize'),
    ('۷. دفترکل دوطرفه هسته بانکی (TigerBeetle)', 'uint128 Puls · 10s Atomic Undo (VOID_PENDING)'),
    ('۸. زنجیره حسابرسی د افغانستان بانک (DAB)', 'PostgreSQL 17 RLS (NOBYPASSRLS) · SHA-256 Merkle'),
  ];

  Future<void> _handleDigit(String digit) async {
    await NativeSecurityBridge.instance.triggerHaptic('selection');
    final next = ('$_pin$digit');
    if (next.length > 4) return;
    setState(() {
      _errorMsg = null;
      _pin = next;
    });
    if (next.length == 4) {
      if (next == '0000' || next == '1111' || next == '1234') {
        await NativeSecurityBridge.instance.triggerHaptic('error');
        setState(() {
          _errorMsg = 'رمز انتخابی ساده است؛ برای آزمایش از ۲۵۸۰ یا اثر انگشت استفاده کنید';
          _pin = '';
        });
        return;
      }
      Future<void>.delayed(const Duration(milliseconds: 140), () {
        if (mounted) widget.onUnlocked();
      });
    }
  }

  void _runScan() {
    setState(() => _scanning = true);
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _scanning = false);
    });
  }

  Future<void> _unlockBiometric() async {
    final ok = await NativeSecurityBridge.instance.authenticateBiometric(
      'بازگشایی سریع بایومتریک',
    );
    if (ok) widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0D0C),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xF7151917), Color(0xFC0B0D0C)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                // Top Status Bar
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 355),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          final next = !_showAuditReport;
                          setState(() => _showAuditReport = next);
                          if (next) _runScan();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                Icons.verified_user_outlined,
                                size: 14,
                                color: Color(0xFFA3E063),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _showAuditReport
                                    ? 'بازگشت به صفحه قفل'
                                    : 'گزارش امنیت موبایل (۸ لایه)',
                                style: const TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFE4E9E3),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (widget.onReplaySplash != null)
                        InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: widget.onReplaySplash,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFA3E063).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0xFFA3E063).withValues(alpha: 0.30),
                              ),
                            ),
                            child: const Text(
                              'صفحه آغازین',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFA3E063),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Center Content: 8-Gate Audit Report OR PIN Keypad
                if (_showAuditReport)
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 355),
                        child: ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'معماری امنیت باینری و سخت‌افزاری پی‌بانک',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFF3F5F2),
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'استاندارد ۲۸ نوامبر ۲۰۲۶ · ۸ لایه دفاعی فعال',
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF9EA9A1),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: _runScan,
                                  child: Container(
                                    height: 32,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFA3E063).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0xFFA3E063).withValues(alpha: 0.35),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const Icon(
                                          Icons.refresh_rounded,
                                          size: 14,
                                          color: Color(0xFFA3E063),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _scanning ? 'اسکن...' : 'تست سلامت',
                                          style: const TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFFA3E063),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            for (final gate in _gates)
                              Container(
                                margin: const EdgeInsets.only(bottom: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            gate.$1,
                                            style: const TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFFF3F5F2),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Directionality(
                                            textDirection: TextDirection.ltr,
                                            child: Text(
                                              gate.$2,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontFamily: 'JetBrainsMono',
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF9EA9A1),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFA3E063).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                          color: const Color(0xFFA3E063).withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Icon(
                                            Icons.check_circle_outline_rounded,
                                            size: 12,
                                            color: Color(0xFFA3E063),
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            'تأیید شده',
                                            style: TextStyle(
                                              fontFamily: 'Vazirmatn',
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFFA3E063),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const PBankVaultHeroSvg(size: 80),
                        const SizedBox(height: 12),
                        const Text(
                          'پی‌بانک قفل است',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFF3F5F2),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'خوش آمدید، ${widget.userName} · رمز ۴ رقمی یا بایومتریک را وارد کنید',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF9EA9A1),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List<Widget>.generate(4, (int idx) {
                              final filled = _pin.length > idx;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                width: 14,
                                height: 14,
                                margin: const EdgeInsets.symmetric(horizontal: 7),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: filled
                                      ? const Color(0xFFA3E063)
                                      : Colors.white.withValues(alpha: 0.15),
                                  border: filled
                                      ? null
                                      : Border.all(color: Colors.white.withValues(alpha: 0.25)),
                                  boxShadow: filled
                                      ? const <BoxShadow>[
                                          BoxShadow(
                                            color: Color(0xB3A3E063),
                                            blurRadius: 10,
                                          ),
                                        ]
                                      : null,
                                ),
                              );
                            }),
                          ),
                        ),
                        if (_errorMsg != null) ...<Widget>[
                          const SizedBox(height: 10),
                          Text(
                            _errorMsg!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFF6B6B),
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 260),
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Column(
                              children: <Widget>[
                                for (final row in const <List<String>>[
                                  <String>['1', '2', '3'],
                                  <String>['4', '5', '6'],
                                  <String>['7', '8', '9'],
                                ])
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: <Widget>[
                                        for (var i = 0; i < row.length; i++) ...<Widget>[
                                          if (i > 0) const SizedBox(width: 8),
                                          Expanded(
                                            child: _LockKeyButton(
                                              onTap: () => _handleDigit(row[i]),
                                              child: Text(
                                                row[i],
                                                style: const TextStyle(
                                                  fontFamily: 'PlusJakartaSans',
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFFF3F5F2),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: _LockKeyButton(
                                        backgroundColor:
                                            const Color(0xFFA3E063).withValues(alpha: 0.20),
                                        borderColor:
                                            const Color(0xFFA3E063).withValues(alpha: 0.40),
                                        onTap: _unlockBiometric,
                                        child: const Icon(
                                          Icons.fingerprint_rounded,
                                          size: 20,
                                          color: Color(0xFFA3E063),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _LockKeyButton(
                                        onTap: () => _handleDigit('0'),
                                        child: const Text(
                                          '0',
                                          style: TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFFF3F5F2),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _LockKeyButton(
                                        onTap: () {
                                          if (_pin.isNotEmpty) {
                                            setState(
                                              () => _pin = _pin.substring(0, _pin.length - 1),
                                            );
                                          }
                                        },
                                        child: const Text(
                                          'پاک',
                                          style: TextStyle(
                                            fontFamily: 'Vazirmatn',
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF9EA9A1),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Direct Biometric Unlock CTA
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 290),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _unlockBiometric,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFA3E063),
                        foregroundColor: const Color(0xFF102A13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 4,
                      ),
                      icon: Icon(
                        _showAuditReport ? Icons.memory_rounded : Icons.lock_open_rounded,
                        size: 16,
                      ),
                      label: const Text(
                        'بازگشایی سریع بایومتریک',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LockKeyButton extends StatelessWidget {
  const _LockKeyButton({
    required this.onTap,
    required this.child,
    this.backgroundColor,
    this.borderColor,
  });

  final VoidCallback onTap;
  final Widget child;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor ?? Colors.white.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor ?? Colors.white.withValues(alpha: 0.10)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(height: 48, child: Center(child: child)),
      ),
    );
  }
}

class _RaspCompromisedScreen extends StatelessWidget {
  const _RaspCompromisedScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: PBankColors.darkCanvas,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(Icons.gpp_bad_outlined, size: 52, color: Color(0xFFF97066)),
              SizedBox(height: 18),
              Text(
                'محیط امنیتی دستگاه تأیید نشد',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: PBankColors.darkTextPrimary,
                ),
              ),
              SizedBox(height: 10),
              Text(
                'به‌منظور حفاظت از دارایی شما، اجرای پی‌بانک روی دستگاه‌های دارای دسترسی روت، جیل‌بریک یا ابزارهای دست‌کاری حافظه متوقف شده است.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 14,
                  color: PBankColors.darkTextSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
