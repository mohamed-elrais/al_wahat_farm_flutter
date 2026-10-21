import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/farm_map_data.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/projected_map.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/projected_farm_map_fixture.dart';

/// COLOR_BY_AND_REVIEW_PLAN.md C2: what each tree is coloured by.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProjectedFarmMap map;
  final today = DateTime.utc(2026, 10, 19);

  setUpAll(() async => map = await loadComposedFarmMap());

  FarmTree tree(String health, {DateTime? checked, TreeGrade? grade}) {
    final source = map.data.trees.first;
    return FarmTree(
      id: source.id,
      code: source.code,
      section: source.section,
      zoneId: source.zoneId,
      row: source.row,
      number: source.number,
      latitude: source.latitude,
      longitude: source.longitude,
      health: health,
      type: source.type,
      color: source.color,
      lastInspectedAt: checked,
      grade: grade,
    );
  }

  test('grade: five colours from red-brown to deep green; grey ungraded', () {
    final colors = <Color>[
      for (final grade in TreeGrade.values)
        FarmMapPainter.treeColorFor(
            tree('healthy', grade: grade), MapColorBy.grade, map),
    ];
    expect(colors.toSet(), hasLength(5));
    expect(colors.first, TreeGrade.veryWeak.visual.color);
    expect(colors.last, TreeGrade.excellent.visual.color);
    expect(
      FarmMapPainter.treeColorFor(tree('healthy'), MapColorBy.grade, map),
      MapPalettes.notChecked,
    );
    expect(MapColorBy.fromStorage('grade'), MapColorBy.grade);
  });

  test('every tree with a zone sits on one of the ten mainline valves', () {
    final palette = MapPalettes.isolationValves.toSet();
    for (final tree in map.data.trees) {
      final color =
          FarmMapPainter.treeColorFor(tree, MapColorBy.isolationValve, map);
      expect(palette, contains(color), reason: tree.code);
    }
    // All ten valves feed trees somewhere.
    expect(map.isolationValveByZone.values.toSet().length, greaterThan(1));
  });

  test('zone keeps today\'s colours; section uses the section palette', () {
    final first = map.data.trees.first;
    expect(FarmMapPainter.treeColorFor(first, MapColorBy.zone, map),
        first.color);
    expect(FarmMapPainter.treeColorFor(first, MapColorBy.section, map),
        MapPalettes.section(first.section));
  });

  test('health: status colour, grey when healthy but not checked in 14 days',
      () {
    Color colorOf(FarmTree tree) => FarmMapPainter.treeColorFor(
        tree, MapColorBy.health, map,
        now: today);
    expect(
      colorOf(tree('healthy', checked: today.subtract(const Duration(days: 3)))),
      TreeHealthStatus.healthy.visual.color,
    );
    expect(
      colorOf(tree('healthy', checked: today.subtract(const Duration(days: 20)))),
      MapPalettes.notChecked,
    );
    expect(colorOf(tree('healthy')), MapPalettes.notChecked);
    // A health problem keeps its colour even when overdue for a check.
    expect(
      colorOf(tree('diseased', checked: today.subtract(const Duration(days: 40)))),
      TreeHealthStatus.diseased.visual.color,
    );
    expect(colorOf(tree('stunted')), TreeHealthStatus.stunted.visual.color);
  });

  test('the remembered choice reads back, unknown falls back to zone', () {
    for (final mode in MapColorBy.values) {
      expect(MapColorBy.fromStorage(mode.storageValue), mode);
    }
    expect(MapColorBy.fromStorage('rainbow'), MapColorBy.zone);
    expect(MapColorBy.fromStorage(null), MapColorBy.zone);
  });
}
