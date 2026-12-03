import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../security/certificate_pinning_interceptor.dart';

/// Native `dart:io` TLS 1.3 SHA-256 Certificate Pinning adapter (`Android` / `iOS` / `Desktop`).
void configurePlatformTlsPinning(Dio dio, Set<String> normalizedPins) {
  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () {
      // Using `withTrustedRoots: false` ensures `badCertificateCallback` runs on EVERY TLS handshake,
      // defeating rogue system CAs and user-installed proxy certificates.
      final useStrictPinning = normalizedPins.isNotEmpty;
      final httpClient = HttpClient(
        context: SecurityContext(withTrustedRoots: !useStrictPinning),
      );
      httpClient.badCertificateCallback = (X509Certificate cert, String host, int port) {
        if (!useStrictPinning) {
          return false;
        }
        final certSha256Pin = CertificatePinningValidator.computeSha256Pin(
          Uint8List.fromList(cert.der),
        );
        return normalizedPins.contains(certSha256Pin);
      };
      return httpClient;
    },
  );
}
