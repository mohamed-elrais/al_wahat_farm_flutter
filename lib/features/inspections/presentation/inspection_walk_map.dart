import 'package:al_wahat_farm_flutter/core/diagnostics/diag.dart';
import 'dart:math' as math;

import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/location/location_service.dart';
import 'package:al_wahat_farm_flutter/core/widgets/label_cache.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_route.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_walk.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/walk_network.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/farm_map_data.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum InspectionTreeMark { pending, done, flagged }

const irrigationLineColor = AppColors.waterSubmain;
const isolationValveColor = Color(0xFF1E3A4F);
const valveMarkerRadius = 6.0;

/// "Next" and "Back" on the walk: tall enough for a thumb outdoors
/// (TREES_AND_WALK_PLAN.md).
const walkButtonHeight = 56.0;

///
/// The label keeps the theme's font. A button text style replaces the
/// theme's, and without a font family the web engine treated the label's
/// "·" as uncovered, fetched a fallback font that the site blocks, and the
/// failed fetch re-laid out every text without end: the inspection page
/// redrew ten times a second until the iPhone ran out of memory
/// (2026-10-21).
ButtonStyle walkButtonStyle(BuildContext context, {required bool filled}) {
  const size = Size(0, walkButtonHeight);
  final text = (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
      .copyWith(fontSize: 16, fontWeight: FontWeight.w700);
  return filled
      ? FilledButton.styleFrom(minimumSize: size, textStyle: text)
      : OutlinedButton.styleFrom(minimumSize: size, textStyle: text);
}

const flushValveMarkerRadius = 4.2;

/// Current-station trees, the arrow and the path ahead: a purple no other
/// map element uses (owner decision 2026-10-21, TREES_AND_WALK_PLAN.md).
const currentStationColor = Color(0xFF6D4AA8);

/// Trees at least this far apart on screen show their numbers, as on the
/// farm map.
const _treeNumberGap = 40.0;

/// The section's trees and walking route, with inspected trees, the current
/// station, the irrigation network as landmarks and (when on) the
/// inspector's GPS position.
///
/// North is up unless [rotation] turns the map, for example so the walking
/// direction points up ([InspectionWalk.walkUpRotation]). Text and the GPS
/// dot stay upright.
///
/// Geometry never follows [TextDirection]: it is locked to LTR like the farm
/// map, so physical left and right stay put in Arabic.
class InspectionWalkMap extends StatefulWidget {
  const InspectionWalkMap({
    required this.walk,
    required this.marks,
    required this.currentStation,
    required this.semanticsLabel,
    this.fix,
    this.network,
    this.onTapTree,
    this.selectedTreeId,
    this.treeColors,
    this.rotation = 0,
    this.animateRotation = false,
    this.followStation = false,
    this.currentIssueTreeIds = const <String>{},
    super.key,
  });

  final InspectionWalk walk;

  /// Irrigation lines, valves and flush valves; null while it loads.
  final WalkNetwork? network;

  /// Inspection state per tree id; trees not listed are pending.
  final Map<String, InspectionTreeMark> marks;
  final int currentStation;
  final String semanticsLabel;
  final LocationFix? fix;

  /// When set, taps pick the nearest tree within a finger's width.
  final ValueChanged<InspectionRouteItem>? onTapTree;

  /// A tree drawn with a ring, such as the one being reported.
  final String? selectedTreeId;

  /// Colours for some trees instead of their mark's, such as the worst
  /// issue severity in an inspection review.
  final Map<String, Color>? treeColors;

  /// Radians counter-clockwise; 0 is north up.
  final double rotation;

  /// Turns smoothly to a new [rotation] instead of at once.
  final bool animateRotation;

  /// When the section is taller than the canvas at its full width, fill
  /// the width and follow the current station, with more of the walk ahead
  /// (above) than behind.
  final bool followStation;

  /// Current-station trees with issues chosen but not saved yet, shown with
  /// a dot inside their purple circle.
  final Set<String> currentIssueTreeIds;

  /// The height at [width] that the section fills edge to edge.
  static double heightFor(
    InspectionWalk walk,
    double width, [
    WalkNetwork? network,
    double rotation = 0,
  ]) =>
      _WalkGeometry.heightFor(walk, width, network, rotation);

  /// Where [station]'s trees are centred on a canvas of [size], or null
  /// when they have no coordinates.
  static Offset? stationPoint(
    InspectionWalk walk,
    Size size,
    int station, [
    WalkNetwork? network,
    double rotation = 0,
  ]) =>
      _WalkGeometry(walk, size, network: network, rotation: rotation)
          .stationCenter(station);

  /// Where the section's trees are drawn on a canvas of [size], with a
  /// small margin; the whole canvas when no tree has coordinates.
  static Rect treesRect(
    InspectionWalk walk,
    Size size, [
    WalkNetwork? network,
    double rotation = 0,
  ]) {
    final geometry =
        _WalkGeometry(walk, size, network: network, rotation: rotation);
    if (geometry.located.isEmpty) return Offset.zero & size;
    final points = geometry.located.map((item) => geometry.item(item)!);
    return Rect.fromLTRB(
      points.map((p) => p.dx).reduce(math.min),
      points.map((p) => p.dy).reduce(math.min),
      points.map((p) => p.dx).reduce(math.max),
      points.map((p) => p.dy).reduce(math.max),
    ).inflate(_WalkGeometry.padding);
  }

  /// The tree number labels shared by every walk map.
  @visibleForTesting
  static LabelCache get numberLabels => _WalkPainter.numberLabels;

  @override
  State<InspectionWalkMap> createState() => _InspectionWalkMapState();
}

class _InspectionWalkMapState extends State<InspectionWalkMap> {
  /// [InspectionWalkMap.rotation] unwrapped, so a turn always takes the
  /// short way round.
  late double _rotation = widget.rotation;

  @override
  void didUpdateWidget(covariant InspectionWalkMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only a new direction turns the map. Re-deriving the angle on every
    // rebuild (each GPS fix) could change it by rounding noise and restart
    // the animation each time: the map then redrew without pause and Safari
    // ran out of memory (2026-10-21).
    if (widget.rotation == oldWidget.rotation) return;
    var delta = (widget.rotation - _rotation) % (2 * math.pi);
    if (delta > math.pi) delta -= 2 * math.pi;
    if (delta.abs() < 1e-9) return;
    _rotation += delta;
  }

  @override
  Widget build(BuildContext context) {
    Diag.hit('walk.build');
    final viewer = context
        .findAncestorWidgetOfExactType<InteractiveViewer>()
        ?.transformationController;
    final duration = widget.animateRotation &&
            !(MediaQuery.maybeOf(context)?.disableAnimations ?? false)
        ? const Duration(milliseconds: 450)
        : Duration.zero;
    return Semantics(
      container: true,
      image: true,
      label: widget.semanticsLabel,
      child: ExcludeSemantics(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              Diag.hit('walk.layout', '$size');
              Widget painter(double rotation) {
                Widget paint(double zoom) => CustomPaint(
                      size: size,
                      painter: _WalkPainter(
                        walk: widget.walk,
                        marks: widget.marks,
                        currentStation: widget.currentStation,
                        fix: widget.fix,
                        network: widget.network,
                        selectedTreeId: widget.selectedTreeId,
                        treeColors: widget.treeColors,
                        rotation: rotation,
                        follow: widget.followStation,
                        currentIssueTreeIds: widget.currentIssueTreeIds,
                        zoom: zoom,
                      ),
                    );
                if (viewer == null) return paint(1);
                // Numbers stay the same size on screen while zooming.
                return AnimatedBuilder(
                  animation: viewer,
                  builder: (context, _) =>
                      paint(viewer.value.getMaxScaleOnAxis()),
                );
              }

              final drawn = TweenAnimationBuilder<double>(
                tween: Tween<double>(end: _rotation),
                duration: duration,
                curve: Curves.easeInOut,
                builder: (context, rotation, _) {
                  Diag.hit('walk.tween', rotation.toStringAsFixed(6));
                  return painter(rotation);
                },
              );
              final onTapTree = widget.onTapTree;
              if (onTapTree == null) return drawn;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final zoom = viewer?.value.getMaxScaleOnAxis() ?? 1;
                  final tree = _WalkGeometry(
                    widget.walk,
                    size,
                    network: widget.network,
                    rotation: _rotation,
                    follow: widget.followStation ? widget.currentStation : null,
                  ).treeAt(
                    details.localPosition,
                    tolerance: 26 / zoom,
                    preferStation: widget.currentStation,
                  );
                  if (tree != null) onTapTree(tree);
                },
                child: drawn,
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A small compass needle pointing north on a map turned by [rotation]
/// (radians counter-clockwise), with the localised "N".
class WalkNorthArrow extends StatelessWidget {
  const WalkNorthArrow({required this.rotation, super.key});

  final double rotation;

  @override
  Widget build(BuildContext context) => Semantics(
        label: context.l10n.inspectionMapNorth,
        child: Container(
          key: const Key('inspection-map-north'),
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.card.withOpacity(0.92),
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.line),
          ),
          child: Transform.rotate(
            // Transform.rotate turns clockwise; the map turned north
            // counter-clockwise.
            angle: -rotation,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(Icons.navigation, size: 14, color: AppColors.issue),
                Text(
                  context.l10n.inspectionMapNorthShort,
                  style: const TextStyle(
                    fontSize: 9,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Projects the route to a canvas of [size] with one uniform scale, so
/// distances and the GPS accuracy circle stay true, turned by [rotation].
class _WalkGeometry {
  factory _WalkGeometry(
    InspectionWalk walk,
    Size size, {
    WalkNetwork? network,
    double rotation = 0,
    int? follow,
  }) {
    final located = _located(walk);
    if (located.isEmpty) {
      return _WalkGeometry._(walk, located, 0, 0, 1, 0, 1, Offset.zero, size);
    }
    final (latitude0, longitude0, cosine) = _reference(located);
    final bounds =
        _bounds(located, network, latitude0, longitude0, cosine, rotation);
    final minX = bounds.left;
    final minY = bounds.top;
    final maxY = bounds.bottom;
    final width = math.max(bounds.width, 1.0);
    final height = math.max(bounds.height, 1.0);
    final fitWidth = (size.width - padding * 2) / width;
    var scale = math.max(
      0.01,
      math.min(fitWidth, (size.height - padding * 2) / height),
    );
    var origin = Offset(
      (size.width - width * scale) / 2 - minX * scale,
      (size.height + height * scale) / 2 + minY * scale,
    );
    final center = follow == null ? null : walk.centerOf(follow);
    if (center != null && fitWidth > scale * 1.01) {
      // Taller than the canvas: fill the width and follow the station,
      // placed low so more of the walk ahead shows, never past the trees.
      scale = fitWidth;
      final at = _turned(
        _meters(
            center.latitude, center.longitude, latitude0, longitude0, cosine),
        rotation,
      );
      final y = (size.height * 0.62 + at.dy * scale).clamp(
        size.height - padding + minY * scale,
        padding + maxY * scale,
      );
      origin = Offset(padding - minX * scale, y);
    }
    return _WalkGeometry._(walk, located, latitude0, longitude0, cosine,
        rotation, scale, origin, size);
  }

  const _WalkGeometry._(
    this.walk,
    this.located,
    this.latitude0,
    this.longitude0,
    this.cosine,
    this.rotation,
    this.scale,
    this.origin,
    this.size,
  );

  final InspectionWalk walk;
  final List<InspectionRouteItem> located;
  final double latitude0;
  final double longitude0;
  final double cosine;
  final double rotation;

  /// Pixels per metre.
  final double scale;
  final Offset origin;
  final Size size;

  static const padding = 12.0;

  static List<InspectionRouteItem> _located(InspectionWalk walk) => walk.items
      .where((item) => item.latitude != null && item.longitude != null)
      .toList(growable: false);

  static (double, double, double) _reference(
    List<InspectionRouteItem> located,
  ) {
    final latitude0 =
        located.map((item) => item.latitude!).reduce((a, b) => a + b) /
            located.length;
    final longitude0 =
        located.map((item) => item.longitude!).reduce((a, b) => a + b) /
            located.length;
    return (latitude0, longitude0, math.cos(latitude0 * math.pi / 180));
  }

  /// The drawn area in metres after turning by [rotation], y pointing up.
  static Rect _bounds(
    List<InspectionRouteItem> located,
    WalkNetwork? network,
    double latitude0,
    double longitude0,
    double cosine,
    double rotation,
  ) {
    // The section's valves and lines often sit just past the tree rows.
    final points = <Offset>[
      for (final item in located)
        _turned(
          _meters(
              item.latitude!, item.longitude!, latitude0, longitude0, cosine),
          rotation,
        ),
      if (network != null)
        for (final point in network.landmarks)
          _turned(
            _meters(
                point.latitude, point.longitude, latitude0, longitude0, cosine),
            rotation,
          ),
    ];
    return Rect.fromLTRB(
      points.map((p) => p.dx).reduce(math.min),
      points.map((p) => p.dy).reduce(math.min),
      points.map((p) => p.dx).reduce(math.max),
      points.map((p) => p.dy).reduce(math.max),
    );
  }

  /// The canvas height at [width] that the section fills edge to edge.
  static double heightFor(
    InspectionWalk walk,
    double width,
    WalkNetwork? network,
    double rotation,
  ) {
    final located = _located(walk);
    if (located.isEmpty) return width / 2;
    final (latitude0, longitude0, cosine) = _reference(located);
    final bounds =
        _bounds(located, network, latitude0, longitude0, cosine, rotation);
    final inner = width - padding * 2;
    return inner * math.max(bounds.height, 1.0) / math.max(bounds.width, 1.0) +
        padding * 2;
  }

  static Offset _meters(
    double latitude,
    double longitude,
    double latitude0,
    double longitude0,
    double cosine,
  ) =>
      Offset(
        (longitude - longitude0) * cosine * 111320,
        (latitude - latitude0) * 111320,
      );

  /// Turns metres (y up) counter-clockwise by [rotation] radians.
  static Offset _turned(Offset meters, double rotation) {
    if (rotation == 0) return meters;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    return Offset(
      meters.dx * cos - meters.dy * sin,
      meters.dx * sin + meters.dy * cos,
    );
  }

  Offset project(double latitude, double longitude) {
    final meters = _turned(
      _meters(latitude, longitude, latitude0, longitude0, cosine),
      rotation,
    );
    return Offset(
      origin.dx + meters.dx * scale,
      origin.dy - meters.dy * scale,
    );
  }

  Offset? item(InspectionRouteItem item) =>
      item.latitude == null || item.longitude == null
          ? null
          : project(item.latitude!, item.longitude!);

  Offset? stationCenter(int station) {
    final center = walk.centerOf(station);
    return center == null ? null : project(center.latitude, center.longitude);
  }

  /// The tree nearest [point] within [tolerance]. Trees of [preferStation]
  /// win from half as far again: the inspector is usually aiming at them.
  InspectionRouteItem? treeAt(
    Offset point, {
    required double tolerance,
    int? preferStation,
  }) {
    InspectionRouteItem? nearest;
    var best = tolerance;
    for (final item in located) {
      final distance = (this.item(item)! - point).distance /
          (item.stationIndex == preferStation ? 1.5 : 1);
      if (distance <= best) {
        best = distance;
        nearest = item;
      }
    }
    return nearest;
  }
}

class _WalkPainter extends CustomPainter {
  const _WalkPainter({
    required this.walk,
    required this.marks,
    required this.currentStation,
    required this.fix,
    required this.network,
    this.selectedTreeId,
    this.treeColors,
    this.rotation = 0,
    this.follow = false,
    this.currentIssueTreeIds = const <String>{},
    this.zoom = 1,
  });

  final InspectionWalk walk;
  final Map<String, InspectionTreeMark> marks;
  final int currentStation;
  final LocationFix? fix;
  final WalkNetwork? network;
  final String? selectedTreeId;
  final Map<String, Color>? treeColors;
  final double rotation;
  final bool follow;
  final Set<String> currentIssueTreeIds;

  /// The zoom of an enclosing viewer, so text keeps its size on screen.
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    Diag.hit('walk.paint');
    final network = this.network;
    final geometry = _WalkGeometry(
      walk,
      size,
      network: network,
      rotation: rotation,
      follow: follow ? currentStation : null,
    );
    if (geometry.located.isEmpty) return;
    // Mainline and submains cross the whole farm; keep them in the frame.
    canvas.clipRect(Offset.zero & size);
    if (network != null) _lines(canvas, geometry, network);

    // At the end of an aisle, the next one lights up.
    final known = walk.stations.contains(currentStation);
    final nextAisle = known ? walk.step(currentStation).nextAisle : null;

    // Tree rows: one faint line per side of each aisle.
    final rows = <String, List<InspectionRouteItem>>{};
    for (final item in geometry.located) {
      rows
          .putIfAbsent('${item.corridorIndex}:${item.side.name}', () => [])
          .add(item);
    }
    final rowPaint = Paint()
      ..color = AppColors.green.withOpacity(0.16)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final nextAislePaint = Paint()
      ..color = currentStationColor.withOpacity(0.3)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final row in rows.values) {
      row.sort((a, b) => a.stationIndex.compareTo(b.stationIndex));
      final path = Path();
      for (var index = 0; index < row.length; index++) {
        final point = geometry.item(row[index])!;
        index == 0
            ? path.moveTo(point.dx, point.dy)
            : path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(
        path,
        row.first.corridorIndex == nextAisle ? nextAislePaint : rowPaint,
      );
    }

    // Walking path: legs into a saved station solid, the rest dashed.
    bool saved(int station) {
      final trees = walk.station(station);
      return trees.isNotEmpty &&
          trees.every((item) => marks.containsKey(item.treeId));
    }

    final centers = <int, Offset>{
      for (final station in walk.stations)
        if (geometry.stationCenter(station) case final center?) station: center,
    };
    final walked = Paint()
      ..color = AppColors.green.withOpacity(0.5)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final ahead = Paint()
      ..color = currentStationColor.withOpacity(0.4)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    Offset? previous;
    for (final station in walk.stations) {
      final center = centers[station];
      if (center == null) continue;
      if (previous != null) {
        if (saved(station)) {
          canvas.drawLine(previous, center, walked);
        } else if (station != currentStation + 1) {
          _dashed(canvas, previous, center, ahead);
        }
      }
      previous = center;
    }

    // Trees.
    final spacing = 8 * geometry.scale;
    final radius = (spacing * 0.28).clamp(1.8, 7.0);
    final numbers = spacing * zoom >= _treeNumberGap;
    final pending = Paint()..color = AppColors.muted.withOpacity(0.4);
    final done = Paint()..color = AppColors.green;
    final flagged = Paint()..color = AppColors.issue;
    for (final item in geometry.located) {
      if (item.stationIndex == currentStation) continue;
      final point = geometry.item(item)!;
      if (treeColors?[item.treeId] case final color?) {
        canvas.drawCircle(point, radius * 1.3, Paint()..color = color);
      } else {
        final paint = switch (marks[item.treeId]) {
          InspectionTreeMark.done => done,
          InspectionTreeMark.flagged => flagged,
          _ => pending,
        };
        canvas.drawCircle(point, radius, paint);
      }
      if (numbers) _number(canvas, item, point, radius, current: false);
    }

    if (network != null) _valves(canvas, geometry, network);

    // Arrow from the current station to the next one.
    final current = centers[currentStation];
    final index = walk.stations.indexOf(currentStation);
    if (current != null && index >= 0 && index + 1 < walk.stations.length) {
      final next = centers[walk.stations[index + 1]];
      if (next != null) _arrow(canvas, current, next);
    }

    // Current station on top, numbered at any zoom so the tree in front of
    // the inspector is easy to match.
    final currentFill = Paint()..color = currentStationColor;
    final ring = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final issueDot = Paint()..color = AppColors.issue;
    for (final item in walk.station(currentStation)) {
      final point = geometry.item(item);
      if (point == null) continue;
      canvas.drawCircle(point, radius + 2.6, currentFill);
      canvas.drawCircle(point, radius + 2.6, ring);
      if (currentIssueTreeIds.contains(item.treeId)) {
        canvas.drawCircle(point, (radius + 2.6) * 0.5, issueDot);
      }
      _number(canvas, item, point, radius + 2.6, current: true);
    }

    // The tree being reported.
    final selected = selectedTreeId == null
        ? null
        : geometry.located
            .where((item) => item.treeId == selectedTreeId)
            .firstOrNull;
    if (selected != null) {
      canvas.drawCircle(
        geometry.item(selected)!,
        radius + 6,
        Paint()
          ..color = AppColors.ink
          ..strokeWidth = 2.4
          ..style = PaintingStyle.stroke,
      );
    }

    final fix = this.fix;
    if (fix != null) _you(canvas, geometry, fix);
  }

  /// Tree numbers, laid out once at their on-screen size and reused: see
  /// [LabelCache] for why they must not be made on every paint.
  static final numberLabels = LabelCache(capacity: 1200);

  /// The tree's number under its dot, upright and the same size on screen
  /// at any zoom, with a white halo to read over lines and dots.
  void _number(
    Canvas canvas,
    InspectionRouteItem item,
    Offset point,
    double radius, {
    required bool current,
  }) {
    final label = FarmMapPainter.treeLabelNumber(item.treeCode);
    if (label == null) return;
    TextPainter layout({required bool halo}) => TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              fontSize: current ? 11.0 : 9.5,
              fontWeight: current ? FontWeight.w800 : FontWeight.w700,
              color:
                  halo ? null : (current ? currentStationColor : AppColors.ink),
              foreground: halo
                  ? (Paint()
                    ..color = Colors.white
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 3)
                  : null,
              fontFamilyFallback: const <String>['Roboto'],
            ),
          ),
          textDirection: TextDirection.ltr,
        );
    final kind = current ? 'current' : 'tree';
    final halo =
        numberLabels.get('$label|$kind|halo', () => layout(halo: true));
    final fill = numberLabels.get('$label|$kind', () => layout(halo: false));
    // Drawn in screen pixels around the tree, whatever the zoom.
    canvas
      ..save()
      ..translate(point.dx, point.dy)
      ..scale(1 / zoom);
    final at = Offset(-fill.width / 2, radius * zoom + 1);
    halo.paint(canvas, at);
    fill.paint(canvas, at);
    canvas.restore();
  }

  /// Irrigation lines in blue under the trees: the mainline thickest, then
  /// submains, then the section's branch lines along the rows.
  void _lines(Canvas canvas, _WalkGeometry geometry, WalkNetwork network) {
    void draw(List<List<GeoCoordinate>> lines, Color color, double width) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      for (final line in lines) {
        if (line.length < 2) continue;
        final path = Path();
        for (var index = 0; index < line.length; index++) {
          final point = geometry.project(
            line[index].latitude,
            line[index].longitude,
          );
          index == 0
              ? path.moveTo(point.dx, point.dy)
              : path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path, paint);
      }
    }

    draw(network.branches, irrigationLineColor.withOpacity(0.75), 1.6);
    draw(network.submains, irrigationLineColor, 2.4);
    draw(network.mains, AppColors.waterMain, 3.4);
  }

  /// Valves as blue diamonds (mainline isolation valves dark), flush valves
  /// as white rings: the hardware an inspector can spot from the aisle.
  void _valves(Canvas canvas, _WalkGeometry geometry, WalkNetwork network) {
    final outline = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (final flush in network.flushValves) {
      final point = geometry.project(flush.latitude, flush.longitude);
      canvas.drawCircle(
          point, flushValveMarkerRadius, Paint()..color = Colors.white);
      canvas.drawCircle(
        point,
        flushValveMarkerRadius,
        Paint()
          ..color = AppColors.waterMain
          ..strokeWidth = 2.2
          ..style = PaintingStyle.stroke,
      );
    }
    void diamond(GeoCoordinate at, Color fill) {
      final center = geometry.project(at.latitude, at.longitude);
      const radius = valveMarkerRadius;
      final path = Path()
        ..moveTo(center.dx, center.dy - radius)
        ..lineTo(center.dx + radius, center.dy)
        ..lineTo(center.dx, center.dy + radius)
        ..lineTo(center.dx - radius, center.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = fill);
      canvas.drawPath(path, outline);
    }

    for (final valve in network.zoneValves) {
      diamond(valve, AppColors.waterMain);
    }
    for (final valve in network.isolationValves) {
      diamond(valve, isolationValveColor);
    }
  }

  void _you(Canvas canvas, _WalkGeometry geometry, LocationFix fix) {
    const blue = AppColors.waterMain;
    final point = geometry.project(fix.latitude, fix.longitude);
    final bounds = (Offset.zero & geometry.size).deflate(8);
    final inside = bounds.contains(point);
    final shown = Offset(
      point.dx.clamp(bounds.left, bounds.right),
      point.dy.clamp(bounds.top, bounds.bottom),
    );
    if (inside) {
      canvas.drawCircle(
        point,
        math.max(fix.accuracyMeters * geometry.scale, 8),
        Paint()..color = blue.withOpacity(0.14),
      );
      canvas.drawCircle(point, 7, Paint()..color = Colors.white);
      canvas.drawCircle(point, 5, Paint()..color = blue);
    } else {
      // Off the map: a hollow marker on the edge, towards the real position.
      canvas.drawCircle(shown, 7, Paint()..color = Colors.white);
      canvas.drawCircle(
        shown,
        5.5,
        Paint()
          ..color = blue
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke,
      );
    }
  }

  void _arrow(Canvas canvas, Offset from, Offset to) {
    final paint = Paint()
      ..color = currentStationColor
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(from, to, paint);
    final angle = math.atan2(to.dy - from.dy, to.dx - from.dx);
    const head = 8.0;
    for (final turn in const <double>[-0.55, 0.55]) {
      canvas.drawLine(
        to,
        to - Offset(math.cos(angle + turn), math.sin(angle + turn)) * head,
        paint,
      );
    }
  }

  void _dashed(Canvas canvas, Offset start, Offset end, Paint paint) {
    final delta = end - start;
    final distance = delta.distance;
    if (distance == 0) return;
    final direction = delta / distance;
    for (var travelled = 0.0; travelled < distance; travelled += 7) {
      canvas.drawLine(
        start + direction * travelled,
        start + direction * math.min(travelled + 3.5, distance),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WalkPainter oldDelegate) {
    Diag.hit('walk.shouldRepaint');
    return _shouldRepaint(oldDelegate);
  }

  bool _shouldRepaint(_WalkPainter oldDelegate) =>
      oldDelegate.walk != walk ||
      oldDelegate.marks != marks ||
      oldDelegate.currentStation != currentStation ||
      oldDelegate.fix != fix ||
      oldDelegate.network != network ||
      oldDelegate.selectedTreeId != selectedTreeId ||
      oldDelegate.treeColors != treeColors ||
      oldDelegate.rotation != rotation ||
      oldDelegate.follow != follow ||
      !setEquals(oldDelegate.currentIssueTreeIds, currentIssueTreeIds) ||
      oldDelegate.zoom != zoom;
}

/// Colour key for [InspectionWalkMap].
class InspectionWalkMapLegend extends StatelessWidget {
  const InspectionWalkMapLegend({
    this.showYou = false,
    this.showNetwork = false,
    super.key,
  });

  final bool showYou;
  final bool showNetwork;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: <Widget>[
        _LegendDot(
          color: currentStationColor,
          label: l10n.inspectionMapLegendCurrent,
        ),
        _LegendDot(color: AppColors.green, label: l10n.inspectionMapLegendDone),
        _LegendDot(
            color: AppColors.issue, label: l10n.inspectionMapLegendIssue),
        _LegendDot(
          color: AppColors.muted.withOpacity(0.4),
          label: l10n.inspectionMapLegendPending,
        ),
        if (showYou)
          _LegendDot(
            color: AppColors.waterMain,
            label: l10n.inspectionMapLegendYou,
          ),
        if (showNetwork) ...<Widget>[
          _LegendItem(
            marker: Container(
              width: 18,
              height: 4,
              decoration: BoxDecoration(
                color: irrigationLineColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            label: l10n.inspectionMapLegendLine,
          ),
          _LegendItem(
            marker: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: AppColors.waterMain,
                  border: Border.all(color: Colors.white),
                ),
              ),
            ),
            label: l10n.inspectionMapLegendValve,
          ),
          _LegendItem(
            marker: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.waterMain, width: 2),
              ),
            ),
            label: l10n.inspectionMapLegendFlush,
          ),
        ],
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.marker, required this.label});

  final Widget marker;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(width: 18, height: 12, child: Center(child: marker)),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

/// One tree of the current station, as the full map's panel shows it.
class InspectionWalkTree {
  const InspectionWalkTree({
    required this.item,
    required this.issueCount,
  });

  final InspectionRouteItem item;

  /// Issues chosen for this tree at this station; 0 means healthy.
  final int issueCount;
}

/// What the full map needs to walk with the inspector: the walk screen's
/// live station and trees, and its own actions, so both screens always
/// agree and saving stays in one place. Listeners hear every change.
abstract class InspectionWalkControls implements Listenable {
  /// False once the walk leaves its stations (all saved, paused); the full
  /// map then closes.
  bool get walking;
  int get station;
  int get stationCount;
  Map<String, InspectionTreeMark> get marks;

  /// The current station's trees, physical left first.
  List<InspectionWalkTree> get trees;
  bool get busy;
  bool get canGoBack;

  /// Turn instructions at the start or end of an aisle.
  List<String> get turns;
  String? get error;

  Future<void> next();
  Future<void> previous();

  /// Opens the report sheet for [item], first moving to its station when
  /// that station is saved or next in line. Returns why it can't, for a
  /// tree further along the walk.
  Future<String?> report(InspectionRouteItem item);
}

/// Full-screen, zoomable [InspectionWalkMap].
///
/// With [controls] it is a second way to walk: it opens zoomed in on the
/// current station and follows it, a tap on a tree reports it, and a panel
/// shows the station's trees with previous and next. Without, it only
/// shows the walk.
class InspectionWalkMapPage extends StatefulWidget {
  const InspectionWalkMapPage({
    required this.walk,
    required this.marks,
    required this.currentStation,
    required this.fix,
    this.controls,
    this.network,
    this.walkUp,
    super.key,
  });

  final InspectionWalk walk;

  /// Whether the walking direction points up instead of north, shared with
  /// the walk screen; null keeps north up with no switch.
  final ValueNotifier<bool>? walkUp;

  /// Used when there are no [controls].
  final Map<String, InspectionTreeMark> marks;
  final int currentStation;
  final ValueListenable<LocationFix?> fix;
  final InspectionWalkControls? controls;
  final WalkNetwork? network;

  @override
  State<InspectionWalkMapPage> createState() => _InspectionWalkMapPageState();
}

class _InspectionWalkMapPageState extends State<InspectionWalkMapPage> {
  final _transformation = TransformationController();
  Size? _viewport;
  int? _focusedStation;
  String? _selectedTreeId;

  int get _station => widget.controls?.station ?? widget.currentStation;

  /// The map's turn for the current station and the walk-up setting.
  double get _rotation => widget.walkUp?.value ?? false
      ? widget.walk.walkUpRotation(_station) ?? 0
      : 0;
  double? _focusedRotation;

  @override
  void initState() {
    super.initState();
    widget.controls?.addListener(_onControls);
    widget.walkUp?.addListener(_onControls);
  }

  @override
  void dispose() {
    widget.controls?.removeListener(_onControls);
    widget.walkUp?.removeListener(_onControls);
    _transformation.dispose();
    super.dispose();
  }

  void _onControls() {
    if (!mounted) return;
    if (widget.controls?.walking == false) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {});
    if (_rotation != _focusedRotation) {
      // The map turned (a new aisle or the switch): open it again around
      // the station once the turned canvas is laid out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _center(_openingScale());
      });
    } else if (_station != _focusedStation) {
      _follow();
    }
  }

  double _openingScale() {
    final viewport = _viewport;
    if (viewport == null) return 1;
    final trees = InspectionWalkMap.treesRect(
        widget.walk, viewport, widget.network, _rotation);
    final metre = _WalkGeometry(widget.walk, viewport,
            network: widget.network, rotation: _rotation)
        .scale;
    // Close enough that tree numbers show, and the trees fill the screen's
    // other side too, mostly.
    return <double>[
      viewport.height * 0.9 / trees.height,
      viewport.width * 0.9 / trees.width,
      _treeNumberGap / (8 * metre),
    ].reduce(math.max).clamp(1.0, 3.0);
  }

  /// Opens zoomed in so the section fills most of the height, centred on
  /// the current station.
  void _focusFirst(Size viewport) {
    if (widget.controls == null || _viewport == viewport) return;
    final first = _viewport == null;
    _viewport = viewport;
    final scale = _openingScale();
    // The first time the viewer isn't built yet; after that (a rotation) it
    // listens to the controller, so wait for the frame.
    if (first) {
      _center(scale);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _center(scale);
      });
    }
  }

  /// Keeps the current station in view when zoomed in.
  void _follow() {
    final scale = _transformation.value.getMaxScaleOnAxis();
    if (scale > 1.01) _center(scale);
    _focusedStation = _station;
  }

  void _center(double scale) {
    final viewport = _viewport;
    if (viewport == null) return;
    _focusedStation = _station;
    final rotation = _focusedRotation = _rotation;
    final point = InspectionWalkMap.stationPoint(
      widget.walk,
      viewport,
      _station,
      widget.network,
      rotation,
    );
    if (point == null) return;
    // Centre the station, but never past the trees: no empty band shows
    // while the trees are bigger than the screen, else they're centred.
    final trees = InspectionWalkMap.treesRect(
        widget.walk, viewport, widget.network, rotation);
    double axis(double view, double at, double min, double max) {
      if ((max - min) * scale <= view) {
        return view / 2 - (min + max) / 2 * scale;
      }
      return (view / 2 - at * scale).clamp(view - max * scale, -min * scale);
    }

    final dx = axis(viewport.width, point.dx, trees.left, trees.right);
    final dy = axis(viewport.height, point.dy, trees.top, trees.bottom);
    _transformation.value = Matrix4.identity()
      ..translate(dx, dy)
      ..scale(scale);
  }

  Future<void> _report(InspectionRouteItem item) async {
    final controls = widget.controls;
    if (controls == null || controls.busy) return;
    setState(() => _selectedTreeId = item.treeId);
    final blocked = await controls.report(item);
    if (!mounted) return;
    setState(() => _selectedTreeId = null);
    if (blocked != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(blocked)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final walk = widget.walk;
    final controls = widget.controls;
    final currentStation = _station;
    final walkUp = widget.walkUp;
    final rotation = _rotation;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.inspectionMapTitle),
        actions: <Widget>[
          if (walkUp != null)
            IconButton(
              key: const Key('inspection-map-orientation'),
              tooltip: walkUp.value
                  ? l10n.inspectionMapNorthUp
                  : l10n.inspectionMapWalkUp,
              isSelected: walkUp.value,
              onPressed: () => walkUp.value = !walkUp.value,
              icon: const Icon(Icons.explore_outlined),
              selectedIcon: const Icon(Icons.navigation),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: ClipRect(
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          _focusFirst(constraints.biggest);
                          return InteractiveViewer(
                            key: const Key('inspection-walk-map-viewer'),
                            transformationController: _transformation,
                            maxScale: 8,
                            child: ValueListenableBuilder<LocationFix?>(
                              valueListenable: widget.fix,
                              builder: (context, fix, _) => InspectionWalkMap(
                                key: const Key('inspection-walk-map-full'),
                                walk: walk,
                                marks: controls?.marks ?? widget.marks,
                                network: widget.network,
                                currentStation: currentStation,
                                fix: fix,
                                selectedTreeId: _selectedTreeId,
                                rotation: rotation,
                                currentIssueTreeIds: <String>{
                                  for (final tree in controls?.trees ??
                                      const <InspectionWalkTree>[])
                                    if (tree.issueCount > 0) tree.item.treeId,
                                },
                                semanticsLabel: l10n.inspectionMapSemantics(
                                  currentStation,
                                  walk.stations.length,
                                ),
                                onTapTree: controls == null ? null : _report,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (rotation != 0)
                      PositionedDirectional(
                        top: 10,
                        end: 10,
                        child: WalkNorthArrow(rotation: rotation),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ValueListenableBuilder<LocationFix?>(
                    valueListenable: widget.fix,
                    builder: (context, fix, _) => InspectionWalkMapLegend(
                      showYou: fix != null,
                      showNetwork: widget.network != null,
                    ),
                  ),
                  if (controls != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      l10n.inspectionMapWalkHint,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            if (controls != null)
              _WalkPanel(controls: controls, onReport: _report),
          ],
        ),
      ),
    );
  }
}

/// The station's trees and the walk buttons under the full map.
class _WalkPanel extends StatelessWidget {
  const _WalkPanel({required this.controls, required this.onReport});

  final InspectionWalkControls controls;
  final ValueChanged<InspectionRouteItem> onReport;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final trees = controls.trees;
    final allHealthy = trees.every((tree) => tree.issueCount == 0);
    final error = controls.error;
    final ambient = Directionality.of(context);
    return DecoratedBox(
      key: const Key('inspection-map-panel'),
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.inspectionStation(controls.station, controls.stationCount),
              key: const Key('inspection-map-station'),
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (controls.turns.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Container(
                key: const Key('inspection-map-turn'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.softGreen,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(Icons.u_turn_left, color: AppColors.green),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        controls.turns.join('\n'),
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            // Physical left stays on the left in Arabic, like the map.
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: <Widget>[
                  for (var index = 0;
                      index < trees.length;
                      index++) ...<Widget>[
                    if (index > 0) const SizedBox(width: 8),
                    Expanded(
                      child: Directionality(
                        textDirection: ambient,
                        child: _TreeChip(
                          tree: trees[index],
                          onTap: controls.busy
                              ? null
                              : () => onReport(trees[index].item),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (error != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(error, style: const TextStyle(color: AppColors.issue)),
            ],
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                if (controls.canGoBack) ...<Widget>[
                  OutlinedButton.icon(
                    key: const Key('inspection-map-previous'),
                    style: walkButtonStyle(context, filled: false),
                    onPressed: controls.busy ? null : controls.previous,
                    icon: const Icon(Icons.arrow_back, size: 22),
                    label: Text(l10n.commonBack),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('inspection-map-next'),
                    style: walkButtonStyle(context, filled: true),
                    onPressed: controls.busy ? null : controls.next,
                    icon: controls.busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            allHealthy ? Icons.done_all : Icons.arrow_forward,
                            size: 22,
                          ),
                    label: Text(
                      allHealthy
                          ? l10n.inspectionAllHealthyNext
                          : l10n.inspectionSaveNext,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A station tree under the full map: which side, its code and state. A
/// tap reports it.
class _TreeChip extends StatelessWidget {
  const _TreeChip({required this.tree, required this.onTap});

  final InspectionWalkTree tree;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final item = tree.item;
    final healthy = tree.issueCount == 0;
    final color = healthy ? AppColors.green : AppColors.issue;
    return OutlinedButton(
      key: Key('inspection-map-tree-${item.treeId}'),
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            switch (item.side) {
              InspectionRouteSide.left => Icons.west,
              InspectionRouteSide.right => Icons.east,
              InspectionRouteSide.single => Icons.north,
            },
            size: 16,
            color: AppColors.green,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    item.treeCode,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  healthy
                      ? l10n.inspectionHealthy
                      : l10n.inspectionIssueCount(tree.issueCount),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            healthy ? Icons.add_circle_outline : Icons.report_problem_outlined,
            size: 20,
            color: color,
          ),
        ],
      ),
    );
  }
}
