/// Pure Dart `splash/domain/` bootstrap & hardware security preflight UseCase.
///
/// Zero Flutter / UI dependencies. Evaluates RASP status, Hardware Keystore readiness,
/// and SQLCipher local vault integrity during the PBank launch splash phase.

class SplashPreflightReport {
  const SplashPreflightReport({
    required this.raspClean,
    required this.hardwareKeyReady,
    required this.sqlCipherVaultReady,
    required this.stageLabelDari,
  });

  final bool raspClean;
  final bool hardwareKeyReady;
  final bool sqlCipherVaultReady;
  final String stageLabelDari;

  bool get canProceedToWallet =>
      raspClean && hardwareKeyReady && sqlCipherVaultReady;
}

abstract interface class SplashBootstrapRepository {
  Future<SplashPreflightReport> runSecurityPreflight();
}

class ExecuteSplashPreflightUseCase {
  const ExecuteSplashPreflightUseCase(this._repository);

  final SplashBootstrapRepository _repository;

  Future<SplashPreflightReport> execute() async {
    final report = await _repository.runSecurityPreflight();
    if (!report.raspClean) {
      throw StateError(
        'محیط اجرایی ناامن تشخیص داده شد (RASP Integrity Failure)',
      );
    }
    return report;
  }
}
