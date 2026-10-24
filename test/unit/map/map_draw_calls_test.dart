import 'dart:math' as math;

import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/map_projection.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/projected_map.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:al_wahat_farm_flutter/features/planting_pits/domain/planting_pit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/projected_farm_map_fixture.dart';

/// Counts what a paint asks the canvas to draw.
class _CountingCanvas implements Canvas {
  final calls = <String, int>{};

  int get total => calls.values.fold(0, (sum, count) => sum + count);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName.toString().split('"')[1];
    calls[name] = (calls[name] ?? 0) + 1;
    return null;
  }
}

/// The whole farm map is replayed on every frame of a drag on the web
/// (CanvasKit keeps no cached image), so each drawing command costs on every
/// frame. On a budget phone (OPPO CPH2641, Snapdragon 662) the 5,000+
/// commands of 2026-10-23 dragged at 28 fps. Dots of one colour and size are
/// one command, dashes and grid lines one per paint.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProjectedFarmMap map;
  late List<ProjectedPlantingPit> pits;

  setUpAll(() async {
    map = await loadComposedFarmMap();
    // 1,876 planned pits, like the live farm.
    final now = DateTime.utc(2026, 10, 23);
    final random = math.Random(1);
    pits = <ProjectedPlantingPit>[
      for (var index = 0; index < 1876; index++)
        ProjectedPlantingPit(
          pit: PlantingPit(
            id: 'pit-$index',
            farmId: 'farm',
            sectionId: 'Q',
            pitCode: 'P-$index',
            status: index % 50 == 0
                ? PlantingPitStatus.dug
                : PlantingPitStatus.planned,
            createdByProfileId: 'owner',
            createdAt: now,
            updatedAt: now,
          ),
          sectionCode: 'Q',
          point: Offset(
            random.nextDouble() * MapProjection.canvasSize.width,
            random.nextDouble() * MapProjection.canvasSize.height,
          ),
        ),
    ];
  });

  _CountingCanvas paint({
    required double zoom,
    Map<String, FarmMapIssueMarker>? issues,
    String? selectedTreeId,
  }) {
    final canvas = _CountingCanvas();
    FarmMapPainter(
      map: map,
      sections: const <String>{},
      selectedTreeId: selectedTreeId,
      plantingPits: pits,
      selectedPlantingPitId: null,
      showTrees: true,
      showPlantingPits: true,
      showIrrigation: true,
      showUtilities: true,
      issueMarkers: issues,
      colorBy: issues == null ? MapColorBy.zone : MapColorBy.issues,
      zoom: zoom,
    ).paint(canvas, MapProjection.canvasSize);
    return canvas;
  }

  for (final zoom in <double>[1, 1.25 * 1.25 * 1.25 * 1.25]) {
    test('the whole map at zoom $zoom is a few hundred commands', () {
      final canvas = paint(
        zoom: zoom,
        selectedTreeId: map.trees.first.tree.id,
      );
      // ignore: avoid_print
      print('zoom $zoom: ${canvas.total} ${canvas.calls}');
      expect(map.trees.length, greaterThan(1500));
      expect(canvas.total, lessThan(700));
    });
  }

  test('close in, only the tree numbers are one per tree', () {
    // Trees 45 px apart on screen: numbers show.
    final zoom = 45 / FarmMapSizes.treeGapFor(map);
    expect(
        FarmMapSizes(zoom: zoom, treeGap: FarmMapSizes.treeGapFor(map))
            .showTreeNumbers,
        isTrue);
    final canvas = paint(zoom: zoom);
    // ignore: avoid_print
    print('numbers zoom $zoom: ${canvas.total} ${canvas.calls}');
    expect(canvas.calls['drawParagraph'], greaterThan(1500));
    expect(canvas.total - canvas.calls['drawParagraph']!, lessThan(700));
  });

  test('the issue layer stays a few hundred commands', () {
    final markers = <String, FarmMapIssueMarker>{
      for (final (index, tree) in map.trees.take(200).indexed)
        tree.tree.id: FarmMapIssueMarker(
          count: index % 3 + 1,
          severity: IssueSeverity.values[index % 4],
        ),
    };
    final canvas = paint(zoom: 1, issues: markers);
    // ignore: avoid_print
    print('issues: ${canvas.total} ${canvas.calls}');
    expect(canvas.total, lessThan(700));
  });
}
