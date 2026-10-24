// A login-free page with the farm map's painter and the whole farm (bundled
// map + test/fixtures/full_farm_hierarchy.json served next to it as
// fixture.json), to measure dragging on a phone:
//
//   flutter build web --release --web-renderer canvaskit \
//     -t tool/web_harness/map_drag.dart --no-web-resources-cdn \
//     -o /tmp/map_harness
//
// ?mode=picture  the map as the app draws it: its picture replayed on
//                every frame of a drag.
// ?mode=image    the same picture drawn once into an image, which a drag
//                only moves.
// ?mode=tiled    the app's TiledMapLayer (image tiles at the camera scale).
// ?mode=bench    how long tiles take to draw.
// &zoom=3        open closer in.
// &anim=zoom     pinch in and out by itself, 6 s after opening.
// Nothing is sent anywhere.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:al_wahat_farm_flutter/features/farm/data/farm_hierarchy_repository.dart';
import 'package:al_wahat_farm_flutter/features/map/data/map_asset_repository.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/farm_map_data.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/map_projection.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/projected_map.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/tree_reconciliation.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/tiled_map_layer.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final geometry = await const MapAssetRepository().load();
  final fixture = jsonDecode(
    (await http.get(Uri.base.resolve('fixture.json'))).body,
  )! as Map<String, Object?>;
  final hierarchy = (await DefaultFarmHierarchyRepository(
    _FixtureSource(fixture),
    MemoryFarmHierarchyCache(),
  ).load('fixture-farm'))
      .hierarchy;
  final map = ProjectedFarmMap(
      const FarmMapComposer().compose(geometry, hierarchy).data);
  final pits = <ProjectedPlantingPit>[
    for (final pit in hierarchy.plantingPits)
      if (pit.latitude != null &&
          pit.longitude != null &&
          hierarchy.sectionById(pit.sectionId) != null)
        ProjectedPlantingPit(
          pit: pit,
          sectionCode: hierarchy.sectionById(pit.sectionId)!.code,
          point: map.projection.project(
            GeoCoordinate(longitude: pit.longitude!, latitude: pit.latitude!),
          ),
        ),
  ];
  final painter = FarmMapPainter(
    map: map,
    sections: const <String>{},
    selectedTreeId: null,
    plantingPits: pits,
    selectedPlantingPitId: null,
    showTrees: true,
    showPlantingPits: true,
    showIrrigation: true,
    showUtilities: true,
  );
  final mode = Uri.base.queryParameters['mode'] ?? 'picture';
  if (mode == 'bench') {
    // How long a 512 px tile takes to draw, at the opening zoom and close in.
    final ratio =
        WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    final lines = <String>[];
    if (Uri.base.queryParameters.containsKey('warm')) {
      final watch = Stopwatch()..start();
      await warmTileDrawing();
      lines.add('warm-up ${watch.elapsedMilliseconds} ms');
    }
    for (final zoom in <double>[1, 2.44, 5.96]) {
      final scale = zoom * ratio;
      final tilePainter = FarmMapPainter(
        map: map,
        sections: const <String>{},
        selectedTreeId: null,
        plantingPits: pits,
        selectedPlantingPitId: null,
        showTrees: true,
        showPlantingPits: true,
        showIrrigation: true,
        showUtilities: true,
        zoom: zoom,
      );
      final tile = 512 / scale;
      final times = <int>[];
      for (var y = 300.0; y < 300 + tile * 2; y += tile) {
        for (var x = 300.0; x < 300 + tile * 2; x += tile) {
          final watch = Stopwatch()..start();
          final area = Rect.fromLTWH(x, y, tile, tile);
          final r = ui.PictureRecorder();
          final canvas = Canvas(r)
            ..scale(scale)
            ..translate(-x, -y)
            ..clipRect(area);
          tilePainter.paintArea(canvas, MapProjection.canvasSize, area);
          final image = await r.endRecording().toImage(514, 514);
          image.dispose();
          times.add(watch.elapsedMilliseconds);
        }
      }
      lines.add('zoom $zoom: tiles ${times.join('/')} ms');
    }
    // ignore: avoid_print
    print('[bench] ${lines.join(' | ')}');
    runApp(MaterialApp(home: Text(lines.join('\n'))));
    return;
  }
  ui.Image? image;
  if (mode == 'image') {
    // Drawn at the screen's pixel density, at the map's opening zoom.
    final ratio =
        WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;
    const size = MapProjection.canvasSize;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);
    painter.paint(canvas, size);
    image = await recorder.endRecording().toImage(
          (size.width * ratio).ceil(),
          (size.height * ratio).ceil(),
        );
  }
  // ?zoom=3 opens closer in; markers follow the app's zoom steps.
  final zoom = double.tryParse(Uri.base.queryParameters['zoom'] ?? '') ?? 1;
  final transformation = TransformationController(
    Matrix4.identity()
      ..translate(-200.0 * (zoom - 1), -300.0 * (zoom - 1))
      ..scale(zoom),
  );
  // Markers step with the zoom, like the app's map (_markerZoom).
  final look = ValueNotifier<double>(FarmMapSizes.step(zoom));
  transformation.addListener(() =>
      look.value = FarmMapSizes.step(transformation.value.getMaxScaleOnAxis()));
  FarmMapPainter painterAt(double look) => FarmMapPainter(
        map: map,
        sections: const <String>{},
        selectedTreeId: null,
        plantingPits: pits,
        selectedPlantingPitId: null,
        showTrees: true,
        showPlantingPits: true,
        showIrrigation: true,
        showUtilities: true,
        zoom: look,
      );
  // ?anim=zoom: 6 s after opening, pinch in and out (x1 -> x3 -> x1, twice)
  // around the middle of the screen for 6 s, like a hand would.
  final anim = Uri.base.queryParameters['anim'];
  if (anim == 'zoom' || anim == 'out') {
    Timer(const Duration(seconds: 6), () {
      final view =
          WidgetsBinding.instance.platformDispatcher.views.first.physicalSize /
              WidgetsBinding
                  .instance.platformDispatcher.views.first.devicePixelRatio;
      final center = Offset(view.width / 2, view.height / 2);
      final start = transformation.value.clone();
      final focus = MatrixUtils.transformPoint(Matrix4.inverted(start), center);
      final watch = Stopwatch()..start();
      Timer.periodic(const Duration(milliseconds: 16), (timer) {
        final t = watch.elapsedMilliseconds / 3000;
        if (t >= 2) {
          timer.cancel();
          return;
        }
        // 'out': x1 -> x0.4 -> x1, showing ground no tile covers yet.
        final wave = (1 - math.cos(2 * math.pi * t)) / 2;
        final scale =
            anim == 'out' ? zoom * (1 - 0.6 * wave) : zoom * (1 + 2 * wave);
        transformation.value = Matrix4.identity()
          ..translate(
              center.dx - focus.dx * scale, center.dy - focus.dy * scale)
          ..scale(scale);
      });
    });
  }
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) => InteractiveViewer(
          constrained: false,
          minScale: 0.3,
          maxScale: 8,
          transformationController: transformation,
          boundaryMargin: const EdgeInsets.all(220),
          child: RepaintBoundary(
            child: ValueListenableBuilder<double>(
              valueListenable: look,
              builder: (context, look, _) => switch (mode) {
                'image' => RawImage(
                    image: image,
                    width: MapProjection.canvasSize.width,
                    height: MapProjection.canvasSize.height,
                    fit: BoxFit.fill,
                  ),
                // The app's map layer.
                'tiled' => TiledMapLayer(
                    enabled: true,
                    painter: painterAt(look),
                    transformation: transformation,
                    viewport: constraints.biggest,
                  ),
                _ => CustomPaint(
                    size: MapProjection.canvasSize,
                    painter: painterAt(look),
                  ),
              },
            ),
          ),
        ),
      ),
    ),
  ));
}

