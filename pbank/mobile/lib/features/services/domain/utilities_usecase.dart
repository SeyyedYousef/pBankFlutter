import '../../../entities/banking_models.dart';

/// Pure Dart Domain Calculator for Afghanistan Telecoms (10% ATRA Tax) & DABS Breshna Electricity.
/// Zero Flutter UI imports.
class AfghanUtilitiesQuote {
  const AfghanUtilitiesQuote({
    required this.carrier,
    required this.faceValueAfn,
    required this.atraTax10PctAfn,
    required this.netAirtimeAfn,
    required this.cashbackAfn,
  });

  final AfghanTelecomCarrier carrier;
  final int faceValueAfn;
  final int atraTax10PctAfn;
  final int netAirtimeAfn;
  final int cashbackAfn;
}

class CalculateAfghanUtilitiesUseCase {
  const CalculateAfghanUtilitiesUseCase();

  AfghanTelecomCarrier? detectCarrier(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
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

  AfghanUtilitiesQuote? quoteMobileTopUp({
    required String rawPhone,
    required int faceValueAfn,
    required bool isPlatinum,
  }) {
    if (faceValueAfn < 50 || faceValueAfn > 10000) return null;
    final carrier = detectCarrier(rawPhone);
    if (carrier == null) return null;
    final atraTax = faceValueAfn ~/ 10;
    final netAirtime = faceValueAfn - atraTax;
    final bps = isPlatinum ? 314 : 100;
    return AfghanUtilitiesQuote(
      carrier: carrier,
      faceValueAfn: faceValueAfn,
      atraTax10PctAfn: atraTax,
      netAirtimeAfn: netAirtime,
      cashbackAfn: (faceValueAfn * bps) ~/ 10000,
    );
  }

  int calculateBreshnaTotalAfn({
    required int billAmountAfn,
    required bool isPlatinumOrPremium,
  }) {
    final fee = isPlatinumOrPremium ? 0 : 15;
    return billAmountAfn + fee;
  }
}
