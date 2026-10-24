import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/offshoot_summary.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/offshoot_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _Offshoots implements TreeRecordRepository {
  _Offshoots(this.counts);

  Map<String, TreeOffshootCount>? counts;
  int loads = 0;

  @override
  Future<Map<String, TreeOffshootCount>> farmOffshoots(String farmId) async {
    loads++;
    final result = counts;
    if (result == null) throw StateError('offline');
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

const _stamp = '2026-08-29T00:00:00.000Z';

FarmHierarchy _hierarchy() {
  Map<String, Object?> section(String id, String code, int order) =>
      <String, Object?>{
        'id': id,
        'farm_id': 'farm',
        'code': code,
        'name': 'Section $code',
        'sort_order': order,
        'is_active': true,
        'created_at': _stamp,
        'updated_at': _stamp,
      };
  Map<String, Object?> tree(String id, String sectionId,
          {bool active = true}) =>
      <String, Object?>{
        'id': id,
        'farm_id': 'farm',
        'section_id': sectionId,
        'tree_code': id,
        'health_status': 'healthy',
        'type': 'medjool',
        'is_active': active,
        'created_at': _stamp,
        'updated_at': _stamp,
      };
  return FarmHierarchy(
    farmId: 'farm',
    sections: <FarmSection>[
      FarmSection.fromJson(section('b', 'B', 2)),
      FarmSection.fromJson(section('a', 'A', 1)),
      // No trees: left out.
      FarmSection.fromJson(section('e', 'E', 5)),
    ],
    zones: const <IrrigationZone>[],
    trees: <FarmTreeRecord>[
      FarmTreeRecord.fromJson(tree('a1', 'a')),
      FarmTreeRecord.fromJson(tree('a2', 'a')),
      FarmTreeRecord.fromJson(tree('a3', 'a')),
      FarmTreeRecord.fromJson(tree('b1', 'b')),
      FarmTreeRecord.fromJson(tree('b-gone', 'b', active: false)),
    ],
  );
}

TreeOffshootCount _count(int count, int day) =>
    TreeOffshootCount(count: count, countedAt: DateTime.utc(2026, 10, day));

/// OFFSHOOTS_DASHBOARD_PLAN.md: the owner's counts added up per section.
void main() {
  final counts = <String, TreeOffshootCount>{
    'a1': _count(3, 21),
    'a2': _count(0, 22),
    'b1': _count(5, 21),
    // An inactive tree's count doesn't count.
    'b-gone': _count(9, 23),
  };

  test('the farm: offshoots, trees counted, average, last count', () {
    final summary = OffshootSummary.of(counts, _hierarchy());
    expect(summary.offshoots, 8);
    expect(summary.treesCounted, 3);
    expect(summary.trees, 4);
    expect(summary.average, closeTo(8 / 3, 0.001));
    expect(summary.lastCountedAt, DateTime.utc(2026, 10, 22));
    expect(summary.sections.map((s) => s.code), <String>['A', 'B']);
    final a = summary.sections.first;
    expect((a.offshoots, a.treesCounted, a.trees), (3, 2, 3));
  });

  test('one section', () {
    final summary = OffshootSummary.of(counts, _hierarchy(), sectionId: 'b');
    expect((summary.offshoots, summary.treesCounted, summary.trees), (5, 1, 1));
    expect(summary.sections.single.code, 'B');
  });

  test('nothing counted', () {
    final summary = OffshootSummary.of(const {}, _hierarchy());
    expect(summary.treesCounted, 0);
    expect(summary.average, isNull);
    expect(summary.lastCountedAt, isNull);
  });

  test('the controller loads, keeps a copy, and opens from it offline',
      () async {
    final cache = InMemoryCacheStore();
    final online = OffshootController(
      repository: _Offshoots(counts),
      farmId: 'farm',
      cache: cache,
    );
    await online.load();
    expect(
        online.numbers, <String, int>{'a1': 3, 'a2': 0, 'b1': 5, 'b-gone': 9});
    // The same map until a count changes, so the map keeps its tiles.
    expect(identical(online.numbers, online.numbers), isTrue);
    online.dispose();

    final offline = OffshootController(
      repository: _Offshoots(null),
      farmId: 'farm',
      cache: cache,
    );
    await offline.load();
    expect(offline.error, isNotNull);
    expect(offline.hasLoaded, isTrue);
    expect(offline.counts['b1']!.count, 5);
    offline.dispose();
  });

  test('a count made on the phone shows at once; an older one never wins',
      () async {
    final controller = OffshootController(
      repository: _Offshoots(counts),
      farmId: 'farm',
    );
    await controller.load();
    final before = controller.numbers;
    controller.show('a3', 2, DateTime.utc(2026, 10, 24));
    expect(controller.numbers['a3'], 2);
    expect(identical(before, controller.numbers), isFalse);
    controller.show('a1', 7, DateTime.utc(2026, 10, 1));
    expect(controller.numbers['a1'], 3);
    controller.dispose();
  });
}
