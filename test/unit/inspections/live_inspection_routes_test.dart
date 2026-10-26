import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_route.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_route_planner.dart';
import 'package:flutter_test/flutter_test.dart';

/// Routes over the live tree positions of 2026-10-26 (after Sections A, C
/// and G were renumbered), see INSPECTION_ROUTE_FIX_PLAN.md.
void main() {
  final now = DateTime(2026, 10, 26);
  final trees = <FarmTreeRecord>[
    for (final tree in (jsonDecode(
      File('test/fixtures/live_trees_2026_10_26.json').readAsStringSync(),
    ) as List<Object?>)
        .cast<Map<String, Object?>>())
      FarmTreeRecord(
        id: tree['code']! as String,
        farmId: 'farm',
        sectionId: tree['section']! as String,
        treeCode: tree['code']! as String,
        healthStatus: TreeHealthStatus.healthy,
        type: 'palm',
        isActive: true,
        createdAt: now,
        updatedAt: now,
        rowNumber: tree['row']! as int,
        treeNumber: tree['number']! as int,
        latitude: (tree['lat']! as num).toDouble(),
        longitude: (tree['lng']! as num).toDouble(),
      ),
  ];

  InspectionRoute plan(String code) => const InspectionRoutePlanner().plan(
        section: FarmSection(
          id: code,
          farmId: 'farm',
          code: code,
          name: code,
          sortOrder: 1,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
        trees: trees,
      );

  List<String> numbers(InspectionRoute route, int station) => route
      .station(station)
      .map((item) => item.treeCode.split('-').last)
      .toList(growable: false);

  const sections = <String>['A', 'B', 'C', 'D', 'F', 'G'];

  test('every section is walked completely; A, B, F and G as before', () {
    expect(
      <String, String>{
        for (final code in sections)
          code: () {
            final route = plan(code);
            return '${route.treeCount}/${route.stationCount}/'
                '${route.items.last.treeCode}';
          }(),
      },
      <String, String>{
        'A': '298/153/TREE-A-294',
        'B': '330/176/TREE-B-309',
        'C': '185/107/TREE-C-277',
        'D': '303/161/TREE-D-299',
        'F': '351/192/TREE-F-337',
        'G': '72/36/TREE-G-385',
      },
    );
  });

  test('two trees share a station only when they stand level', () {
    for (final code in sections) {
      final route = plan(code);
      for (var station = 1; station <= route.stationCount; station++) {
        final items = route.station(station);
        if (items.length < 2) continue;
        expect(
          _meters(items.first, items.last),
          lessThan(12),
          reason: '$code station $station: ${numbers(route, station)}',
        );
      }
    }
  });

  test('each aisle starts at the end nearest to where the last one ended', () {
    for (final code in sections) {
      final route = plan(code);
      final aisles = route.items.map((item) => item.corridorIndex).toSet();
      for (final aisle in aisles.skip(1)) {
        final previous =
            route.items.lastWhere((item) => item.corridorIndex == aisle - 1);
        final walked =
            route.items.where((item) => item.corridorIndex == aisle).toList();
        expect(
          _meters(previous, walked.first),
          lessThanOrEqualTo(_meters(previous, walked.last) + 1),
          reason: '$code aisle $aisle',
        );
      }
    }
  });

  test('Section C: row 5 alone until row 6 begins; row 13 from 299 to 277', () {
    final route = plan('C');

    for (var station = 35; station <= 40; station++) {
      expect(numbers(route, station), hasLength(1));
    }
    expect(numbers(route, 35), <String>['099']);
    expect(numbers(route, 40), <String>['104']);
    expect(numbers(route, 41), <String>['105', '128']);
    expect(numbers(route, 51), <String>['115', '138']);

    expect(numbers(route, 84), <String>['266', '243']);
    expect(numbers(route, 85), <String>['299']);
    expect(numbers(route, 86), <String>['298']);
    expect(numbers(route, 107), <String>['277']);
  });

  test('Section D: row 14 is paired with the east end of row 13', () {
    final route = plan('D');

    expect(numbers(route, 139), <String>['277']);
    expect(numbers(route, 158).toSet(), <String>{'296', '300'});
    expect(numbers(route, 161).toSet(), <String>{'299', '303'});
  });
}

double _meters(InspectionRouteItem a, InspectionRouteItem b) {
  const metersPerDegree = 111320.0;
  final east = (a.longitude! - b.longitude!) *
      math.cos(a.latitude! * math.pi / 180) *
      metersPerDegree;
  final north = (a.latitude! - b.latitude!) * metersPerDegree;
  return math.sqrt(east * east + north * north);
}
