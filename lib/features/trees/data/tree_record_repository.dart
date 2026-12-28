import 'dart:async';
import 'dart:convert';

import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/core/logging/safe_log.dart';

import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/offshoot_summary.dart';
import 'package:al_wahat_farm_flutter/features/sync/data/outbox_store.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/mutation_executor.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/pending_mutation.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/sync_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

export 'package:al_wahat_farm_flutter/features/trees/domain/offshoot_summary.dart'
    show TreeOffshootCount, TreeOffshootEntry, TreeOffshootHistory;

/// A tree's grade and the owner's offshoot counts (TREES_AND_WALK_PLAN.md),
/// and its health set by hand (TREE_EDIT_PLAN.md).
abstract interface class TreeRecordRepository {
  /// Owner and engineers. [observedAt] is when it was chosen on the phone;
  /// the server ignores it when the tree changed after that.
  Future<void> setHealth({
    required String treeId,
    required TreeHealthStatus health,
    DateTime? observedAt,
    String? opId,
  });

  /// [sessionId] when graded during an inspection; [observedAt] is when it
  /// was chosen on the phone.
  Future<void> setGrade({
    required String treeId,
    required TreeGrade grade,
    String? sessionId,
    DateTime? observedAt,
    String? opId,
  });

  /// Owner only. [sessionId] when counted during an inspection.
  Future<void> setOffshoots({
    required String treeId,
    required int count,
    DateTime? countedAt,
    String? sessionId,
    String? opId,
  });

  /// Owner only; null when never counted.
  Future<TreeOffshootCount?> latestOffshoots(String treeId);

  /// Owner and observer owner: every count for the tree, newest first.
  Future<TreeOffshootHistory> offshootHistory(String treeId);

  /// Owner only: the latest count of every counted active tree, by tree id.
  Future<Map<String, TreeOffshootCount>> farmOffshoots(String farmId);
}

class SupabaseTreeRecordRepository implements TreeRecordRepository {
  const SupabaseTreeRecordRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<void> setHealth({
    required String treeId,
    required TreeHealthStatus health,
    DateTime? observedAt,
    String? opId,
  }) =>
      _guard(
          () => _client.rpc<void>('set_tree_health', params: <String, Object?>{
                'p_tree_id': treeId,
                'p_health': health.wireValue,
                'p_observed_at': observedAt?.toUtc().toIso8601String(),
                'p_op_id': opId,
              }));

  @override
  Future<void> setGrade({
    required String treeId,
    required TreeGrade grade,
    String? sessionId,
    DateTime? observedAt,
    String? opId,
  }) =>
      _guard(
          () => _client.rpc<void>('set_tree_grade', params: <String, Object?>{
                'p_tree_id': treeId,
                'p_grade': grade.wireValue,
                'p_session_id': sessionId,
                'p_observed_at': observedAt?.toUtc().toIso8601String(),
                'p_op_id': opId,
              }));

  @override
  Future<void> setOffshoots({
    required String treeId,
    required int count,
    DateTime? countedAt,
    String? sessionId,
    String? opId,
  }) =>
      _guard(() =>
          _client.rpc<void>('set_tree_offshoots', params: <String, Object?>{
            'p_tree_id': treeId,
            'p_count': count,
            'p_counted_at': countedAt?.toUtc().toIso8601String(),
            'p_op_id': opId,
            // Sent only when there is one, so a count from the Edit form
            // still saves against a database without the parameter.
            if (sessionId != null) 'p_session_id': sessionId,
          }));

