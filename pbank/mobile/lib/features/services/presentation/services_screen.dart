import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../entities/banking_models.dart';
import '../../../shared/formatters/afghan_dari_formatters.dart';
import '../../../shared/ui/pbank_tokens.dart';

/// Services Screen: All 5 Afghan Telecoms (Roshan, Etisalat, ATOMA, AWCC, Salaam + 10% ATRA tax)
/// and DABS Breshna Electricity zero-fee Platinum payment.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key, required this.isPlatinum});

  final bool isPlatinum;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  final TextEditingController _phoneCtrl = TextEditingController(text: '077');
  int _selectedTopUpAfn = 250;

  AfghanTelecomCarrier? _detectCarrier(String input) {
    final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    final local = digits.startsWith('93')
        ? digits.substring(2)
        : (digits.startsWith('0') ? digits.substring(1) : digits);
    if (local.length < 2) return null;
    switch (local.substring(0, 2)) {
      case '79':
      case '72':
        return AfghanTelecomCarrier.roshan;
      case '78':
      case '73':
        return AfghanTelecomCarrier.etisalat;
      case '77':
      case '76':
        return AfghanTelecomCarrier.atoma;
      case '70':
      case '71':
        return AfghanTelecomCarrier.awcc;
      case '74':
        return AfghanTelecomCarrier.salaam;
      default:
        return null;
    }
  }

  String _carrierNameDari(AfghanTelecomCarrier? carrier) {
    switch (carrier) {
      case AfghanTelecomCarrier.roshan:
        return 'روشن';
      case AfghanTelecomCarrier.etisalat:
        return 'اتصالات';
      case AfghanTelecomCarrier.atoma:
        return 'اتوما';
      case AfghanTelecomCarrier.awcc:
        return 'افغان بیسیم';
      case AfghanTelecomCarrier.salaam:
        return 'سلام';
      case null:
        return 'تشخیص خودکار شبکه';
    }
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final carrier = _detectCarrier(_phoneCtrl.text);
    final atraTax = _selectedTopUpAfn ~/ 10;
    final netAirtime = _selectedTopUpAfn - atraTax;

    return Scaffold(
      backgroundColor: PBankColors.lightCanvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Text(
                'خدمات افغانستان',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: PBankColors.lightTextPrimary,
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
                    const Text(
                      'کریدت موبایل (۵ شبکه مخابراتی)',
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: PBankColors.lightTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneCtrl,
                      onChanged: (_) => setState(() {}),
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'شماره موبایل افغانی',
                        suffixText: _carrierNameDari(carrier),
                        filled: true,
                        fillColor: PBankColors.lightCanvas,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: PBankColors.lightBorder),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <int>[100, 250, 500, 1000].map((int amt) {
                        final selected = amt == _selectedTopUpAfn;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ChoiceChip(
                              label: Text(AfghanDariFormatters.toDariDigits(amt.toString())),
                              selected: selected,
                              selectedColor: PBankColors.pistachioFill,
                              onSelected: (_) => setState(() => _selectedTopUpAfn = amt),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'مالیات ۱۰٪ اترا: ${AfghanDariFormatters.formatAfn(atraTax)} • کریدت خالص: ${AfghanDariFormatters.formatAfn(netAirtime)}',
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 12,
                        color: PBankColors.lightTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Divider(color: PBankColors.lightBorder),
                    const SizedBox(height: 16),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: PBankColors.pistachioSoft,
                        child: Icon(LucideIcons.zap, color: PBankColors.pistachioInkLight),
                      ),
                      title: const Text(
                        'بل برق برشنا (DABS)',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontWeight: FontWeight.w700,
                          color: PBankColors.lightTextPrimary,
                        ),
                      ),
                      subtitle: Text(
                        widget.isPlatinum
                            ? 'کارمزد صفر برای اعضای پلاتینیوم پی‌بانک'
                            : 'پرداخت فوری بل برق با رسید رسمی',
                        style: const TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12,
                          color: PBankColors.lightTextSecondary,
                        ),
                      ),
                      trailing: const Icon(LucideIcons.chevronLeft, size: 18),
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
