import 'package:al_wahat_farm_flutter/core/connectivity/connectivity_service.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/sync/data/outbox_store.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/mutation_executor.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/pending_mutation.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/sync_engine.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _Recorder implements TreeRecordRepository {
  final calls = <String>[];

  @override
  Future<void> setHealth({
    required String treeId,
    required TreeHealthStatus health,
    DateTime? observedAt,
    String? opId,
  }) async =>
      calls.add('health $treeId ${health.wireValue} '
          '${observedAt?.toUtc().toIso8601String()} $opId');

  @override
  Future<void> setGrade({
    required String treeId,
    required TreeGrade grade,
    String? sessionId,
    DateTime? observedAt,
    String? opId,
  }) async =>
      calls.add('grade $treeId ${grade.wireValue} $sessionId '
          '${observedAt?.toUtc().toIso8601String()} $opId');

  @override
  Future<void> setOffshoots({
    required String treeId,
    required int count,
    DateTime? countedAt,
    String? opId,
  }) async =>
      calls.add('offshoots $treeId $count $opId');

  @override
  Future<TreeOffshootCount?> latestOffshoots(String treeId) async => null;

  @override
  Future<Map<String, TreeOffshootCount>> farmOffshoots(String farmId) async =>
      const <String, TreeOffshootCount>{};
}

class _NoExecutor implements MutationExecutor {
  @override
  Future<void> execute(PendingMutation mutation) async {}
}

/// TREES_AND_WALK_PLAN.md T5: grades and offshoot counts.
void main() {
  test('grades read and write their database values; unknown is null', () {
    for (final grade in TreeGrade.values) {
      expect(TreeGrade.fromJson(grade.wireValue), grade);
    }
    expect(TreeGrade.veryWeak.wireValue, 'very_weak');
    expect(TreeGrade.fromJson('legendary'), isNull);
    expect(TreeGrade.fromJson(null), isNull);
  });

  test('a tree record keeps its grade through the phone cache', () {
    final json = <String, Object?>{
      'id': 'tree',
      'farm_id': 'farm',
      'section_id': 'section',
      'tree_code': 'TREE-G-001',
      'health_status': 'healthy',
      'type': 'date_palm',
      'is_active': true,
      'created_at': '2026-10-01T00:00:00Z',
      'updated_at': '2026-10-01T00:00:00Z',
      'grade': 'good',
      'grade_set_at': '2026-10-21T08:00:00Z',
    };
    final record = FarmTreeRecord.fromJson(json);
    expect(record.grade, TreeGrade.good);
    final again = FarmTreeRecord.fromJson(record.toJson());
    expect(again.grade, TreeGrade.good);
    expect(again.gradeSetAt, DateTime.utc(2026, 10, 21, 8));
    final regraded =
        record.withGrade(TreeGrade.excellent, DateTime.utc(2026, 10, 22));
    expect(regraded.grade, TreeGrade.excellent);
    expect(regraded.treeCode, 'TREE-G-001');
    final edited = regraded.withHealth(TreeHealthStatus.stunted);
    expect(edited.healthStatus, TreeHealthStatus.stunted);
    expect(edited.grade, TreeGrade.excellent);
    expect(edited.gradeSetAt, DateTime.utc(2026, 10, 22));
    // Older app data without a grade still loads.
    expect(
      FarmTreeRecord.fromJson(Map.of(json)..remove('grade')).grade,
      isNull,
    );
  });

  test('the outbox kinds have stable wire names', () {
    expect(PendingMutationKind.setTreeGrade.wireValue, 'set_tree_grade');
    expect(PendingMutationKind.fromWire('set_tree_offshoots'),
        PendingMutationKind.setTreeOffshoots);
    expect(PendingMutationKind.fromWire('set_tree_health'),
        PendingMutationKind.setTreeHealth);
    expect(PendingMutationKind.setTreeHealth.wireValue, 'set_tree_health');
  });

  test('grades and counts save on the phone first, then sync in order',
      () async {
    final outbox = InMemoryOutboxStore();
    final connectivity = ConnectivityController(
      _OfflineConnectivity(),
    );
    await connectivity.start();
    final engine = SyncEngine(
      outbox: outbox,
      executor: _NoExecutor(),
      connectivity: connectivity,
    );
    final repository = OfflineTreeRecordRepository(
      inner: _Recorder(),
      outbox: outbox,
      syncEngine: engine,
      clock: () => DateTime.utc(2026, 10, 21, 9),
    );
    await repository.setGrade(
      treeId: 'tree',
      grade: TreeGrade.weak,
      sessionId: 'session',
    );
    await repository.setOffshoots(treeId: 'tree', count: 3);
    await repository.setHealth(
      treeId: 'tree',
      health: TreeHealthStatus.needsMonitoring,
    );
    final queued = await outbox.pending();
    expect(queued.map((m) => m.kind), <PendingMutationKind>[
      PendingMutationKind.setTreeGrade,
      PendingMutationKind.setTreeOffshoots,
      PendingMutationKind.setTreeHealth,
    ]);
    expect(queued.first.payload, <String, Object?>{
      'treeId': 'tree',
      'grade': 'weak',
      'sessionId': 'session',
      'observedAt': '2026-10-21T09:00:00.000Z',
    });

    // The executor sends them with their op ids.
    final server = _Recorder();
    final executor = TreeRecordMutationExecutor(server);
    for (final mutation in queued) {
      await executor.execute(mutation);
    }
    expect(server.calls, <String>[
      'grade tree weak session 2026-10-21T09:00:00.000Z ${queued[0].opId}',
      'offshoots tree 3 ${queued[1].opId}',
      'health tree needs_monitoring 2026-10-21T09:00:00.000Z '
          '${queued[2].opId}',
    ]);
    engine.dispose();
    connectivity.dispose();
  });
}

class _OfflineConnectivity implements ConnectivityService {
  @override
  Future<NetworkStatus> current() async => NetworkStatus.offline;

  @override
  Stream<NetworkStatus> get changes => const Stream<NetworkStatus>.empty();
}
