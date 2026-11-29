// FSD Layer: features/p2p_transfer/presentation
// Clean Architecture Presentation + Riverpod State Notifier calling Rust FFI Core

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/theme/pbank_theme.dart';

class SlideToConfirmTransferWidget extends StatefulWidget {
  final int amountAfn;
  final String recipientMaskedName;
  final VoidCallback onConfirmedWithFido2;

  const SlideToConfirmTransferWidget({
    super.key,
    required this.amountAfn,
    required this.recipientMaskedName,
    required this.onConfirmedWithFido2,
  });

  @override
  State<SlideToConfirmTransferWidget> createState() =>
      _SlideToConfirmTransferWidgetState();
}

class _SlideToConfirmTransferWidgetState
    extends State<SlideToConfirmTransferWidget> {
  double _dragProgress = 0.0;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          color: PBankColors.bgElevatedDark,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: PBankColors.accentPurple.withValues(alpha: 0.4),
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            const Text(
              'برای ارسال قطعی به چپ بکشید (Passkey FIDO2)',
              style: TextStyle(
                color: PBankColors.textPrimaryDark,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onHorizontalDragUpdate: (details) {
                  setState(() {
                    _dragProgress = (_dragProgress - details.primaryDelta! / 260)
                        .clamp(0.0, 1.0);
                  });
                  if (_dragProgress >= 0.92) {
                    HapticFeedback.heavyImpact();
                    widget.onConfirmedWithFido2();
                  }
                },
                onHorizontalDragEnd: (_) {
                  if (_dragProgress < 0.92) {
                    setState(() => _dragProgress = 0.0);
                  }
                },
                child: Container(
                  width: 52,
                  height: 52,
                  margin: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: PBankColors.accentPurple,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.fingerprint_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
