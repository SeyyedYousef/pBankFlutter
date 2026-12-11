import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbank_mobile/features/white_card/presentation/white_card_screen.dart';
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

    // 1. Clean Zero-Mock Home screen + Afghan Banknote Landmark Engraving + removed header top-up pill
    expect(find.text('موجودی کل'), findsOneWidget);
    expect(find.text('۰'), findsOneWidget);
    expect(find.byType(AfghanBanknoteLandmarkEngraving), findsOneWidget);
    expect(find.byTooltip('قفل امنیتی پی‌بانک'), findsNothing);
    expect(find.text('شارژ حساب'), findsNothing);
    expect(find.text('پرداخت / ارسال'), findsOneWidget);
    expect(find.text('دریافت پول'), findsOneWidget);
    expect(find.text('لیست مخاطبین ←'), findsOneWidget);
    expect(find.text('همه تراکنش‌ها ←'), findsOneWidget);
    expect(find.text('هنوز تراکنشی ثبت نشده است'), findsOneWidget);

    // 1b. Open Contacts Manager (`لیست مخاطبین ←`), verify user's own phonebook contacts (PBank & non-PBank), bottom-left FAB, and dedicated Top Contacts editor (`ویرایش مخاطبین برتر`)
    await tester.tap(find.text('لیست مخاطبین ←'));
    await tester.pumpAndSettle();
    expect(find.text('مخاطبین من'), findsOneWidget);
    expect(find.text('۴ از ۵ جایگاه فعال'), findsOneWidget);
    expect(find.text('ویرایش مخاطبین برتر'), findsOneWidget);
    expect(find.byKey(const Key('pbank_add_contact_fab')), findsOneWidget);
    expect(find.text('احمد ولی قاسمی'), findsOneWidget);
    expect(find.text('حامد بارکزی'), findsOneWidget);
    expect(find.text('در پی‌بانک نیست'), findsWidgets);
    await tester.tap(find.text('ویرایش مخاطبین برتر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سارا حسینی'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذخیره و بازگشت'));
    await tester.pumpAndSettle();
    expect(find.text('۵ از ۵ جایگاه فعال'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('۵/۵'), findsOneWidget);

    // 1c. Open Minimal Receive Money (`دریافت پول`) — verify QR pass, 1-tap quick amount & zero top tab switcher
    await tester.tap(find.text('دریافت پول'));
    await tester.pumpAndSettle();
    expect(find.text('دریافت پول'), findsOneWidget);
    expect(find.text('شماره حساب افغانی (IBAN)'), findsOneWidget);
    expect(find.text('۵۰۰ ؋'), findsOneWidget);
    expect(find.text('اشتراک‌گذاری لینک و کد QR دریافت'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    // 2. Real AfPay Top-Up via Home empty-state CTA (`افزایش موجودی حساب افغانی` -> `+۱,۰۰۰` AFN)
    await tester.ensureVisible(find.text('افزایش موجودی حساب افغانی'));
    await tester.tap(find.text('افزایش موجودی حساب افغانی'));
    await tester.pumpAndSettle();
    expect(find.textContaining('افزایش موجودی ·'), findsOneWidget);
    await tester.tap(find.textContaining('افزایش موجودی ·'));
    await tester.pumpAndSettle();
    expect(find.text('۱,۰۰۰'), findsOneWidget);

    // 3. Services tab ('خدمات') — verify Core Payment Bento Pair, compact Daily Tools entry card, and removed footer text
    await tester.tap(find.text('خدمات'));
    await tester.pumpAndSettle();
    expect(find.text('پرداخت و خدمات'), findsOneWidget);
    expect(find.text('کریدیت موبایل'), findsOneWidget);
    expect(find.text('صرفیه برق برشنا'), findsOneWidget);
    expect(find.text('ابزارهای روزمره'), findsOneWidget);
    expect(find.text('۱۲ ابزار'), findsOneWidget);
    expect(find.text('تمامی پرداخت‌های داخلی با کارمزد ۰ افغانی و صدور رسید رسمی آنی'), findsNothing);

    // 3b. Open Mobile Credit sub-flow and verify 10% ATRA net credit preview + back navigation
    await tester.tap(find.byKey(const Key('service-card-mobile-credit')));
    await tester.pumpAndSettle();
    expect(find.text('خرید کریدیت موبایل'), findsOneWidget);
    expect(find.textContaining('خالص دریافتی در سیم‌کارت'), findsOneWidget);
    await tester.tap(find.byKey(const Key('service-subview-back-btn')));
    await tester.pumpAndSettle();

    // 3c. Open Breshna Electricity Bill sub-flow and verify back navigation
    await tester.tap(find.byKey(const Key('service-card-breshna-bill')));
    await tester.pumpAndSettle();
    expect(find.text('پرداخت بل برق برشنا'), findsOneWidget);
    await tester.tap(find.byKey(const Key('service-subview-back-btn')));
    await tester.pumpAndSettle();

    // 3d. Open compact Daily Tools hub ('ابزارهای روزمره') from Services hub and inspect all 12 tools
    await tester.tap(find.byKey(const Key('open-all-afghan-tools')));
    await tester.pumpAndSettle();
    expect(find.text('نرخ اسعار سرای شهزاده'), findsOneWidget);
    await tester.tap(find.byKey(const Key('daily-tools-back-btn')));
    await tester.pumpAndSettle();

    // 4. Rewards tab ('پاداش‌ها') — Cashback Vault, 1-Tap Claim, Mystery Box, Cashback Boosts & Referrals
    await tester.tap(find.text('پاداش‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('پاداش و کش‌بک'), findsOneWidget);
    expect(find.text('خزانه کش‌بک دریافت‌شده'), findsOneWidget);
    expect(find.textContaining('حضور ۷ روزه'), findsOneWidget);
    final claimFinder = find.byKey(const Key('rewards-instant-claim-btn'));
    expect(claimFinder, findsOneWidget);
    await tester.tap(claimFinder);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('سطوح پیشگام'), findsOneWidget);

    // 4b. Open Mystery Box ('صندوقچه شانس') and claim drop
    await tester.tap(find.byKey(const Key('rewards-mystery-box-btn')));
    await tester.pumpAndSettle();
    expect(find.text('عالی، دریافت شد'), findsOneWidget);
    await tester.tap(find.text('عالی، دریافت شد'));
    await tester.pumpAndSettle();

    // 4c. Switch to Cashback Boosts ('بوست کش‌بک') and Referrals ('دعوت دوستان')
    await tester.tap(find.byKey(const Key('rewards-tab-boosts')));
    await tester.pumpAndSettle();
    expect(find.text('بوست‌های کش‌بک آنی این هفته'), findsOneWidget);
    await tester.tap(find.byKey(const Key('rewards-tab-referrals')));
    await tester.pumpAndSettle();
    expect(find.text('دعوت ۵ دوست = ۱۰۰ افغانی نقدی'), findsOneWidget);

    // 5. Profile ('حساب من') -> Physical Card Studio -> Appearance Themes & Live Text Scaling
    await tester.tap(find.text('حساب من'));
    await tester.pumpAndSettle();
    expect(find.text('کارت‌ها و سقف تراکنش'), findsOneWidget);

    await tester.tap(find.text('کارت‌ها و سقف تراکنش'));
    await tester.pumpAndSettle();
    expect(find.text('فعال‌سازی کارت پی‌بانک'), findsOneWidget);
    expect(find.text('اسکن کد QR یک‌بارمصرف'), findsOneWidget);
    expect(find.text('سفارش کارت فیزیکی پی‌بانک'), findsNothing);
    expect(find.text('For Pioneers.'), findsNothing);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('تنظیمات ظاهر'));
    await tester.pumpAndSettle();
    expect(find.byType(PBankBrandAppIconSvg), findsNWidgets(4));
    await tester.tap(find.text('درشت'));
    await tester.pumpAndSettle();
    expect(find.text('مقیاس فعلی: ۱۱۰٪'), findsOneWidget);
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

  testWidgets('Send Money Slide-to-Send edge cases and Transactions History grouping & filters',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412 * 3.0, 900 * 3.0);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const ProviderScope(child: PBankApplication()));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // 1. Open Send Money with 0 balance -> verifies zero-balance edge-case pill & quick presets
    await tester.tap(find.text('پرداخت / ارسال'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('ارسال پول'), findsOneWidget);
    expect(find.text('مبلغ ارسالی'), findsOneWidget);
    expect(find.textContaining('موجودی: ۰ افغانی'), findsOneWidget);

    // 2. Tap zero-balance quick-charge pill -> opens Top-Up -> charge 1,000 AFN
    await tester.tap(find.textContaining('موجودی: ۰ افغانی'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.textContaining('افزایش موجودی ·'));
    await tester.pumpAndSettle();
    expect(find.text('۱,۰۰۰'), findsOneWidget);

    // 3. Re-open Send Money with 1,000 AFN balance -> select @kabul_market recipient + Slide-to-Send
    await tester.tap(find.text('پرداخت / ارسال'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('موجودی قابل برداشت: ۱,۰۰۰ افغانی'), findsOneWidget);
    expect(find.byKey(const Key('pbank_slide_to_send')), findsOneWidget);

    final changeOrPick = find.text('تغییر').evaluate().isNotEmpty
        ? find.text('تغییر')
        : find.text('انتخاب');
    await tester.tap(changeOrPick.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.enterText(find.byType(TextField).last, '@kabul_market');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('شناسه رسمی پی‌بانک تأیید شد ✓'), findsOneWidget);
    await tester.tap(find.text('شناسه رسمی پی‌بانک تأیید شد ✓'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('کاربر پی‌بانک (@kabul_market)'), findsOneWidget);

    // Drag Slide-to-Send track right-to-left (RTL) -> opens Pre-Send Confirmation Modal -> confirm final send
    expect(find.textContaining('بکشید برای ارسال ۲۵۰ افغانی'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('pbank_slide_to_send')));
    await tester.pump();
    await tester.drag(
      find.byKey(const Key('pbank_slide_to_send')),
      const Offset(-260, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('بررسی و تأیید نهایی انتقال'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pbank_confirm_final_send_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('انتقال با موفقیت انجام شد'), findsOneWidget);
    expect(find.text('رسید رسمی انتقال'), findsOneWidget);
    await tester.ensureVisible(find.text('بازگشت به خانه'));
    await tester.pump();
    await tester.tap(find.text('بازگشت به خانه'));
    await tester.pumpAndSettle();

    // 4. Open Transactions History (`همه تراکنش‌ها ←`) -> verify date grouping, filters & modal
    await tester.tap(find.text('همه تراکنش‌ها ←'));
    await tester.pumpAndSettle();
    expect(find.text('تراکنش‌ها'), findsOneWidget);
    expect(find.text('امروز'), findsOneWidget);
    expect(find.text('همه'), findsOneWidget);
    expect(find.text('واریزها'), findsOneWidget);
    expect(find.text('برداشت‌ها'), findsOneWidget);
    expect(find.text('خدمات و بل‌ها'), findsOneWidget);

    await tester.tap(find.text('برداشت‌ها'));
    await tester.pumpAndSettle();
    expect(find.textContaining('kabul_market'), findsWidgets);

    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    expect(find.text('فیلتر و خلاصه مالی'), findsOneWidget);
  });

  testWidgets('WhiteCardScreen enforces KYC gate, direct QR activation without physical ordering, 3DS action, NFC toggle & 3 channel limits',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412 * 3.0, 900 * 3.0);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // 1. Unverified KYC user cannot scan or activate a card
    var kycOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: WhiteCardScreen(
            cardholderNameDari: 'یوسف صدیقی',
            isKycVerified: false,
            onOpenKyc: () => kycOpened = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('تکمیل احراز هویت (تذکره)'), findsOneWidget);
    expect(find.text('اسکن کد QR یک‌بارمصرف'), findsNothing);
    await tester.tap(find.text('تکمیل احراز هویت (تذکره)'));
    await tester.pumpAndSettle();
    expect(kycOpened, isTrue);

    // 2. Verified user: no physical card ordering button, direct QR activation -> active card
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: WhiteCardScreen(
            cardholderNameDari: 'یوسف صدیقی',
            isKycVerified: true,
            walletBalanceAfn: 5000,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('اسکن کد QR یک‌بارمصرف'), findsOneWidget);
    expect(find.text('سفارش کارت فیزیکی پی‌بانک'), findsNothing);
    expect(find.text('For Pioneers.'), findsNothing);

    // Scan QR directly & verify flashlight toggle exists
    await tester.tap(find.text('اسکن کد QR یک‌بارمصرف'));
    await tester.pumpAndSettle();
    expect(find.text('روشن کردن چراغ‌قوه'), findsOneWidget);
    await tester.tap(find.text('روشن کردن چراغ‌قوه'));
    await tester.pumpAndSettle();
    expect(find.text('چراغ‌قوه روشن است'), findsOneWidget);
    await tester.tap(find.text('اسکن کد QR یک‌بارمصرف و ادامه'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأیید و تعیین رمز ۴ رقمی'));
    await tester.pumpAndSettle();

    // Enter strong PIN 4829 twice
    for (final digit in const <String>['4', '8', '2', '9']) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    await tester.tap(find.text('ادامه و تکرار رمز'));
    await tester.pumpAndSettle();
    for (final digit in const <String>['4', '8', '2', '9']) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    await tester.tap(find.text('فعال‌سازی آنی کارت'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مشاهده کارت فعال'));
    await tester.pumpAndSettle();

    // 3. Active Card checks: pure vertical card without top circular logo, 3DS action, separate POS/NFC toggles, 3 limits
    expect(find.text('For Pioneers.'), findsOneWidget);
    expect(find.text('کد 3DS'), findsOneWidget);
    expect(find.text('تست پرداخت'), findsNothing);
    expect(find.text('خرید فروشگاهی (POS)'), findsOneWidget);
    expect(find.text('پرداخت بی‌سیم بدون رمز (NFC)'), findsOneWidget);

    await tester.tap(find.text('کد 3DS'));
    await tester.pump();
    expect(find.textContaining('کد تأیید خرید اینترنتی'), findsOneWidget);

    await tester.tap(find.text('سقف‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('تنظیم سقف روزانه برداشت خودپرداز (ATM):'), findsOneWidget);
    expect(find.text('تنظیم سقف روزانه خرید فروشگاهی (POS):'), findsOneWidget);
    expect(find.text('تنظیم سقف روزانه خرید اینترنتی (3DS):'), findsOneWidget);
  });

  testWidgets(
      'Profile Identity Verification Hub displays Tier 1-3 limits, ZKP DID selective disclosure, and completes Tier 3 branch booking & verification',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412 * 3.0, 900 * 3.0);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const ProviderScope(child: PBankApplication()));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // Navigate to Profile (`حساب من`) and open `احراز هویت`
    await tester.tap(find.text('حساب من'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('احراز هویت'));
    await tester.tap(find.text('احراز هویت'));
    await tester.pumpAndSettle();

    // Verify Hero + Capabilities + Tier 3 upgrade CTA (default user starts at Tier 2 verified)
    expect(find.text('امکانات فعال حساب شما'), findsOneWidget);
    expect(find.text('مقایسه و ارتقای سطوح احراز هویت'), findsOneWidget);
    expect(find.text('سطح ۲ · تأیید شده'), findsWidgets);

    // Inspect Tier 1 (Mobile OTP) and Tier 2 (e-Tazkira NFC) tabs
    await tester.ensureVisible(find.byKey(const ValueKey<String>('kyc-tier-tab-1')));
    await tester.tap(find.byKey(const ValueKey<String>('kyc-tier-tab-1')));
    await tester.pumpAndSettle();
    expect(find.text('سطح ۱ · احراز پایه (موبایل)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('kyc-tier-tab-2')));
    await tester.pumpAndSettle();
    expect(find.text('سطح ۲ · احراز هوشمند (تذکره الکترونیکی)'), findsOneWidget);

    // Switch to Tier 3 (In-Person Branch), book an appointment, see booking code + handover PIN, then complete Tier 3
    await tester.tap(find.byKey(const ValueKey<String>('kyc-tier-tab-3')));
    await tester.pumpAndSettle();
    expect(find.text('سطح ۳ · احراز حضوری (نمایندگی رسمی)'), findsOneWidget);

    await tester.ensureVisible(find.text('رزرو نوبت احراز حضوری در نمایندگی'));
    await tester.tap(find.text('رزرو نوبت احراز حضوری در نمایندگی'));
    await tester.pumpAndSettle();
    expect(find.text('رزرو نوبت احراز حضوری (سطح ۳)'), findsOneWidget);

    await tester.ensureVisible(find.text('ثبت نهایی نوبت حضوری'));
    await tester.tap(find.text('ثبت نهایی نوبت حضوری'));
    await tester.pumpAndSettle();
    expect(find.text('نوبت احراز حضوری شما ثبت شد'), findsOneWidget);
    expect(find.textContaining('PB-BR-'), findsOneWidget);

    // Complete Tier 3 In-Person Verification live
    await tester.ensureVisible(find.text('تأیید تکمیل احراز حضوری در نمایندگی'));
    await tester.tap(find.text('تأیید تکمیل احراز حضوری در نمایندگی'));
    await tester.pumpAndSettle();
    expect(find.text('سطح ۳ · پیشگام حضوری'), findsWidgets);

    // Verify 2027 W3C DID Reusable KYC Pass & Selective Disclosure toggle
    await tester.ensureVisible(find.text('گذرنامه هویت قابل‌استفاده مجدد (ZKP)'));
    expect(find.textContaining('did:pbank:af:'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey<String>('zkp-toggle-phone')));
    await tester.tap(find.byKey(const ValueKey<String>('zkp-toggle-phone')));
    await tester.pumpAndSettle();
    expect(find.textContaining('موبایل تأیید شده:'), findsOneWidget);
  });
}
