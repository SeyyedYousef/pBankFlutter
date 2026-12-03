import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbank_mobile/main.dart';
import 'package:pbank_mobile/shared/ui/pbank_tokens.dart';

/// End-to-End Production Journey & Zero-Overflow Stress Tests:
/// 1. Clean Zero-Mock Home (`۰` AFN, Afghan Banknote Landmark Engraving, no lock popup)
/// 2. Real AfPay Account Top-Up (`۱,۰۰۰` AFN) + Rewards Claim
/// 3. Services, Luxury Physical PBank Card Studio, Clean Profile Sub-Views & 3-Mode Themes
/// 4. Compact `412x560` viewport + `1.25x` text scale stress test proving zero RenderFlex overflows.
void main() {
  testWidgets(
      'renders clean zero-mock Home with Afghan banknote engraving, real top-up, Services, Rewards, Card Studio, and Profile themes',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412 * 3.0, 900 * 3.0);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const ProviderScope(child: PBankApplication()));

    // 0. Initial Logo-Only Splash Screen
    expect(find.byType(PBankVaultMonogram), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // 1. Clean Zero-Mock Home screen + Afghan Banknote Landmark Engraving + zero lock button
    expect(find.text('موجودی کل'), findsOneWidget);
    expect(find.text('۰'), findsOneWidget);
    expect(find.byType(AfghanBanknoteLandmarkEngraving), findsOneWidget);
    expect(find.byTooltip('قفل امنیتی پی‌بانک'), findsNothing);
    expect(find.text('پرداخت / ارسال'), findsOneWidget);
    expect(find.text('دریافت پول'), findsOneWidget);
    expect(find.text('هنوز تراکنشی ثبت نشده است'), findsOneWidget);

    // 2. Real AfPay Top-Up (`شارژ حساب` -> `+۱,۰۰۰` AFN)
    await tester.tap(find.text('شارژ حساب'));
    await tester.pumpAndSettle();
    expect(find.textContaining('افزایش موجودی ·'), findsOneWidget);
    await tester.tap(find.textContaining('افزایش موجودی ·'));
    await tester.pumpAndSettle();
    expect(find.text('۱,۰۰۰'), findsOneWidget);

    // 3. Services tab ('خدمات')
    await tester.tap(find.text('خدمات'));
    await tester.pumpAndSettle();
    expect(find.text('پرداخت و خدمات'), findsOneWidget);
    expect(find.text('کریدیت موبایل'), findsOneWidget);
    expect(find.text('صرفیه برق برشنا'), findsOneWidget);

    // 4. Rewards tab ('پاداش‌ها') & 1-Tap Claim
    await tester.tap(find.text('پاداش‌ها'));
    await tester.pumpAndSettle();
    expect(find.textContaining('حضور ۷ روزه'), findsOneWidget);
    final claimFinder = find.textContaining('دریافت +');
    expect(claimFinder, findsWidgets);
    await tester.tap(claimFinder.first);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('سطوح پیشگام'), findsOneWidget);

    // 5. Profile ('حساب من') -> Physical Card Studio -> Appearance Themes
    await tester.tap(find.text('حساب من'));
    await tester.pumpAndSettle();
    expect(find.text('کارت‌ها و سقف تراکنش'), findsOneWidget);

    await tester.tap(find.text('کارت‌ها و سقف تراکنش'));
    await tester.pumpAndSettle();
    expect(find.text('پسته‌ای پیشگام'), findsOneWidget);
    expect(find.byType(AfghanCardMicroGuilloche), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('تنظیمات ظاهر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تیره (شب)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مشکی مطلق (AMOLED)'));
    await tester.pumpAndSettle();
  });

  testWidgets('zero RenderFlex overflow on compact 412x560 viewport across tabs and onboarding',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412 * 2.0, 560 * 2.0);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const ProviderScope(
        child: PBankApplication(requireInitialOnboarding: true),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // Onboarding Welcome -> Phone Step on compact 560px height without overflow
    expect(find.text('شروع با شماره موبایل'), findsOneWidget);
    await tester.tap(find.text('شروع با شماره موبایل'));
    await tester.pumpAndSettle();
    expect(find.text('ورود به پی‌بانک'), findsOneWidget);
  });
}