  @override
  Future<TreeOffshootHistory> offshootHistory(String treeId) =>
      _guard(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'get_tree_offshoot_history',
          params: <String, Object?>{'p_tree_id': treeId},
        );
        return TreeOffshootHistory(<TreeOffshootEntry>[
          for (final row in rows.cast<Map<String, dynamic>>())
            TreeOffshootEntry.fromJson(row),
        ]);
      });

  @override
  Future<TreeOffshootCount?> latestOffshoots(String treeId) => _guard(() async {
        final rows = await _client
            .from('tree_offshoot_counts')
            .select('offshoot_count, counted_at')
            .eq('tree_id', treeId)
            .order('counted_at', ascending: false)
            .limit(1);
        return rows.isEmpty ? null : TreeOffshootCount.fromJson(rows.first);
      });

  @override
  Future<Map<String, TreeOffshootCount>> farmOffshoots(String farmId) =>
      _guard(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'get_tree_offshoots',
          params: <String, Object?>{'p_farm_id': farmId},
        );
        return <String, TreeOffshootCount>{
          for (final row in rows.cast<Map<String, dynamic>>())
            row['tree_id']! as String: TreeOffshootCount.fromJson(row),
        };
      });
}

Future<T> _guard<T>(Future<T> Function() operation) async {
  try {
    return await operation().timeout(const Duration(seconds: 15));
  } on TimeoutException catch (error) {
    throw OperationFailure(
      OperationFailureKind.offline,
      'The connection is too slow right now.',
      cause: error,
    );
  } on http.ClientException catch (error) {
    throw OperationFailure(
      OperationFailureKind.offline,
      'There is no connection right now.',
      cause: error,
    );
  } on PostgrestException catch (error) {
    throw switch (error.code) {
      '42501' => OperationFailure(
          OperationFailureKind.authorization, error.message,
          cause: error),
      '22023' => OperationFailure(
          OperationFailureKind.invalidInput, error.message,
          cause: error),
      'P0002' => OperationFailure(OperationFailureKind.notFound, error.message,
          cause: error),
      _ => OperationFailure(OperationFailureKind.unexpected,
          'The farm could not save this tree change.',
          cause: error),
    };
  }
}

/// Saves on the phone first and sends in the background, like the
/// inspection walk: a grade or count never waits for the internet.
class OfflineTreeRecordRepository implements TreeRecordRepository {
  OfflineTreeRecordRepository({
    required TreeRecordRepository inner,
    required OutboxStore outbox,
    required SyncEngine syncEngine,
    LocalCacheStore? cache,
    Uuid uuid = const Uuid(),
    DateTime Function()? clock,
  })  : _inner = inner,
        _outbox = outbox,
        _syncEngine = syncEngine,
        _cache = cache,
        _uuid = uuid,
        _clock = clock ?? DateTime.now;

  final TreeRecordRepository _inner;
  final OutboxStore _outbox;
  final SyncEngine _syncEngine;
  final LocalCacheStore? _cache;
  final Uuid _uuid;

  static const historyCachePrefix = '${privateCachePrefix}offshoot_history:';
  final DateTime Function() _clock;

  Future<void> _queue(PendingMutationKind kind, Map<String, Object?> payload,
      String? opId) async {
    await _outbox.enqueue(PendingMutation(
      opId: opId ?? _uuid.v4(),
      kind: kind,
      payload: payload,
      createdAt: _clock().millisecondsSinceEpoch,
    ));
    unawaited(_syncEngine.refresh());
    unawaited(_syncEngine.sync());
  }

  @override
  Future<void> setHealth({
    required String treeId,
    required TreeHealthStatus health,
    DateTime? observedAt,
    String? opId,
  }) =>
      _queue(
        PendingMutationKind.setTreeHealth,
        <String, Object?>{
          'treeId': treeId,
          'health': health.wireValue,
          'observedAt': (observedAt ?? _clock()).toUtc().toIso8601String(),
        },
        opId,
      );

  @override
  Future<void> setGrade({
    required String treeId,
    required TreeGrade grade,
    String? sessionId,
    DateTime? observedAt,
    String? opId,
  }) =>
      _queue(
        PendingMutationKind.setTreeGrade,
        <String, Object?>{
          'treeId': treeId,
          'grade': grade.wireValue,
          'sessionId': sessionId,
          'observedAt': (observedAt ?? _clock()).toUtc().toIso8601String(),
        },
        opId,
      );

