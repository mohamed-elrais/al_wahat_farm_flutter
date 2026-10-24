import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/farm_map_data.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/map_projection.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/projected_map.dart';
import 'package:al_wahat_farm_flutter/features/planting_pits/domain/planting_pit.dart';
import 'package:al_wahat_farm_flutter/core/widgets/label_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// What the farm map colours trees by (COLOR_BY_AND_REVIEW_PLAN.md A).
enum MapColorBy {
  zone,
  isolationValve,
  section,
  health,

  /// How well trees are growing (TREES_AND_WALK_PLAN.md).
  grade,

  /// Trees with an active issue in its severity colour, the rest grey
  /// (MAP_FILTERS_PLAN.md).
  issues,

  /// The owner's offshoot counts (OFFSHOOTS_DASHBOARD_PLAN.md); offered to
  /// the owner only.
  offshoots;

  String get storageValue => name;

  static MapColorBy fromStorage(String? value) =>
      MapColorBy.values.where((mode) => mode.name == value).firstOrNull ??
      MapColorBy.zone;
}

class FarmMapPainter extends CustomPainter {
  const FarmMapPainter({
    required this.map,
    this.sections = const <String>{},
    required this.selectedTreeId,
    required this.plantingPits,
    required this.selectedPlantingPitId,
    required this.showTrees,
    required this.showPlantingPits,
    required this.showIrrigation,
    required this.showUtilities,
    this.showValves = true,
    this.showFlushValves = false,
    this.showWaterSupply = false,
    this.selectedValveId,
    this.highlightZoneUuids,
    this.highlightSubmains,
    this.highlightLine,
    this.issueMarkers,
    this.issueSemanticLabels,
    this.issueSemanticsTextDirection = TextDirection.ltr,
    this.matchingTreeIds,
    this.hideUnmatched = false,
    this.offshoots,
    this.zoom = 1,
    this.colorBy = MapColorBy.zone,
    this.now,
  });

  final ProjectedFarmMap map;

  /// The chosen sections; the others recede and their trees and pits go.
  /// Empty: the whole farm.
  final Set<String> sections;
  final String? selectedTreeId;
  final List<ProjectedPlantingPit> plantingPits;
  final String? selectedPlantingPitId;
  final bool showTrees;
  final bool showPlantingPits;
  final bool showIrrigation;
  final bool showUtilities;
  final bool showValves;
  final bool showFlushValves;
  final bool showWaterSupply;

  /// Asset id of the tapped valve (haloed). When [highlightZoneUuids] is set,
  /// the zones' branch lines and trees keep full color while everything else
  /// recedes — a single zone for a zone control valve, every zone of the fed
  /// submain for a mainline isolation valve. [highlightSubmains] keeps that
  /// submain's risers and flush valves lit; [highlightLine] is the pipe fed
  /// through the selected valve, drawn emphasized.
  final String? selectedValveId;
  final Set<String>? highlightZoneUuids;
  final Set<String>? highlightSubmains;
  final List<Offset>? highlightLine;
  final Map<String, FarmMapIssueMarker>? issueMarkers;
  final Map<String, String>? issueSemanticLabels;
  final TextDirection issueSemanticsTextDirection;

  /// The trees the map's filter keeps (null: all). The others are faded,
  /// or left out with [hideUnmatched].
  final Set<String>? matchingTreeIds;
  final bool hideUnmatched;

  /// The owner's latest offshoot count by tree id, for [MapColorBy.offshoots].
  final Map<String, int>? offshoots;

  /// Screen pixels per canvas unit, in steps (see [FarmMapSizes.step]).
  final double zoom;

  final MapColorBy colorBy;

  /// Today, for "not checked in 14 days" in health colours.
  final DateTime? now;

  /// A healthy tree with no inspection this long ago is "not checked".
  static const checkWindow = Duration(days: 14);

