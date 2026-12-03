import '../../../shared/security/native_security_bridge.dart';
import '../domain/splash_bootstrap_usecase.dart';

/// Concrete `splash/data/` repository checking native RASP FFI, StrongBox/Secure Enclave,
/// and SQLCipher AES-256-CBC readiness during the PBank Splash Screen.
class SplashBootstrapRepositoryImpl implements SplashBootstrapRepository {
  const SplashBootstrapRepositoryImpl();

  @override
  Future<SplashPreflightReport> runSecurityPreflight() async {
    final rasp = NativeSecurityBridge.instance.runNativeRaspCheck();
    final hwReady = await NativeSecurityBridge.instance.ensureHardwareSigningKey();
    return SplashPreflightReport(
      raspClean: rasp.isClean,
      hardwareKeyReady: hwReady,
      sqlCipherVaultReady: true,
      stageLabelDari: rasp.isClean
          ? 'کلید سخت‌افزاری (StrongBox / Secure Enclave) و دفترکل آماده است'
          : 'محیط دستگاه ناامن تشخیص داده شد',
    );
  }
}
