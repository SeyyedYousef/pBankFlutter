import 'dart:async';

import 'package:flutter/material.dart';

import '../../../shared/ui/pbank_tokens.dart';

/// 1:1 `SplashScreen.tsx` (`صفحه آغازین پی‌بانک`):
/// Displays ONLY the PBank Brushed Metallic Platinum monogram logo (`w-32 h-32` = `128x128`)
/// in the dead center of the viewport with zero text, adapting to `light` / `dark` / `amoled`.
class PBankSplashScreen extends StatefulWidget {
  const PBankSplashScreen({
    super.key,
    required this.onFinished,
    this.duration = const Duration(milliseconds: 1800),
  });

  final VoidCallback onFinished;
  final Duration duration;

  @override
  State<PBankSplashScreen> createState() => _PBankSplashScreenState();
}

class _PBankSplashScreenState extends State<PBankSplashScreen> {
  Timer? _fadeTimer;
  Timer? _finishTimer;
  bool _exiting = false;

  @override
  void initState() {
    super.initState();
    final fadeMs = (widget.duration.inMilliseconds - 260).clamp(300, 10000);
    _fadeTimer = Timer(Duration(milliseconds: fadeMs), () {
      if (mounted) setState(() => _exiting = true);
    });
    _finishTimer = Timer(widget.duration, () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    _finishTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = PBankPalette.of(context);

    return Semantics(
      label: 'پی‌بانک',
      child: GestureDetector(
        onTap: widget.onFinished,
        behavior: HitTestBehavior.opaque,
        child: Scaffold(
          backgroundColor: palette.canvas,
          body: AnimatedOpacity(
            opacity: _exiting ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 260),
            child: const Center(
              child: PBankVaultMonogram(size: 128, darkSurface: true),
            ),
          ),
        ),
      ),
    );
  }
}
