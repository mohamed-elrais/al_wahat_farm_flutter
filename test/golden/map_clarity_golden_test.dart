import 'dart:math' as math;

import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/projected_map.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_screen.dart';
import 'package:al_wahat_farm_flutter/features/planting_pits/domain/planting_pit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/projected_farm_map_fixture.dart';

/// MAP_CLARITY_PLAN.md: the farm map at three zoom levels around section B,
/// with issues on some trees and planned pits beside the section. Markers
/// keep their size on screen, so zooming in opens space between trees.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProjectedFarmMap map;

  setUpAll(() async {
    await (FontLoader('Inter')
          ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf')))
        .load();
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    await (FontLoader('AwfIcons')
          ..addFont(rootBundle.load('assets/fonts/AwfIcons.ttf')))
        .load();
    map = await loadComposedFarmMap();
  });

  const view = Size(390, 640);

  Map<String, FarmMapIssueMarker> issues() {
    final trees = map.trees
        .where((tree) => tree.tree.section == 'B')
        .toList(growable: false)
      ..sort((a, b) => a.point.dy.compareTo(b.point.dy));
    final markers = <String, FarmMapIssueMarker>{};
    for (var index = 0; index < 40; index++) {
      final tree = trees[(index * 7) % trees.length];
      markers[tree.tree.id] = FarmMapIssueMarker(
        count: index % 5 == 0 ? 2 : 1,
        severity: IssueSeverity.values[index % IssueSeverity.values.length],
      );
    }
    return markers;
  }

  /// Planned pits in a block just east of section B, as on the live farm.
  List<ProjectedPlantingPit> pits() {
    final trees = map.trees.where((tree) => tree.tree.section == 'B');
    final right = trees.map((tree) => tree.point.dx).reduce(math.max);
    final top = trees.map((tree) => tree.point.dy).reduce(math.min);
    final gap = FarmMapSizes.treeGapFor(map);
    final now = DateTime.utc(2026, 10, 19);
    return <ProjectedPlantingPit>[
      for (var column = 1; column <= 5; column++)
        for (var row = 0; row < 14; row++)
          ProjectedPlantingPit(
            pit: PlantingPit(
              id: 'pit-$column-$row',
              farmId: 'farm',
              sectionId: 'B',
              pitCode: 'P-$column-$row',
              status: PlantingPitStatus.planned,
              createdByProfileId: 'owner',
              createdAt: now,
              updatedAt: now,
            ),
            sectionCode: 'B',
            point: Offset(right + column * gap, top + row * gap),
          ),
    ];
  }

  for (final (name, zoom) in <(String, double)>[
    ('farm', 0.45),
    ('section', 2.2),
    ('close', 7),
  ]) {
    testWidgets('map clarity: $name zoom', (tester) async {
      tester.view.physicalSize = view;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final section = map.sections.firstWhere((s) => s.section.id == 'B');
      final focus = zoom < 1
          ? Offset(view.width / 2 / zoom, view.height / 2 / zoom)
          : section.label;
      final matrix = Matrix4.identity()
        ..translate(
          view.width / 2 - focus.dx * zoom,
          view.height / 2 - focus.dy * zoom,
        )
        ..scale(zoom);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              minHeight: 0,
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: Transform(
                transform: matrix,
                child: CustomPaint(
                  size: const Size(820, 880),
                  painter: FarmMapPainter(
                    map: map,
                    sections: zoom < 1 ? const <String>{} : const <String>{'B'},
                    selectedTreeId: null,
                    plantingPits: pits(),
                    selectedPlantingPitId: null,
                    showTrees: true,
                    showPlantingPits: true,
                    showIrrigation: true,
                    showUtilities: true,
                    issueMarkers: issues(),
                    colorBy: MapColorBy.issues,
                    zoom: FarmMapSizes.step(zoom),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../goldens/map_clarity_${name}_390x640.png'),
      );
    });
  }

  testWidgets('map clarity: full screen controls on section B', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: Scaffold(
          body: FarmMapScreen(mapFuture: Future<ProjectedFarmMap>.value(map)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.fullscreen));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map-section-chip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map-section-B')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../goldens/map_clarity_fullscreen_390x844.png'),
    );
  });

  // COLOR_BY_AND_REVIEW_PLAN.md C3: the whole farm in each colour mode.
  for (final mode in <MapColorBy>[
    MapColorBy.isolationValve,
    MapColorBy.section,
    MapColorBy.health,
    MapColorBy.offshoots,
  ]) {
    testWidgets('map colour by ${mode.name}', (tester) async {
      tester.view.physicalSize = const Size(390, 420);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const zoom = 0.47;
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              minHeight: 0,
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: Transform(
                transform: Matrix4.identity()..scale(zoom),
                child: CustomPaint(
                  size: const Size(820, 880),
                  painter: FarmMapPainter(
                    map: map,
                    sections: const <String>{},
                    selectedTreeId: null,
                    plantingPits: const <ProjectedPlantingPit>[],
                    selectedPlantingPitId: null,
                    showTrees: true,
                    showPlantingPits: false,
                    showIrrigation: true,
                    showUtilities: true,
                    zoom: FarmMapSizes.step(zoom),
                    colorBy: mode,
                    now: DateTime.utc(2026, 10, 19),
                    // Every third tree counted: 0 to 5 offshoots.
                    offshoots: mode == MapColorBy.offshoots
                        ? <String, int>{
                            for (final (index, tree) in map.trees.indexed)
                              if (index % 3 == 0) tree.tree.id: index % 6,
                          }
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../goldens/map_color_by_${mode.name}_390x420.png'),
      );
    });
  }
}
