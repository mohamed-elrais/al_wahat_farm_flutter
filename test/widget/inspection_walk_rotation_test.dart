import 'package:al_wahat_farm_flutter/features/farm/data/farm_hierarchy_repository.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_route_planner.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_walk.dart';
import 'package:al_wahat_farm_flutter/features/inspections/presentation/inspection_walk_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/farm_hierarchy_fixture.dart';

/// The walk map turns only when the direction changes. On 2026-10-21 a
/// turn re-derived on every rebuild (each GPS fix) restarted the animation
/// from rounding noise, the map never stopped redrawing and Safari on the
/// iPhone ran out of memory and reloaded the page every minute.
void main() {
  late InspectionWalk walk;

  setUpAll(() async {
    final snapshot = await DefaultFarmHierarchyRepository(
      CanonicalFarmHierarchyDataSource.load(),
      MemoryFarmHierarchyCache(),
    ).load(CanonicalFarmHierarchyDataSource.farmId);
    walk = InspectionWalk(const InspectionRoutePlanner()
        .plan(
          section: snapshot.hierarchy.sectionByCode('A')!,
          trees: snapshot.hierarchy.trees,
        )
        .items);
  });

  testWidgets('rebuilding with the same direction never restarts the turn',
      (tester) async {
    Widget map(double rotation) => MaterialApp(
          home: SizedBox(
            width: 360,
            height: 260,
            child: InspectionWalkMap(
              walk: walk,
              marks: const {},
              currentStation: 5,
              semanticsLabel: 'map',
              rotation: rotation,
              animateRotation: true,
              followStation: true,
            ),
          ),
        );

    // Angles that, unwrapped on every rebuild, used to wobble by rounding.
    const east = 2.6387274187851673;
    const west = -0.5028652348046259;
    for (final rotation in <double>[east, west, east, west, east, west]) {
      await tester.pumpWidget(map(rotation));
      await tester.pumpAndSettle();
    }
    // Twenty GPS-style rebuilds with the same direction: nothing animates.
    for (var index = 0; index < 20; index++) {
      await tester.pumpWidget(map(west));
      expect(tester.hasRunningAnimations, isFalse, reason: 'rebuild $index');
    }

    // A real U-turn still animates, then settles.
    await tester.pumpWidget(map(east));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