  @override
  Future<void> setOffshoots({
    required String treeId,
    required int count,
    DateTime? countedAt,
    String? sessionId,
    String? opId,
  }) =>
      _queue(
        PendingMutationKind.setTreeOffshoots,
        <String, Object?>{
          'treeId': treeId,
          'count': count,
          'countedAt': (countedAt ?? _clock()).toUtc().toIso8601String(),
          if (sessionId != null) 'sessionId': sessionId,
        },
        opId,
      );

  @override
  Future<TreeOffshootCount?> latestOffshoots(String treeId) =>
      _inner.latestOffshoots(treeId);

  /// From the server, kept on the phone so it opens offline too.
  @override
  Future<TreeOffshootHistory> offshootHistory(String treeId) async {
    final cache = _cache;
    final key = '$historyCachePrefix$treeId';
    try {
      final history = await _inner.offshootHistory(treeId);
      if (cache != null) {
        try {
          await cache.write(
            key,
            jsonEncode(<Object?>[
              for (final entry in history.entries) entry.toJson(),
            ]),
          );
        } catch (_) {
          // Caching is best effort.
        }
      }
      return history;
    } catch (_) {
      final raw = cache == null ? null : await cache.read(key);
      if (raw == null) rethrow;
      try {
        return TreeOffshootHistory(<TreeOffshootEntry>[
          for (final item in jsonDecode(raw) as List<Object?>)
            TreeOffshootEntry.fromJson(Map<String, Object?>.from(item! as Map)),
        ]);
      } catch (error) {
        SafeLog.event(
          'offshoot_history_cache_dropped',
          data: <String, Object?>{'error': error.runtimeType},
        );
        await cache!.remove(key);
        rethrow;
      }
    }
  }

  @override
  Future<Map<String, TreeOffshootCount>> farmOffshoots(String farmId) =>
      _inner.farmOffshoots(farmId);
}

/// Sends queued grades, offshoot counts and health changes.
class TreeRecordMutationExecutor implements MutationExecutor {
  const TreeRecordMutationExecutor(this._repository);

  final TreeRecordRepository _repository;

  @override
  Future<void> execute(PendingMutation mutation) {
    final payload = mutation.payload;
    DateTime? at(String key) =>
        payload[key] == null ? null : DateTime.parse(payload[key]! as String);
    return switch (mutation.kind) {
      PendingMutationKind.setTreeGrade => _repository.setGrade(
          treeId: payload['treeId']! as String,
          grade: TreeGrade.fromJson(payload['grade']! as String)!,
          sessionId: payload['sessionId'] as String?,
          observedAt: at('observedAt'),
          opId: mutation.opId,
        ),
      PendingMutationKind.setTreeOffshoots => _repository.setOffshoots(
          treeId: payload['treeId']! as String,
          count: (payload['count']! as num).toInt(),
          countedAt: at('countedAt'),
          sessionId: payload['sessionId'] as String?,
          opId: mutation.opId,
        ),
      PendingMutationKind.setTreeHealth => _repository.setHealth(
          treeId: payload['treeId']! as String,
          health: TreeHealthStatus.fromJson(payload['health']! as String),
          observedAt: at('observedAt'),
          opId: mutation.opId,
        ),
      _ => throw StateError('Not a tree record mutation: ${mutation.kind}'),
    };
  }
}

/// Gives screens the app's [TreeRecordRepository].
class TreeRecordScope extends InheritedWidget {
  const TreeRecordScope({
    required this.repository,
    required super.child,
    super.key,
  });

  final TreeRecordRepository repository;

  static TreeRecordRepository? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TreeRecordScope>()?.repository;

  @override
  bool updateShouldNotify(TreeRecordScope oldWidget) =>
      oldWidget.repository != repository;
}
