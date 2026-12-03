import 'package:dio/dio.dart';

/// Browser/Web TLS adapter where WebPKI + HSTS transport verification is managed by the browser engine.
void configurePlatformTlsPinning(Dio dio, Set<String> normalizedPins) {
  dio.options.extra['tls_pin_count'] = normalizedPins.length;
}
