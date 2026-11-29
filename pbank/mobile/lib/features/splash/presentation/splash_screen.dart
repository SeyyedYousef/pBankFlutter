import 'dart:async';
import 'package:flutter/material.dart';

import '../../../shared/ui/pbank_tokens.dart';

/// Ultra-Minimal DESIGN.md Bank-Grade Splash Screen (`صفحه آغازین پی‌بانک`).
///
/// Displays ONLY the PBank Brushed Metallic Platinum monogram mark in the center
/// of the screen with zero text, automatically matching the user's mobile theme:
///   - Platinum Daylight (`#F4F5F3`)
///   - Obsidian Dark (`#0B0D0C`)
///   - True AMOLED (`#000000`)
class PBankSplashScreen extends StatefulWidget {
  const PBankSplashScreen({
    super.key,
    required this.onFinished,
    this.duration = const Duration(milliseconds: 1900),
  });

  final VoidCallback onFinished;
  final Duration duration;

  @override
  State<PBankSplashScreen> createState() => _PBankSplashScreenState();
}

class _PBankSplashScreenState extends State<PBankSplashScreen> {
  Timer? _finishTimer;

  @override
  void initState() {
    super.initState();
    _finishTimer = Timer(widget.duration, () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _finishTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final themeBg = Theme.of(context).scaffoldBackgroundColor;
    final resolvedCanvas = themeBg != Colors.transparent
        ? themeBg
        : (platformBrightness == Brightness.dark
              ? PBankColors.darkCanvas
              : PBankColors.lightCanvas);

    return Semantics(
      label: 'پی‌بانک',
      child: GestureDetector(
        onTap: widget.onFinished,
        child: Scaffold(
          backgroundColor: resolvedCanvas,
          body: Center(
            child: RepaintBoundary(
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  gradient: PBankGradients.brushedMetallicPlatinum,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: PBankColors.pistachioSurface.withValues(alpha: 0.38),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    const Text(
                      'P',
                      style: TextStyle(
                        fontFamily: PBankTypography.latinTabularFont,
                        fontSize: 50,
                        fontWeight: FontWeight.w900,
                        color: PBankColors.darkTextPrimary,
                      ),
                    ),
                    Positioned(
                      top: 20,
                      right: 20,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: PBankColors.pistachioSurface,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