  /// The colour of [tree] when the map is coloured by [colorBy].
  static Color treeColorFor(
    FarmTree tree,
    MapColorBy colorBy,
    ProjectedFarmMap map, {
    DateTime? now,
    Map<String, int>? offshoots,
  }) {
    switch (colorBy) {
      case MapColorBy.zone:
        return tree.color;
      case MapColorBy.isolationValve:
        final valve = map.isolationValveByZone[tree.zoneId];
        return (valve == null ? null : MapPalettes.isolationValve(valve)) ??
            MapPalettes.unknown;
      case MapColorBy.section:
        return MapPalettes.section(tree.section);
      case MapColorBy.health:
        final status = TreeHealthStatus.fromJson(tree.health);
        if (status == TreeHealthStatus.healthy) {
          final checked = tree.lastInspectedAt;
          final today = now ?? DateTime.now();
          if (checked == null || today.difference(checked) > checkWindow) {
            return MapPalettes.notChecked;
          }
        }
        return status.visual.color;
      case MapColorBy.grade:
        return tree.grade?.visual.color ?? MapPalettes.notChecked;
      case MapColorBy.issues:
        // Trees with an issue take its severity colour from issueMarkers.
        return MapPalettes.notChecked;
      case MapColorBy.offshoots:
        return MapPalettes.offshoots(offshoots?[tree.id]);
    }
  }

  /// Labels reused between paints: see [LabelCache] for why.
  static final labels = LabelCache(capacity: 2500);

  FarmMapSizes get _sizes =>
      FarmMapSizes(zoom: zoom, treeGap: FarmMapSizes.treeGapFor(map));

  @override
  void paint(Canvas canvas, Size size) => paintArea(canvas, size, null);

  /// Draws only what falls in [area] (map units), or everything when null:
  /// one tile of the web map's cache (TiledMapLayer) then costs what it
  /// shows, not the whole farm. Dots, valves and dashes outside are left
  /// out; the few large shapes are clipped by the caller.
  void paintArea(Canvas canvas, Size size, Rect? area) {
    // Room for rings, halos and the numbers under trees.
    final cull = area?.inflate(_sizes.px(48));
    _drawGround(canvas, size);
    _drawLayout(canvas);
    _drawSections(canvas);
    if (showIrrigation) _drawIrrigation(canvas, cull);
    if (showWaterSupply) _drawWaterSupply(canvas, cull);
    if (showUtilities) _drawUtilities(canvas);
    _drawHighlightLine(canvas);
    if (showFlushValves) _drawFlushValves(canvas, cull);
    if (showTrees) _drawTrees(canvas, cull);
    if (showPlantingPits) _drawPlantingPits(canvas, cull);
    if (showValves) _drawValves(canvas, cull);
    // On top, so they stay readable over planted sections; they hide once
    // zoomed in close.
    _drawLabels(canvas);
  }

  /// The pipe fed through the selected valve, emphasized above the base
  /// network (drawn regardless of layer toggles so the selection always
  /// explains itself).
  void _drawHighlightLine(Canvas canvas) {
    final line = highlightLine;
    if (line == null || line.length < 2) return;
    canvas.drawPoints(
      PointMode.polygon,
      line,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = _sizes.stroke(5.4, 7),
    );
    canvas.drawPoints(
      PointMode.polygon,
      line,
      Paint()
        ..color = AppColors.waterMain
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = _sizes.stroke(3.2, 4.5),
    );
  }

  void _drawGround(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.sand);
    final grid = Paint()
      ..color = const Color(0x29BDA77C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = _sizes.stroke(1, 1);
    final lines = <double>[
      for (double x = 0; x < size.width; x += 18) ...<double>[
        x, 0, x, size.height, //
      ],
      for (double y = 0; y < size.height; y += 18) ...<double>[
        0, y, size.width, y, //
      ],
    ];
    canvas.drawRawPoints(PointMode.lines, Float32List.fromList(lines), grid);
  }

  void _drawLayout(Canvas canvas) {
    for (final shape in map.layout) {
      final boundary = shape.name == 'Farm Boundary';
      final road = shape.name.contains('Road');
      canvas.drawPath(
        shape.path,
        Paint()
          ..color = boundary
              ? const Color(0x59EEE0BE)
              : road
                  ? AppColors.road
                  : const Color(0xFFD7C49D)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        shape.path,
        Paint()
          ..color = boundary
              ? const Color(0xFF705E3F)
              : road
                  ? const Color(0xFF96815A)
                  : const Color(0xFFA9946E)
          ..style = PaintingStyle.stroke
          ..strokeWidth =
              boundary ? _sizes.stroke(2.2, 3) : _sizes.stroke(1, 1.5),
      );
    }
  }

