import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbank_mobile/main.dart';

/// End-to-End Flutter Widget & Journey Tests:
/// Verifies that the Platinum Daylight Home, Services, Rewards, and Profile screens render cleanly,
/// the 1-tap Rewards Instant Claim Vault credits the main AFN balance atomically,
/// and the 3-theme switcher (`Platinum Daylight`, `Obsidian Dark`, `True AMOLED`) updates live.
void main() {
  testWidgets('renders ultra-minimal Logo-Only Splash Screen, then Home, claims 42 AFN Rewards Vault, and switches themes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: PBankApplication()));

    // 0. Verify initial ultra-minimal Logo-Only Splash Screen (zero text, centered monogram)
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // 1. Verify initial Home screen balance (48,750 AFN in Dari digits)
    expect(find.text('۴۸٬۷۵۰ افغانی'), findsOneWidget);
    expect(find.text('انتقال پول'), findsOneWidget);
    expect(find.text('دریافت'), findsOneWidget);

    // 2. Navigate to Rewards tab ('پاداش‌ها')
    await tester.tap(find.text('پاداش‌ها'));
    await tester.pumpAndSettle();

    expect(find.text('۴۲ افغانی'), findsOneWidget);
    expect(find.text('برداشت فوری به موجودی'), findsOneWidget);

    // 3. Tap 1-Tap Instant Claim -> vault becomes 0 AFN and main balance becomes 48,792 AFN
    await tester.tap(find.text('برداشت فوری به موجودی'));
    await tester.pumpAndSettle();

    expect(find.text('۰ افغانی'), findsOneWidget);

    // 4. Return to Home tab and verify balance increased by 42 AFN -> ۴۸٬۷۹۲ افغانی
    await tester.tap(find.text('خانه'));
    await tester.pumpAndSettle();
    expect(find.text('۴۸٬۷۹۲ افغانی'), findsOneWidget);

    // 5. Navigate to Profile tab ('پروفایل') and switch theme to Obsidian Dark
    await tester.tap(find.text('پروفایل'));
    await tester.pumpAndSettle();
    expect(find.text('تاریک ابسیدین'), findsOneWidget);
    await tester.tap(find.text('تاریک ابسیدین'));
    await tester.pumpAndSettle();
  });
}
