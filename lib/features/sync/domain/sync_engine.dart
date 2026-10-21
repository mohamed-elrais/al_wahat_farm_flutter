import 'package:al_wahat_farm_flutter/core/diagnostics/diag.dart';
import 'dart:async';

import 'package:al_wahat_farm_flutter/core/connectivity/connectivity_service.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/logging/safe_log.dart';
import 'package:al_wahat_farm_flutter/features/sync/data/outbox_store.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/mutation_executor.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/pending_mutation.dart';
import 'package:flutter/foundation.dart';

enum SyncOutcome { offline, alreadyRunning, drained, hadFailures, deferred }

/// Drains the [OutboxStore] in FIFO order when online. Each op runs through the
/// [MutationExecutor]:
/// - success  → removed from the queue.
/// - transient failure (offline / unexpected) → attempt counted; draining stops
///   so ordering is preserved and it retries on the next trigger. After
///   [maxAttempts] it becomes a terminal failure.
/// - terminal failure (authorization / invalid input / conflict / not found) →
///   marked failed and surfaced; draining continues with the next op.
///
/// A single sync runs at a time. Sync is triggered on connectivity regained,
/// after an enqueue while online, and manually.
class SyncEngine extends ChangeNotifier {
  SyncEngine({
    required OutboxStore outbox,
    required MutationExecutor executor,
    required ConnectivityController connectivity,
    this.maxAttempts = 5,
    this.retryDelay,
  })  : _outbox = outbox,
        _executor = executor,
        _connectivity = connectivity;

  final OutboxStore _outbox;
  final MutationExecutor _executor;
  final ConnectivityController _connectivity;
  final int maxAttempts;

  /// When set, a sync that stopped on a connection problem tries again
  /// after this long, instead of waiting for the next save or reconnect
  /// (INSPECTION_SPEED_PLAN.md). Null in tests.
  final Duration? retryDelay;
  Timer? _retryTimer;

  /// A sync was asked for while one was running: run again when it ends,
  /// so a save made meanwhile goes out too.
  bool _again = false;

  bool _running = false;
  bool _started = false;
  int _pendingCount = 0;
  int _failedCount = 0;
  int? _lastSyncedAtMillis;

  bool get isSyncing => _running;
  int get pendingCount => _pendingCount;
  int get failedCount => _failedCount;

  /// Epoch millis of the last fully-drained sync, or null if never.
  int? get lastSyncedAtMillis => _lastSyncedAtMillis;

  /// Re-reads the queue sizes and notifies listeners (used after an enqueue so
  /// badges update immediately, even while offline).
  Future<void> refresh() async {
    Diag.hit('sync.refresh');
    _pendingCount = await _outbox.pendingCount();
    _failedCount = await _outbox.failedCount();
    notifyListeners();
  }

  /// Begin reacting to connectivity: sync whenever the device comes back online.
  void start() {
    if (_started) return;
    _started = true;
    _connectivity.addListener(_onConnectivityChanged);
    unawaited(sync());
  }

  void _onConnectivityChanged() {
    if (_connectivity.isOnline) unawaited(sync());
  }

  Future<SyncOutcome> sync() async {
    Diag.hit('sync.call');
    if (_running) {
      _again = true;
      unawaited(refresh());
      return SyncOutcome.alreadyRunning;
    }
    _retryTimer?.cancel();
    _retryTimer = null;
    if (_connectivity.isOffline) {
      await refresh();
      return SyncOutcome.offline;
    }
    _running = true;
    Diag.hit('sync.run');
    notifyListeners();
    var hadFailures = false;
    var deferred = false;
    try {
      final pending = await _outbox.pending();
      for (final op in pending) {
        try {
          await _executor.execute(op);
          await _outbox.markDone(op.opId);
        } on OperationFailure catch (error) {
          if (_isTerminal(error.kind)) {
            await _outbox.markFailed(op.opId, error: error.message);
            hadFailures = true;
          } else if (error.kind == OperationFailureKind.offline) {
            // No connection isn't the operation's fault: it never runs out
            // of attempts for it, it just waits.
            await _outbox.recordAttempt(
              op.opId,
              attempts: op.attempts,
              error: error.message,
            );
            deferred = true;
            break;
          } else if (op.attempts + 1 >= maxAttempts) {
            await _outbox.markFailed(op.opId, error: error.message);
            hadFailures = true;
          } else {
            await _outbox.recordAttempt(
              op.opId,
              attempts: op.attempts + 1,
              error: error.message,
            );
            deferred = true;
            break; // preserve order; retry on the next trigger
          }
        } catch (error) {
          // Unknown errors are treated as transient/retryable.
          if (op.attempts + 1 >= maxAttempts) {
            await _outbox.markFailed(op.opId, error: '$error');
            hadFailures = true;
          } else {
            await _outbox.recordAttempt(
              op.opId,
              attempts: op.attempts + 1,
              error: '$error',
            );
            deferred = true;
            break;
          }
        }
      }
    } catch (error) {
      SafeLog.event('sync_drain_error',
          data: <String, Object?>{'error': error.runtimeType});
    } finally {
      _running = false;
      _lastSyncedAtMillis = DateTime.now().millisecondsSinceEpoch;
      _pendingCount = await _outbox.pendingCount();
      _failedCount = await _outbox.failedCount();
      notifyListeners();
    }
    if (deferred) {
      _again = false;
      final delay = retryDelay;
      if (delay != null) {
        _retryTimer?.cancel();
        _retryTimer = Timer(delay, () => unawaited(sync()));
      }
      return SyncOutcome.deferred;
    }
    if (_again) {
      _again = false;
      return sync();
    }
    if (hadFailures) return SyncOutcome.hadFailures;
    return SyncOutcome.drained;
  }

  /// The operations that failed terminally (or exhausted retries), for the
  /// failed-ops review screen.
  Future<List<PendingMutation>> failedOps() => _outbox.failed();

  /// Requeue failed operations and try again.
  Future<SyncOutcome> retryFailed() async {
    await _outbox.retryFailed();
    notifyListeners();
    return sync();
  }

  /// Requeue a single failed operation and try again.
  Future<SyncOutcome> retryOne(String opId) async {
    await _outbox.retryOne(opId);
    notifyListeners();
    return sync();
  }

  /// Permanently drop a single queued operation the user chose not to keep.
  /// (Any side effects that belong to it — a pending photo blob, a provisional
  /// list row — are cleaned up by the caller before this.)
  Future<void> discard(String opId) async {
    await _outbox.discard(opId);
    await refresh();
  }

  static bool _isTerminal(OperationFailureKind kind) => switch (kind) {
        OperationFailureKind.authorization ||
        OperationFailureKind.invalidInput ||
        OperationFailureKind.conflict ||
        OperationFailureKind.notFound =>
          true,
        OperationFailureKind.offline ||
        OperationFailureKind.unexpected =>
          false,
      };

  @override
  void dispose() {
    _retryTimer?.cancel();
    if (_started) _connectivity.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
