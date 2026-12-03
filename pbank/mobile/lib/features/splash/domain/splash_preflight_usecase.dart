/// Pure Dart `splash/domain/` hardware & runtime security preflight UseCase.
///
/// Zero Flutter / UI imports.

enum SplashPreflightVerdict {
  readyAuthenticated,
  readyNeedsOnboarding,
  blockedCompromisedDevice,
  blockedHardwareKeyMissing,
  blockedTlsPinMismatch,
}

class SplashPreflightEvaluation {
  const SplashPreflightEvaluation({
    required this.verdict,
    required this.canEnterApp,
    required this.messageDari,
  });

  final SplashPreflightVerdict verdict;
  final bool canEnterApp;
  final String messageDari;
}

class ExecuteSplashPreflightUseCase {
  const ExecuteSplashPreflightUseCase();

  SplashPreflightEvaluation evaluate({
    required bool isDeviceCompromised,
    required bool hasHardwareKeystore,
    required bool isTlsPinVerified,
    required bool hasActiveSessionToken,
  }) {
    if (isDeviceCompromised) {
      return const SplashPreflightEvaluation(
        verdict: SplashPreflightVerdict.blockedCompromisedDevice,
        canEnterApp: false,
        messageDari: 'محیط دستگاه ناامن تشخیص داده شد (RASP)',
      );
    }
    if (!hasHardwareKeystore) {
      return const SplashPreflightEvaluation(
        verdict: SplashPreflightVerdict.blockedHardwareKeyMissing,
        canEnterApp: false,
        messageDari: 'کلید سخت‌افزاری تراکنش در دسترس نیست',
      );
    }
    if (!isTlsPinVerified) {
      return const SplashPreflightEvaluation(
        verdict: SplashPreflightVerdict.blockedTlsPinMismatch,
        canEnterApp: false,
        messageDari: 'پین امنیتی شبکه تأیید نشد',
      );
    }
    if (hasActiveSessionToken) {
      return const SplashPreflightEvaluation(
        verdict: SplashPreflightVerdict.readyAuthenticated,
        canEnterApp: true,
        messageDari: 'نشست امنیتی معتبر است',
      );
    }
    return const SplashPreflightEvaluation(
      verdict: SplashPreflightVerdict.readyNeedsOnboarding,
      canEnterApp: true,
      messageDari: 'نیازمند ورود با شماره موبایل',
    );
  }
}
