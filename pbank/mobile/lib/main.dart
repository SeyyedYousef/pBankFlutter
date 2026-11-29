import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router/app_shell.dart';
import 'app/theme/pbank_theme.dart';
import 'shared/lifecycle/app_lifecycle_lock_observer.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: PBankApplication()));
}

class PBankApplication extends StatefulWidget {
  const PBankApplication({super.key});

  @override
  State<PBankApplication> createState() => _PBankApplicationState();
}

class _PBankApplicationState extends State<PBankApplication> {
  int _themeIndex = 0;

  PBankThemeMode get _activeMode => switch (_themeIndex) {
        1 => PBankThemeMode.obsidianDark,
        2 => PBankThemeMode.trueAmoled,
        _ => PBankThemeMode.platinumDaylight,
      };

  @override
  Widget build(BuildContext context) {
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
        // Clamp text scale factor between [0.95, 1.25] so extreme OS accessibility font scaling
        // never clips or overflows 44px tabular AFN hero numbers on 360dp devices.
        final media = MediaQuery.of(context);
        final clampedScaler = media.textScaler.clamp(
          minScaleFactor: 0.95,
          maxScaleFactor: 1.25,
        );
        return MediaQuery(
          data: media.copyWith(textScaler: clampedScaler),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: AppLifecycleLockObserver(
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      home: PBankAppShell(
        selectedThemeIndex: _themeIndex,
        onSelectThemeIndex: (int idx) => setState(() => _themeIndex = idx),
        showInitialSplash: true,
      ),
    );
  }
}
