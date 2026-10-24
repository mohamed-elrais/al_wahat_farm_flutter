import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:al_wahat_farm_flutter/features/map/domain/projected_map.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/tiled_map_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/projected_farm_map_fixture.dart';

/// The web map draws from cached image tiles (TiledMapLayer); what it shows
/// must match the map drawn live.
void main() {
  late ProjectedFarmMap map;

  setUpAll(() async {
    map = await loadComposedFarmMap();
  });

  const viewport = Size(390, 640);

  FarmMapPainter painter({double zoom = 1, String? selectedTreeId}) =>
      FarmMapPainter(
        map: map,
        sections: const <String>{},
        selectedTreeId: selectedTreeId,
        plantingPits: const <ProjectedPlantingPit>[],
        selectedPlantingPitId: null,
        showTrees: true,
        showPlantingPits: false,
        showIrrigation: true,
        showUtilities: true,
        zoom: zoom,
      );

  Future<Uint8List> capture(
    WidgetTester tester, {
    required bool tiled,
    required FarmMapPainter mapPainter,
    required Matrix4 camera,
  }) async {
    final transformation = TransformationController(camera);
    addTearDown(transformation.dispose);
    final boundary = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: boundary,
        child: SizedBox.fromSize(
          size: viewport,
          child: InteractiveViewer(
            constrained: false,
            minScale: 0.1,
            maxScale: 8,
            transformationController: transformation,
            child: TiledMapLayer(
              enabled: tiled,
              painter: mapPainter,
              transformation: transformation,
              viewport: viewport,
            ),
          ),
        ),
      ),
    ));
    // Tiles are drawn one per frame, off the test clock.
    for (var frame = 0; frame < 40; frame++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    return (await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage();
      const dump = String.fromEnvironment('DUMP_TILES');
      if (dump.isNotEmpty) {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dump/${tiled ? 'tiled' : 'live'}.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
      }
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return bytes!.buffer.asUint8List();
    }))!;
  }

  /// Share of pixels that differ by more than [tolerance] in any channel.
  double differing(Uint8List a, Uint8List b, {int tolerance = 32}) {
    var count = 0;
    for (var i = 0; i < a.length; i += 4) {
      for (var c = 0; c < 3; c++) {
        if ((a[i + c] - b[i + c]).abs() > tolerance) {
          count++;
          break;
        }
      }
    }
    return count / (a.length / 4);
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('the tiled map matches the live map at the opening view',
      (tester) async {
    phone(tester);
    final camera = Matrix4.identity();
    final live = await capture(tester,
        tiled: false, mapPainter: painter(), camera: camera);
    final tiled = await capture(tester,
        tiled: true, mapPainter: painter(), camera: camera);
    expect(differing(live, tiled), lessThan(0.002));
  });

  testWidgets('zoomed in and moved, with a selected tree, it still matches',
      (tester) async {
    phone(tester);
    final tree = map.trees[map.trees.length ~/ 2];
    const zoom = 1.25 * 1.25 * 1.25 * 1.25;
    final camera = Matrix4.identity()
      // On whole pixels: off them, tiles are snapped onto pixels (by under
      // half a pixel), which the live drawing isn't.
      ..translate(
        (viewport.width / 2 - tree.point.dx * zoom).roundToDouble(),
        (viewport.height / 2 - tree.point.dy * zoom).roundToDouble(),
      )
      ..scale(zoom);
    final mapPainter = painter(zoom: zoom, selectedTreeId: tree.tree.id);
    final live = await capture(tester,
        tiled: false, mapPainter: mapPainter, camera: camera);
    final tiled = await capture(tester,
        tiled: true, mapPainter: mapPainter, camera: camera);
    expect(differing(live, tiled), lessThan(0.002));
  });

  testWidgets('between zoom steps the tiles are as sharp as the live map',
      (tester) async {
    phone(tester);
    // A pinch rested at 1.7: markers are sized for the 1.5625 step, the
    // camera shows 1.7.
    const scale = 1.7;
    final camera = Matrix4.identity()
      ..translate(-200.0, -260.0)
      ..scale(scale);
    final mapPainter = painter(zoom: FarmMapSizes.step(scale));
    expect(mapPainter.zoom, isNot(scale));
    final live = await capture(tester,
        tiled: false, mapPainter: mapPainter, camera: camera);
    final tiled = await capture(tester,
        tiled: true, mapPainter: mapPainter, camera: camera);
    expect(differing(live, tiled), lessThan(0.002));
  });

  testWidgets('a change to the drawing redraws the tiles', (tester) async {
    phone(tester);
    final camera = Matrix4.identity();
    final tree = map.trees.first;
    // Tiles drawn without a selection, then the selection changes.
    await capture(tester, tiled: true, mapPainter: painter(), camera: camera);
    final selected = painter(selectedTreeId: tree.tree.id);
    final tiled = await capture(tester,
        tiled: true, mapPainter: selected, camera: camera);
    final live = await capture(tester,
        tiled: false, mapPainter: selected, camera: camera);
    expect(differing(live, tiled), lessThan(0.002));
  });

  testWidgets('off the web it draws live, like before', (tester) async {
    phone(tester);
    final transformation = TransformationController();
    addTearDown(transformation.dispose);
    final mapPainter = painter();
    await tester.pumpWidget(TiledMapLayer(
      painter: mapPainter,
      transformation: transformation,
      viewport: viewport,
    ));
    final paint = tester.widget<CustomPaint>(find.byType(CustomPaint));
    expect(paint.painter, same(mapPainter));
  });
}
