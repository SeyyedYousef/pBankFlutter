import 'dart:math';

import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import 'api_client_pinning_web.dart'
    if (dart.library.io) 'api_client_pinning_io.dart';

/// Production Banking HTTP/2 Client:
/// - Real SHA-256 Certificate Pinning enforced on native platforms via `SecurityContext(withTrustedRoots: false)`
/// - Automatic `Authorization: Bearer <token>`, `X-PBank-Timestamp`, and RFC 9562 `UUIDv7` `Idempotency-Key`
/// - Exponential backoff with decorrelated jitter for transient network timeouts
class PBankApiClient {
  PBankApiClient({
    required String baseUrl,
    required Set<String> pinnedSpkiSha256Base64,
    String? initialBearerToken,
  })  : _bearerToken = initialBearerToken,
        _dio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 8),
            receiveTimeout: const Duration(seconds: 12),
            headers: <String, Object>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'X-PBank-Client': 'flutter-3.47-impeller',
            },
          ),
        ) {
    final normalizedPins = pinnedSpkiSha256Base64
        .map((String p) => p.startsWith('sha256/') ? p : 'sha256/$p')
        .toSet();
    configurePlatformTlsPinning(_dio, normalizedPins);
    _dio.interceptors.add(
      _AuthIdempotencyAndRetryInterceptor(
        dio: _dio,
        tokenReader: () => _bearerToken,
      ),
    );
  }

  final Dio _dio;
  String? _bearerToken;

  Dio get client => _dio;

  void setSessionToken(String? token) {
    _bearerToken = token;
  }

  /// Layer 9: Fetches customer's multi-channel notification delivery inbox.
  Future<List<Map<String, dynamic>>> fetchNotifications() async {
    final resp = await _dio.get<Map<String, dynamic>>('/v1/notifications');
    final raw = resp.data?['notifications'];
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    return const <Map<String, dynamic>>[];
  }

  /// Layer 9: Fetches customer's Chatwoot-style live support & dispute tickets.
  Future<List<Map<String, dynamic>>> fetchSupportTickets() async {
    final resp = await _dio.get<Map<String, dynamic>>('/v1/support/tickets');
    final raw = resp.data?['tickets'];
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    return const <Map<String, dynamic>>[];
  }

  /// Layer 9: Opens a new authenticated customer support or dispute ticket.
  Future<Map<String, dynamic>> createSupportTicket({
    required String category,
    required String subject,
    required String message,
    String? linkedTransferId,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/v1/support/tickets',
      data: <String, Object?>{
        'category': category,
        'subject': subject,
        'message': message,
        if (linkedTransferId != null) 'linked_transfer_id': linkedTransferId,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }

  /// Layer 7: Sends a binary ISO 8583 network echo request through the smart AfPay rail router.
  Future<Map<String, dynamic>> sendIso8583Echo({
    required String stan,
    required String terminalId,
    int? amountPuls,
  }) async {
    final resp = await _dio.post<Map<String, dynamic>>(
      '/v1/rails/iso8583/echo',
      data: <String, Object?>{
        'stan': stan,
        'terminal_id': terminalId,
        if (amountPuls != null) 'amount_puls': amountPuls,
      },
    );
    return resp.data ?? const <String, dynamic>{};
  }
}

class _AuthIdempotencyAndRetryInterceptor extends Interceptor {
  _AuthIdempotencyAndRetryInterceptor({
    required Dio dio,
    required String? Function() tokenReader,
  })  : _dio = dio,
        _tokenReader = tokenReader;

  final Dio _dio;
  final String? Function() _tokenReader;
  static const Uuid _uuid = Uuid();
  static final Random _rng = Random.secure();

  String _mintTraceparent() {
    final traceHex = _uuid.v7().replaceAll('-', '');
    final spanHex = _uuid.v7().replaceAll('-', '').substring(16, 32);
    return '00-$traceHex-$spanHex-01';
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _tokenReader();
    if (token != null && token.isNotEmpty) {
      options.headers.putIfAbsent('Authorization', () => 'Bearer $token');
    }
    final tsSecs = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    options.headers.putIfAbsent('X-PBank-Timestamp', () => tsSecs.toString());
    options.headers.putIfAbsent('traceparent', _mintTraceparent);

    final method = options.method.toUpperCase();
    if (method == 'POST' || method == 'PUT' || method == 'PATCH') {
      options.headers.putIfAbsent('Idempotency-Key', () => _uuid.v7());
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final attempt = (err.requestOptions.extra['retry_attempt'] as int?) ?? 0;
    final method = err.requestOptions.method.toUpperCase();
    final isMutating = method == 'POST' || method == 'PUT' || method == 'PATCH' || method == 'DELETE';
    final hasIdempotencyKey =
        (err.requestOptions.headers['Idempotency-Key']?.toString().trim().isNotEmpty ?? false);

    // Never retry a mutating banking call without an explicit Idempotency-Key
    if (isMutating && !hasIdempotencyKey) {
      handler.next(err);
      return;
    }

    final isTransient = err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError;

    if (isTransient && attempt < 3) {
      final baseMs = 250 * (1 << attempt);
      final jitterMs = _rng.nextInt(180);
      await Future<void>.delayed(Duration(milliseconds: baseMs + jitterMs));
      err.requestOptions.extra['retry_attempt'] = attempt + 1;
      // Refresh anti-replay timestamp on retry (unless locked to a pre-computed device ECDSA signature)
      if (!err.requestOptions.headers.containsKey('X-PBank-Device-Sig')) {
        final refreshedTs = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
        err.requestOptions.headers['X-PBank-Timestamp'] = refreshedTs.toString();
      }
      try {
        final response = await _dio.fetch<Object?>(err.requestOptions);
        handler.resolve(response);
        return;
      } on DioException catch (retryErr) {
        handler.next(retryErr);
        return;
      }
    }
    handler.next(err);
  }
}
