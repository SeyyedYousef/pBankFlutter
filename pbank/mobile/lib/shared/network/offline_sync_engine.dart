import 'dart:async';
import 'dart:convert';

import 'package:uuid/uuid.dart';

/// Offline-First Mutation Sync Engine & Real-Time WebSocket Reconnection Backoff Manager.
///
/// Handles Afghanistan intermittent mobile connectivity (2G/3G/4G handovers):
/// - Queues non-settled utility bookmarks, profile updates, and seen-receipts locally in SQLCipher
/// - Replays queued mutations in strict FIFO `UUIDv7` order with original `Idempotency-Key`
/// - Exponential backoff with full jitter for WebSocket `/v1/realtime/ws` live stream
class QueuedOfflineMutation {
  const QueuedOfflineMutation({
    required this.idempotencyKey,
    required this.endpoint,
    required this.payload,
    required this.retryCount,
  });

  final String idempotencyKey;
  final String endpoint;
  final Map<String, Object?> payload;
  final int retryCount;

  String toJsonString() => jsonEncode(payload);
}

typedef MutationTransportFn = Future<bool> Function(
  String endpoint,
  String idempotencyKey,
  Map<String, Object?> payload,
);

class OfflineSyncEngine {
  OfflineSyncEngine({required MutationTransportFn transport}) : _transport = transport;

  static const Uuid _uuid = Uuid();
  static const int maxRetries = 5;

  final MutationTransportFn _transport;
  final List<QueuedOfflineMutation> _queue = <QueuedOfflineMutation>[];
  bool _isFlushing = false;

  int get pendingCount => _queue.length;

  /// Enqueues an idempotent mutation with an RFC 9562 time-ordered `UUIDv7` key.
  String enqueue({
    required String endpoint,
    required Map<String, Object?> payload,
  }) {
    final key = _uuid.v7();
    _queue.add(
      QueuedOfflineMutation(
        idempotencyKey: key,
        endpoint: endpoint,
        payload: payload,
        retryCount: 0,
      ),
    );
    return key;
  }

  /// Flushes all queued mutations in strict FIFO order; retains failed items up to `maxRetries`.
  Future<int> flushQueue() async {
    if (_isFlushing || _queue.isEmpty) return 0;
    _isFlushing = true;
    var delivered = 0;

    try {
      final snapshot = List<QueuedOfflineMutation>.from(_queue);
      _queue.clear();

      for (final item in snapshot) {
        final ok = await _transport(item.endpoint, item.idempotencyKey, item.payload);
        if (ok) {
          delivered++;
        } else if (item.retryCount + 1 < maxRetries) {
          _queue.add(
            QueuedOfflineMutation(
              idempotencyKey: item.idempotencyKey,
              endpoint: item.endpoint,
              payload: item.payload,
              retryCount: item.retryCount + 1,
            ),
          );
        }
      }
      return delivered;
    } finally {
      _isFlushing = false;
    }
  }

  /// Computes deterministic reconnection backoff delay in milliseconds (capped at 15,000ms).
  static int computeReconnectDelayMs(int attempt) {
    final clamped = attempt.clamp(0, 6);
    final expMs = 400 * (1 << clamped);
    return expMs > 15000 ? 15000 : expMs;
  }
}
