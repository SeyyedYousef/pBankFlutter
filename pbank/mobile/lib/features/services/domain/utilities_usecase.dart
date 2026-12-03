import 'dart:math' as math;

import '../../../entities/banking_models.dart';

/// Pure Dart Domain Calculators for Afghanistan Telecoms (10% ATRA Tax), DABS Breshna Electricity,
/// and all 12 Official Afghan Daily Tools (`AfghanDailyTools.tsx`).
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

class SolarSystemPlan {
  const SolarSystemPlan({
    required this.dailyWattHours,
    required this.panelCount,
    required this.batteryAh12V,
    required this.controllerAmps,
    required this.inverterWatts,
  });

  final int dailyWattHours;
  final int panelCount;
  final int batteryAh12V;
  final int controllerAmps;
  final int inverterWatts;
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
    if (faceValueAfn < 20 || faceValueAfn > 10000) return null;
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

  /// Afghanistan MoF monthly salary withholding tax (`قانون مالیات بر عایدات افغانستان`).
  int calculateMonthlySalaryTaxAfn(int grossSalaryAfn) {
    if (grossSalaryAfn <= 5000) return 0;
    if (grossSalaryAfn <= 12500) return ((grossSalaryAfn - 5000) * 0.02).round();
    if (grossSalaryAfn <= 100000) return 150 + ((grossSalaryAfn - 12500) * 0.10).round();
    return 8900 + ((grossSalaryAfn - 100000) * 0.20).round();
  }

  /// Afghanistan MoF monthly property rental tax.
  int calculateMonthlyRentTaxAfn(int grossRentAfn) {
    if (grossRentAfn <= 10000) return 0;
    if (grossRentAfn <= 100000) return ((grossRentAfn - 10000) * 0.10).round();
    return 9000 + ((grossRentAfn - 100000) * 0.15).round();
  }

  /// Stepped 2-month DABS Breshna electricity estimator (`رهایشی` vs `تجارتی`).
  int estimateBreshnaCycleBillAfn({required int kwh, required bool isCommercial}) {
    if (kwh <= 0) return 100;
    if (isCommercial) return (kwh * 12.5).round() + 100;
    var energy = 0.0;
    final b1 = math.min(kwh, 200);
    energy += b1 * 2.5;
    if (kwh > 200) {
      final b2 = math.min(kwh - 200, 200);
      energy += b2 * 3.75;
    }
    if (kwh > 400) {
      final b3 = math.min(kwh - 400, 300);
      energy += b3 * 6.5;
    }
    if (kwh > 700) {
      energy += (kwh - 700) * 10.0;
    }
    return energy.round() + 100;
  }

  /// Sharia 2.5% Wealth Zakat (`85g` 21K Gold Nisab = `435,200 AFN` at `5,120 AFN/g`).
  int calculateShariaZakatAfn({
    required int cashAfn,
    required double goldGrams,
    int debtAfn = 0,
    int goldGramRateAfn = 5120,
  }) {
    final nisab = 85 * goldGramRateAfn;
    final netWealth = math.max(0, (cashAfn + (goldGrams * goldGramRateAfn).round()) - debtAfn);
    if (netWealth < nisab) return 0;
    return (netWealth * 0.025).round();
  }

  /// Home Solar & Battery engineering calculator (`solar_planner`).
  SolarSystemPlan calculateHomeSolar({
    required int lightsCount,
    required int fansCount,
    required bool hasTv,
    required bool hasFridge,
    required int backupHours,
    required int panelWatts,
  }) {
    final totalWatts = (lightsCount * 15) +
        (fansCount * 65) +
        (hasTv ? 110 : 0) +
        (hasFridge ? 220 : 0);
    final dailyWh = math.max(60, totalWatts * backupHours);
    final panels = math.max(1, ((dailyWh * 1.3) / (panelWatts * 5)).ceil());
    final batteryAh = math.max(100, ((dailyWh / (12 * 0.7)) / 50).ceil() * 50);
    final controllerA = math.max(20, ((((panels * panelWatts) / 12) * 1.25) / 10).ceil() * 10);
    final inverterW = math.max(1000, ((totalWatts * 1.5) / 500).ceil() * 500);
    return SolarSystemPlan(
      dailyWattHours: dailyWh,
      panelCount: panels,
      batteryAh12V: batteryAh,
      controllerAmps: controllerA,
      inverterWatts: inverterW,
    );
  }
}
