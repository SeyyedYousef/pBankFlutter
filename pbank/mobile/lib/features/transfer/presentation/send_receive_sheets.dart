import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/security/native_security_bridge.dart';
import '../../../shared/ui/pbank_tokens.dart';
import '../domain/transfer_usecase.dart';

/// Minimal Apple-grade Send Money bottom sheet with 10-Second Universal Undo.
class SendMoneySheet extends StatefulWidget {
  const SendMoneySheet({
    super.key,
    required this.wallet,
    required this.onSubmitted,
  });

  final WalletAccountEntity wallet;
  final ValueChanged<int> onSubmitted;

  @override
  State<SendMoneySheet> createState() => _SendMoneySheetState();
}

class _SendMoneySheetState extends State<SendMoneySheet> {
  final TextEditingController _recipientCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final ValidateP2PTransferUseCase _validator = const ValidateP2PTransferUseCase();
  String? _errorDari;

  @override
  void dispose() {
    _recipientCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final parsed = int.tryParse(_amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final res = _validator.execute(
      sender: widget.wallet,
      recipientHandleOrPhone: _recipientCtrl.text,
      amountAfn: parsed,
    );
    if (!res.isValid) {
      setState(() => _errorDari = res.errorDari);
      await NativeSecurityBridge.instance.triggerHaptic('error');
      return;
    }
    await NativeSecurityBridge.instance.triggerHaptic('success');
    widget.onSubmitted(parsed);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: PBankColors.lightSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        16,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: PBankColors.lightBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'انتقال پول فوری',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: PBankColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'موجودی قابل برداشت: ${AfghanDariFormatters.formatAfn(widget.wallet.balanceAfn)}',
            style: const TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13,
              color: PBankColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _recipientCtrl,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: 'شناسه پی‌بانک یا شماره موبایل (+93)',
              filled: true,
              fillColor: PBankColors.lightCanvas,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: PBankColors.lightBorder),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              labelText: 'مبلغ (افغانی)',
              suffixText: 'AFN',
              filled: true,
              fillColor: PBankColors.lightCanvas,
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
          const SizedBox(height: 18),
          PBankPrimaryPillButton(
            label: 'ارسال فوری با مهلت ۱۰ ثانیه لغو',
            icon: LucideIcons.arrowUpRight,
            usePistachio: true,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

/// Minimal Receive Money sheet displaying PBank `@alias`, Afghan IBAN, and scannable QR card.
class ReceiveMoneySheet extends StatelessWidget {
  const ReceiveMoneySheet({super.key, required this.wallet});

  final WalletAccountEntity wallet;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: PBankColors.lightSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: PBankColors.lightBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'دریافت پول',
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: PBankColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: PBankColors.lightCanvas,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: PBankColors.lightBorder),
            ),
            child: Column(
              children: <Widget>[
                const Icon(LucideIcons.qrCode, size: 120, color: PBankColors.lightTextPrimary),
                const SizedBox(height: 12),
                Text(
                  AfghanDariFormatters.isolateLtr(wallet.pbankAlias),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: PBankColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'شماره حساب (IBAN): ${AfghanDariFormatters.isolateLtr(wallet.afghanIban)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontSize: 12,
                    color: PBankColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
