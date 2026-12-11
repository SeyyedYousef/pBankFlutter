import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router/app_shell.dart';
import 'app/theme/pbank_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: PBankApplication()));
}

class PBankApplication extends StatefulWidget {
  const PBankApplication({
    super.key,
    this.requireInitialOnboarding = false,
  });

  final bool requireInitialOnboarding;

  @override
  State<PBankApplication> createState() => _PBankApplicationState();
}

class _PBankApplicationState extends State<PBankApplication> {
  int _themeIndex = 0;
  int _fontScalePercent = 100;

  PBankThemeMode get _activeMode => switch (_themeIndex) {
        1 => PBankThemeMode.obsidianDark,
        2 => PBankThemeMode.trueAmoled,
        _ => PBankThemeMode.platinumDaylight,
      };

  @override
  Widget build(BuildContext context) {
    final userScaleFactor = (_fontScalePercent / 100.0).clamp(0.88, 1.25);
    return MaterialApp(
      title: 'پی‌بانک — بانک پیشگام',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fa', 'AF'),
      supportedLocales: const <Locale>[Locale('fa', 'AF')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: PBankTheme.build(_activeMode),
      builder: (BuildContext context, Widget? child) {
        final media = MediaQuery.of(context);
        final effectiveScaler = TextScaler.linear(userScaleFactor);
        final appContent = Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );

        // On wide desktop browser windows, render inside an exact 412px mobile viewport bezel;
        // on real smartphones (Wi-Fi / native APK / IPA), render 100% full-bleed edge-to-edge.
        if (kIsWeb && media.size.width > 520) {
          const frameWidth = 412.0;
          final maxAvailHeight = media.size.height - 20.0;
          final frameHeight = maxAvailHeight < 560.0
              ? maxAvailHeight.clamp(360.0, 560.0)
              : maxAvailHeight.clamp(560.0, 900.0);
          final phoneMedia = media.copyWith(
            size: Size(frameWidth, frameHeight),
            textScaler: effectiveScaler,
          );
          return ColoredBox(
            color: const Color(0xFF0B0D0C),
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(34),
                  border: Border.all(
                    color: const Color(0xFF262C29),
                    width: 2,
                  ),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x99000000),
                      blurRadius: 40,
                      offset: Offset(0, 18),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: SizedBox(
                      width: frameWidth,
                      height: frameHeight,
                      child: MediaQuery(
                        data: phoneMedia,
                        child: appContent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return MediaQuery(
          data: media.copyWith(textScaler: effectiveScaler),
          child: appContent,
        );
      },
      home: PBankAppShell(
        selectedThemeIndex: _themeIndex,
        onSelectThemeIndex: (int idx) => setState(() => _themeIndex = idx),
        selectedFontScalePercent: _fontScalePercent,
        onSelectFontScalePercent: (int pct) => setState(() => _fontScalePercent = pct),
        showInitialSplash: true,
        requireInitialOnboarding: widget.requireInitialOnboarding,
      ),
    );
  }
}