  void _drawSections(Canvas canvas) {
    for (final section in map.sections) {
      final dim = _dimmed(section.section.id);
      final fill = section.section.planted
          ? const Color(0x99DDE2BB)
          : const Color(0xA3F5EBD0);
      canvas.drawPath(
        section.path,
        Paint()..color = dim ? fill.withOpacity(0.17) : fill,
      );
      canvas.drawPath(
        section.path,
        Paint()
          ..color = (section.section.planted
                  ? const Color(0xFF5E734C)
                  : const Color(0xFF7E745E))
              .withOpacity(dim ? 0.25 : 1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _sizes.stroke(1.4, 2),
      );
    }
  }

  /// Whether [point] is drawn when only [cull] is wanted.
  static bool _wanted(Rect? cull, Offset point) =>
      cull == null || cull.contains(point);

  /// Whether the line through [points] may cross [cull].
  static bool _overlaps(Rect cull, List<Offset> points) {
    if (points.isEmpty) return false;
    var left = points.first.dx, right = left;
    var top = points.first.dy, bottom = top;
    for (final point in points) {
      left = math.min(left, point.dx);
      right = math.max(right, point.dx);
      top = math.min(top, point.dy);
      bottom = math.max(bottom, point.dy);
    }
    return cull.overlaps(Rect.fromLTRB(left, top, right, bottom));
  }

  void _drawIrrigation(Canvas canvas, Rect? cull) {
    final sizes = _sizes;
    final submainDashes = <double>[];
    for (final line in map.waterLines) {
      final main = line.name.contains('Mainline');
      if (main) {
        canvas.drawPoints(
          PointMode.polygon,
          line.points,
          Paint()
            ..color = AppColors.waterMain
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = sizes.stroke(3, 4),
        );
      } else {
        _addDashes(submainDashes, line.points, cull);
      }
    }
    canvas.drawRawPoints(
      PointMode.lines,
      Float32List.fromList(submainDashes),
      Paint()
        ..color = AppColors.waterSubmain
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = sizes.stroke(1.5, 2),
    );
    // Branch lines in their zone color, so each zone's reach is visible.
    // Zone-recede mode only applies when highlighted zones are set (a zone
    // valve's own zone, or every zone downstream of an isolation valve).
    // One path per colour and width, not one command per line.
    final zoneMode = highlightZoneUuids != null;
    final branches = <(Color, double), Path>{};
    for (final branch in map.branchLines) {
      if (cull != null && !_overlaps(cull, branch.points)) continue;
      final inZone = zoneMode &&
          branch.line.zoneUuid != null &&
          highlightZoneUuids!.contains(branch.line.zoneUuid);
      final dim = zoneMode ? !inZone : _dimmed(branch.line.section);
      final color =
          (branch.line.color ?? AppColors.waterSubmain).withOpacity(dim
              ? 0.12
              : inZone
                  ? 1
                  : 0.8);
      final width = inZone ? sizes.stroke(2.4, 3.2) : sizes.stroke(1.1, 1.6);
      (branches[(color, width)] ??= Path()).addPolygon(branch.points, false);
    }
    for (final MapEntry(key: (color, width), value: path) in branches.entries) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width,
      );
    }
    // Squares: points with square caps, one command per shade.
    final risers = _Dots();
    for (final riser in map.risers) {
      if (!_wanted(cull, riser.point)) continue;
      final dim = _networkDimmed(riser.feature.submain, riser.feature.section);
      risers.add(
        AppColors.waterMain.withOpacity(dim ? 0.2 : 1),
        sizes.riserRadius * 2,
        riser.point,
      );
    }
    risers.draw(canvas, cap: StrokeCap.square);
  }

  /// Dimming for submain-bound hardware (risers, flush valves): when a
  /// submain is highlighted only its own hardware stays lit; otherwise the
  /// section-scoped dimming applies.
  bool _networkDimmed(String? submain, String? section) {
    final submains = highlightSubmains;
    if (submains != null) {
      return submain == null || !submains.contains(submain);
    }
    return _dimmed(section);
  }

  void _drawWaterSupply(Canvas canvas, Rect? cull) {
    final sizes = _sizes;
    final linePaint = Paint()
      ..color = const Color(0xFF3E7C96)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = sizes.stroke(2, 2.5);
    final dashes = <double>[];
    for (final line in map.supplyLines) {
      _addDashes(dashes, line.points, cull);
    }
    canvas.drawRawPoints(
      PointMode.lines,
      Float32List.fromList(dashes),
      linePaint,
    );
    for (final point in map.supplyPoints) {
      canvas.drawCircle(
        point.point,
        sizes.valveRadius * 0.8,
        Paint()..color = const Color(0xFF2E5E73),
      );
      canvas.drawCircle(
        point.point,
        sizes.valveRadius * 0.8,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = sizes.px(1),
      );
    }
  }

  void _drawFlushValves(Canvas canvas, Rect? cull) {
    final flushValveRadius = _sizes.flushValveRadius;
    for (final flush in map.flushValves) {
      if (!_wanted(cull, flush.point)) continue;
      final dim = _networkDimmed(flush.feature.submain, flush.feature.section);
      final paint = Paint()
        ..color = const Color(0xFF8A6D4F).withOpacity(dim ? 0.2 : 0.95);
      final center = flush.point;
      final path = Path()
        ..moveTo(center.dx, center.dy - flushValveRadius)
        ..lineTo(center.dx + flushValveRadius, center.dy + flushValveRadius)
        ..lineTo(center.dx - flushValveRadius, center.dy + flushValveRadius)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  void _drawValves(Canvas canvas, Rect? cull) {
    final sizes = _sizes;
    final valveRadius = sizes.valveRadius;
    // Diamonds are squares turned 45°: square-capped points in a turned
    // canvas, one command per colour; outlines are cut-out squares in one
    // layer, like the tree rings.
    final fills = _Dots();
    final outlineOuter = _Dots();
    final outlineInner = _Dots();
    final outline = sizes.px(1);
    for (final projected in map.valves) {
      if (!_wanted(cull, projected.point)) continue;
      final valve = projected.valve;
      final selected =
          selectedValveId != null && valve.assetId == selectedValveId;
      final dim =
          highlightZoneUuids != null ? !selected : _dimmed(valve.section);
      final zone = valve.isZoneControl;
      // Coloured by valve, each isolation valve wears its trees' colour.
      final fill = zone
          ? (valve.color ?? AppColors.waterMain)
          : (colorBy == MapColorBy.isolationValve
                  ? MapPalettes.isolationValve(valve.assetId)
                  : null) ??
              const Color(0xFF32424E);
      final radius =
          (zone ? valveRadius : valveRadius * 0.83) * (selected ? 1.5 : 1);
      final center = projected.point;
      if (selected) {
        canvas.drawCircle(
          center,
          radius + sizes.px(3),
          Paint()..color = Colors.white,
        );
      }
      // A diamond reaching [radius] from its centre is a square of side
      // radius·√2 in the turned canvas.
      final turned = _unturn(center);
      final side = radius * math.sqrt2;
      fills.add(fill.withOpacity(dim ? 0.2 : 1), side, turned);
      outlineOuter.add(
        Colors.white.withOpacity(dim ? 0.25 : 0.95),
        side + outline,
        turned,
      );
      outlineInner.add(Colors.white, side - outline, turned);
    }
    canvas
      ..save()
      ..rotate(math.pi / 4);
    fills.draw(canvas, cap: StrokeCap.square);
    canvas.saveLayer(null, Paint());
    outlineOuter.draw(canvas, cap: StrokeCap.square);
    outlineInner.draw(
      canvas,
      cap: StrokeCap.square,
      blendMode: BlendMode.clear,
    );
    canvas
      ..restore()
      ..restore();
  }

  /// [point] in a canvas turned 45° about the origin.
  static Offset _unturn(Offset point) {
    const c = math.sqrt1_2;
    return Offset(
      (point.dx + point.dy) * c,
      (point.dy - point.dx) * c,
    );
  }

  /// Section-scoped dimming for network features (features with no section,
  /// like mainline hardware, stay visible when a section is selected).
  bool _dimmed(String? section) =>
      sections.isNotEmpty && section != null && !sections.contains(section);

  /// The section whose label card is at [point] (map units) with the camera
  /// at [scale], when labels show; tapping one chooses that section. Small
  /// cards answer to at least a 40 px touch.
  static String? sectionLabelAt(
    ProjectedFarmMap map,
    Offset point,
    double scale,
  ) {
    final sizes = FarmMapSizes(
      zoom: FarmMapSizes.step(scale),
      treeGap: FarmMapSizes.treeGapFor(map),
    );
    if (!sizes.showSectionLabels) return null;
    final k = sizes.labelScale;
    final touch = 40 / scale;
    for (final section in map.sections) {
      final rect = Rect.fromCenter(
        center: section.label,
        width: math.max(44 * k, touch),
        height: math.max(34 * k, touch),
      );
      if (rect.contains(point)) return section.section.id;
    }
    return null;
  }

  void _drawUtilities(Canvas canvas) {
    final sizes = _sizes;
    for (final utility in map.utilities) {
      // Gates are short surveyed line features, not buildings.
      if (utility.type == 'gate') {
        canvas.drawPoints(
          PointMode.polygon,
          utility.points,
          Paint()
            ..color = utility.strokeColor ?? const Color(0xFF263238)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = sizes.stroke(3, 4),
        );
        continue;
      }
      // Surveyed style colors: water tanks blue, houses/mosque tan, solar
      // arrays indigo, pump room steel, warehouse brown. Fallback keeps the
      // legacy uniform building color for untyped shapes.
      canvas.drawPath(
        utility.path,
        Paint()
          ..color =
              (utility.fillColor ?? const Color(0xFF8B8065)).withOpacity(0.85),
      );
      canvas.drawPath(
        utility.path,
        Paint()
          ..color = utility.strokeColor ?? const Color(0xFFFFF5DF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = sizes.stroke(1.2, 1.5),
      );
    }
  }

  void _drawLabels(Canvas canvas) {
    final sizes = _sizes;
    // Close in, the header names the section and the card would hide trees.
    if (!sizes.showSectionLabels) return;
    final k = sizes.labelScale;
    for (final section in map.sections) {
      if (_dimmed(section.section.id)) continue;
      final rect = Rect.fromCenter(
        center: section.label,
        width: 44 * k,
        height: 34 * k,
      );
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(10 * k));
      canvas.drawRRect(rrect, Paint()..color = const Color(0xFFFFFAF0));
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = const Color(0xFFBAA98A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = k,
      );
      _text(
        canvas,
        section.section.id,
        section.label.translate(0, -7 * k),
        13 * k,
        FontWeight.w900,
        AppColors.green,
      );
      _text(
        canvas,
        section.section.treeCount == 0 ? '—' : '${section.section.treeCount}',
        section.label.translate(0, 8 * k),
        7 * k,
        FontWeight.w700,
        const Color(0xFF897E6B),
      );
    }
  }

  void _drawTrees(Canvas canvas, Rect? cull) {
    final sizes = _sizes;
    // Dots of one colour and size are one command, and every white ring is
    // drawn in one layer: the map is replayed on each frame of a drag, so a
    // command per tree made it stutter on budget phones (2026-10-23).
    final fills = _Dots();
    final ringOuter = _Dots();
    final ringInner = _Dots();
    (ProjectedTree, Color)? selectedTree;
    final labelsOnTop = <void Function()>[];
    for (final projected in map.trees) {
      if (!_wanted(cull, projected.point)) continue;
      if (_dimmed(projected.tree.section)) continue;
      final selected = projected.tree.id == selectedTreeId;
      final unmatched = !(matchingTreeIds?.contains(projected.tree.id) ?? true);
      if (unmatched && hideUnmatched && !selected) continue;
      final markers =
          colorBy == MapColorBy.issues && !unmatched ? issueMarkers : null;
      final marker = markers?[projected.tree.id];
      final hasIssue = marker != null;
      final outsideZone = highlightZoneUuids != null &&
          !highlightZoneUuids!.contains(projected.tree.zoneId);
      final treeColor = treeColorFor(
        projected.tree,
        colorBy,
        map,
        now: now,
        offshoots: offshoots,
      );
      // A tree with an issue is one dot in its severity colour: no ring or
      // badge reaching over its neighbours (owner decision 2026-10-19).
      final radius = selected
          ? sizes.selectedTreeRadius
          : hasIssue
              ? sizes.issueTreeRadius
              : sizes.treeRadius;
      final fill = hasIssue
          ? marker.color
          : outsideZone || unmatched
              ? treeColor.withOpacity(0.15)
              : treeColor;
      if (selected) {
        // Drawn last, over its neighbours.
        selectedTree = (projected, fill);
      } else {
        fills.add(fill, radius * 2, projected.point);
        final ring = sizes.px(hasIssue ? 1.2 : 0.75);
        ringOuter.add(Colors.white, radius * 2 + ring, projected.point);
        ringInner.add(Colors.white, radius * 2 - ring, projected.point);
      }
      // One issue needs no number; two or more show it once readable.
      if (hasIssue && marker.count > 1 && sizes.showIssueCounts) {
        labelsOnTop.add(() => _text(
              canvas,
              marker.count > 9 ? '9+' : '${marker.count}',
              projected.point,
              radius * 1.15,
              FontWeight.w900,
              Colors.white,
            ));
      }
      if (sizes.showTreeNumbers && !(outsideZone || unmatched)) {
        final label = treeLabelNumber(projected.tree.code);
        if (label != null) {
          labelsOnTop.add(() => _treeNumber(canvas, label, projected, radius));
        }
      }
    }
    fills.draw(canvas);
    // The rings: white discs with their middles cut out, in a layer at 90%,
    // so each ring sits on its dot the way a stroked circle did.
    if (!ringOuter.isEmpty) {
      canvas.saveLayer(null, Paint()..color = Colors.white.withOpacity(0.9));
      ringOuter.draw(canvas);
      ringInner.draw(canvas, blendMode: BlendMode.clear);
      canvas.restore();
    }
    if (selectedTree case (final tree, final fill)) {
      final radius = sizes.selectedTreeRadius;
      canvas.drawCircle(
        tree.point,
        radius + sizes.px(2.5),
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(tree.point, radius, Paint()..color = fill);
    }
    for (final draw in labelsOnTop) {
      draw();
    }
  }

  /// A tree's number under its dot, close in (TREE-B-023 -> 23). One layout
  /// per number and size, kept in [labels].
  void _treeNumber(
    Canvas canvas,
    String label,
    ProjectedTree projected,
    double radius,
  ) {
    final sizes = _sizes;
    final fontSize = sizes.px(9);
    final painter = labels.get(
      '$label|$fontSize',
      () => TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: AppColors.muted,
            fontFamilyFallback: const <String>['Roboto'],
          ),
        ),
        textDirection: TextDirection.ltr,
      ),
    );
    painter.paint(
      canvas,
      projected.point + Offset(-painter.width / 2, radius + sizes.px(1.5)),
    );
  }

  /// The number printed on a tree's label: TREE-B-023 -> "23".
  static String? treeLabelNumber(String code) {
    final number = int.tryParse(code.split('-').last);
    return number?.toString();
  }

  void _drawPlantingPits(Canvas canvas, Rect? cull) {
    final sizes = _sizes;
    final planned = _Dots();
    for (final projected in plantingPits) {
      if (!_wanted(cull, projected.point)) continue;
      if (_dimmed(projected.sectionCode)) continue;
      final selected = projected.pit.id == selectedPlantingPitId;
      final color = switch (projected.pit.status) {
        PlantingPitStatus.planned => const Color(0xFF7E745E),
        PlantingPitStatus.marked => const Color(0xFF4267A8),
        PlantingPitStatus.dug => const Color(0xFF8A5A32),
        PlantingPitStatus.prepared => AppColors.orange,
        PlantingPitStatus.completed => AppColors.green,
        PlantingPitStatus.cancelled => const Color(0xFF9D9A93),
      };
      // 1,876 planned pits fill the empty ground: tiny faint dots there,
      // rings only once work starts (owner decision 2026-10-19).
      if (projected.pit.status == PlantingPitStatus.planned && !selected) {
        planned.add(
          color.withOpacity(0.35),
          sizes.plannedPitRadius * 2,
          projected.point,
        );
        continue;
      }
      final radius = sizes.pitRadius * (selected ? 1.5 : 1);
      if (selected) {
        canvas.drawCircle(
          projected.point,
          radius + sizes.px(2.5),
          Paint()..color = Colors.white,
        );
      }
      canvas.drawCircle(
        projected.point,
        radius,
        Paint()
          ..color = color.withOpacity(
            projected.pit.status == PlantingPitStatus.cancelled ? 0.35 : 0.9,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = sizes.px(selected ? 2.4 : 1.5),
      );
      canvas.drawCircle(
        projected.point,
        radius * 0.3,
        Paint()..color = color,
      );
    }
    planned.draw(canvas);
  }

  void _text(
    Canvas canvas,
    String text,
    Offset center,
    double size,
    FontWeight weight,
    Color color,
  ) {
    final painter = labels.get(
        '$text|$size|${weight.index}|${color.value}',
        () => TextPainter(
              text: TextSpan(
                text: text,
                // The web renderer (CanvasKit, Flutter 3.13) checks glyph coverage
                // only against the style's own families; with none it treats any
                // non-ASCII label such as '—' as missing and downloads a Noto font
                // from Google. Naming the bundled Roboto keeps the map offline-safe.
                style: TextStyle(
                  fontSize: size,
                  fontWeight: weight,
                  color: color,
                  fontFamilyFallback: const <String>['Roboto'],
                ),
              ),
              textDirection: TextDirection.ltr,
            ));
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  /// Adds the dashes along [points] to [out] as line segments (x1, y1,
  /// x2, y2), so all of one kind draw with one command.
  void _addDashes(List<double> out, List<Offset> points, Rect? cull) {
    // Dashes stay about 9 px long on screen when zoomed in.
    final step = math.min(5.0, 15 / zoom);
    final dash = step * 0.6;
    for (var i = 0; i < points.length - 1; i++) {
      final start = points[i];
      final end = points[i + 1];
      final vector = end - start;
      final length = vector.distance;
      if (length == 0) continue;
      if (cull != null && !cull.overlaps(Rect.fromPoints(start, end))) {
        continue;
      }
      final direction = vector / length;
      for (double distance = 0; distance < length; distance += step) {
        final from = start + direction * distance;
        final to = start + direction * math.min(distance + dash, length);
        out
          ..add(from.dx)
          ..add(from.dy)
          ..add(to.dx)
          ..add(to.dy);
      }
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
        if (!showTrees || issueSemanticLabels == null) {
          return const <CustomPainterSemantics>[];
        }
        return map.trees
            .where((tree) => issueSemanticLabels!.containsKey(tree.tree.id))
            .map(
              (tree) => CustomPainterSemantics(
                rect: Rect.fromCircle(center: tree.point, radius: 18),
                properties: SemanticsProperties(
                  label: issueSemanticLabels![tree.tree.id],
                  textDirection: issueSemanticsTextDirection,
                ),
              ),
            )
            .toList(growable: false);
      };

  @override
  bool shouldRepaint(covariant FarmMapPainter oldDelegate) =>
      oldDelegate.zoom != zoom || drawsDifferentlyFrom(oldDelegate);

  /// Whether anything but the zoom differs: the map's cached tiles
  /// (TiledMapLayer) stay valid across zoom steps otherwise.
  bool drawsDifferentlyFrom(FarmMapPainter oldDelegate) =>
      oldDelegate.map != map ||
      !setEquals(oldDelegate.sections, sections) ||
      oldDelegate.selectedTreeId != selectedTreeId ||
      oldDelegate.plantingPits != plantingPits ||
      oldDelegate.selectedPlantingPitId != selectedPlantingPitId ||
      oldDelegate.showTrees != showTrees ||
      oldDelegate.showPlantingPits != showPlantingPits ||
      oldDelegate.showIrrigation != showIrrigation ||
      oldDelegate.showUtilities != showUtilities ||
      oldDelegate.showValves != showValves ||
      oldDelegate.showFlushValves != showFlushValves ||
      oldDelegate.showWaterSupply != showWaterSupply ||
      oldDelegate.selectedValveId != selectedValveId ||
      oldDelegate.highlightZoneUuids != highlightZoneUuids ||
      oldDelegate.highlightSubmains != highlightSubmains ||
      oldDelegate.highlightLine != highlightLine ||
      oldDelegate.issueMarkers != issueMarkers ||
      oldDelegate.matchingTreeIds != matchingTreeIds ||
      oldDelegate.hideUnmatched != hideUnmatched ||
      oldDelegate.offshoots != offshoots ||
      oldDelegate.colorBy != colorBy ||
      oldDelegate.now != now;

  @override
  bool shouldRebuildSemantics(covariant FarmMapPainter oldDelegate) =>
      oldDelegate.map != map ||
      oldDelegate.showTrees != showTrees ||
      oldDelegate.issueSemanticsTextDirection != issueSemanticsTextDirection ||
      oldDelegate.issueSemanticLabels != issueSemanticLabels;
}

class FarmMapIssueMarker {
  const FarmMapIssueMarker({required this.count, required this.severity});

  final int count;
  final IssueSeverity severity;

  /// The app-wide severity colour (one ramp on the map and in lists).
  Color get color => severity.visual.color;
}

/// Marker sizes for the farm map, set in screen pixels and turned into
/// canvas units for the current [zoom], so zooming in opens space between
/// trees instead of enlarging everything (MAP_CLARITY_PLAN.md, M1).
class FarmMapSizes {
  const FarmMapSizes({required this.zoom, required this.treeGap});

  /// Screen pixels per canvas unit.
  final double zoom;

  /// The usual distance between neighbouring palms, in canvas units.
  final double treeGap;

  /// Palms are planted about 8 m apart.
  static const treeGapMeters = 8.0;

  static double treeGapFor(ProjectedFarmMap map) =>
      treeGapMeters * map.projection.scale / 111320;

  /// Zoom is redrawn in steps of 25%, so a pinch repaints a few times
  /// rather than on every frame.
  static double step(double scale) {
    const base = 1.25;
    final exponent = (math.log(scale) / math.log(base)).round();
    return math.pow(base, exponent).toDouble();
  }

  /// The gap between trees on screen.
  double get gapPx => treeGap * zoom;

  /// [pixels] on screen, in canvas units.
  double px(double pixels) => pixels / zoom;

  /// A line [units] wide on the map that stops growing at [maxPixels].
  double stroke(double units, double maxPixels) =>
      math.min(units, maxPixels / zoom);

  double get treeRadius => px((gapPx * 0.35).clamp(1.3, 9.0));
  double get issueTreeRadius => treeRadius * 1.2;
  double get selectedTreeRadius => treeRadius * 1.5;
  double get pitRadius => treeRadius * 0.75;
  double get plannedPitRadius => px((gapPx * 0.08).clamp(0.7, 2.5));
  double get valveRadius => px((gapPx * 0.45).clamp(2.0, 6.0));
  double get riserRadius => px((gapPx * 0.2).clamp(0.9, 3.0));
  double get flushValveRadius => px((gapPx * 0.3).clamp(1.2, 4.5));

  /// Section cards keep today's size zoomed out and a fixed 44 × 34 px on
  /// screen zoomed in.
  double get labelScale => math.min(1, 1 / zoom);

  /// Issue counts are drawn inside the dot once it is 7 px across or more.
  bool get showIssueCounts => treeRadius * zoom >= 7;

  /// Tree numbers show once trees are 40 px apart on screen.
  bool get showTreeNumbers => gapPx >= 40;

  /// Hidden once trees are 30 px apart: the section fills the screen.
  bool get showSectionLabels => gapPx < 30;
}

/// Round (or square) dots grouped by colour and diameter, each group drawn
/// with one command: a point with a round cap is a filled circle as wide as
/// the stroke.
class _Dots {
  final _groups = <(Color, double), List<double>>{};

  bool get isEmpty => _groups.isEmpty;

  void add(Color color, double diameter, Offset center) {
    (_groups[(color, diameter)] ??= <double>[])
      ..add(center.dx)
      ..add(center.dy);
  }

  void draw(
    Canvas canvas, {
    StrokeCap cap = StrokeCap.round,
    BlendMode blendMode = BlendMode.srcOver,
  }) {
    for (final MapEntry(key: (color, diameter), value: points)
        in _groups.entries) {
      canvas.drawRawPoints(
        PointMode.points,
        Float32List.fromList(points),
        Paint()
          ..color = color
          ..strokeWidth = diameter
          ..strokeCap = cap
          ..blendMode = blendMode,
      );
    }
  }
}