/// The test fixture's rows, shaped like the database's.
class _FixtureSource
    implements FarmHierarchyDataSource, PlantingPitHierarchyDataSource {
  _FixtureSource(this.json);

  final Map<String, Object?> json;
  static const _at = '2026-08-29T00:00:00.000Z';

  List<Map<String, Object?>> _rows(String key) => (json[key]! as List<Object?>)
      .map((row) => Map<String, Object?>.from(row! as Map))
      .toList();

  @override
  Future<List<Map<String, Object?>>> fetchSections(String farmId) async => [
        for (final (index, row) in _rows('sections').indexed)
          <String, Object?>{
            'id': row['code'],
            'farm_id': farmId,
            'code': row['code'],
            'name': row['name'],
            'sort_order': index + 1,
            'area_m2': row['area'],
            'notes': null,
            'is_active': true,
            'created_at': _at,
            'updated_at': _at,
          },
      ];

  @override
  Future<List<Map<String, Object?>>> fetchZones(List<String> ids) async => [
        for (final row in _rows('zones'))
          <String, Object?>{
            'id': row['id'],
            'section_id': row['section'],
            'code': row['code'],
            'name': row['name'],
            'valve_code': row['code'],
            'notes': null,
            'is_active': true,
            'created_at': _at,
            'updated_at': _at,
          },
      ];

  @override
  Future<List<Map<String, Object?>>> fetchTrees(String farmId) async => [
        for (final row in _rows('trees'))
          <String, Object?>{
            'id': row['id'],
            'farm_id': farmId,
            'section_id': row['section'],
            'irrigation_zone_id': row['zone'],
            'tree_code': row['code'],
            'row_number': row['row'],
            'tree_number': row['number'],
            'planted_on': null,
            'latitude': row['lat'],
            'longitude': row['lng'],
            'health_status': 'healthy',
            'type': 'date_palm',
            'notes': null,
            'is_active': true,
            'created_at': _at,
            'updated_at': _at,
          },
      ];

  @override
  Future<List<Map<String, Object?>>> fetchPlantingPits(String farmId) async => [
        for (final row in _rows('plantingPits'))
          <String, Object?>{
            'id': row['id'],
            'farm_id': farmId,
            'section_id': row['section'],
            'irrigation_zone_id': row['zone'],
            'pit_code': row['code'],
            'row_number': row['row'],
            'pit_number': row['number'],
            'latitude': row['lat'],
            'longitude': row['lng'],
            'planned_for': null,
            'status': 'planned',
            'marked_at': null,
            'dug_at': null,
            'prepared_at': null,
            'completed_at': null,
            'cancelled_at': null,
            'notes': null,
            'created_by_profile_id': 'fixture',
            'created_at': _at,
            'updated_at': _at,
          },
      ];
}
