import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:al_wahat_farm_flutter/features/map/domain/map_projection.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Draws a small tile with the map's kinds of shapes, so the browser sets up
/// its picture-to-image surface and drawing programs before the map needs a
/// tile: done the first time a map opens, it froze the screen for about
/// 1.4 s on a budget phone (2026-10-23). Only where tiles are used.
Future<void> warmTileDrawing() async {
  if (!TiledMapLayer.usedHere) return;
  const pixels = TiledMapLayer.tilePixels + 2 * TiledMapLayer.tilePadding;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(const Rect.fromLTWH(0, 0, 64, 64),
        Paint()..color = const Color(0xFFEFE6D2))
    ..drawPath(
      Path()
        ..moveTo(4, 4)
        ..lineTo(60, 10)
        ..lineTo(30, 60)
        ..close(),
      Paint()..color = const Color(0x99DDE2BB),
    )
    ..drawPath(
      Path()
        ..moveTo(4, 30)
        ..lineTo(60, 34),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xCC2E7D32),
    )
    ..drawRawPoints(
      ui.PointMode.lines,
      Float32List.fromList(<double>[2, 50, 30, 50, 34, 50, 62, 50]),
      Paint()
        ..strokeWidth = 1
        ..color = const Color(0xFF5D8AA8),
    )
    ..drawRawPoints(
      ui.PointMode.points,
      Float32List.fromList(<double>[10, 10, 20, 20, 30, 30]),
      Paint()
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF2E7D32),
    )
    ..drawRawPoints(
      ui.PointMode.points,
      Float32List.fromList(<double>[40, 10]),
      Paint()
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.square
        ..color = const Color(0xFF1565C0),
    )
    ..saveLayer(null, Paint())
    ..drawRawPoints(
      ui.PointMode.points,
      Float32List.fromList(<double>[10, 10]),
      Paint()
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFFFFF),
    )
    ..drawRawPoints(
      ui.PointMode.points,
      Float32List.fromList(<double>[10, 10]),
      Paint()
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..blendMode = BlendMode.clear,
    )
    ..restore()
    ..drawCircle(
        const Offset(50, 50), 4, Paint()..color = const Color(0xFFB71C1C))
    ..drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(36, 36, 20, 14), const Radius.circular(4)),
      Paint()..color = const Color(0xFFFFFAF0),
    );
  // Labels as the map draws them (section cards, tree numbers), and a layer
  // as large as a tile.
  for (final (text, size, weight) in <(String, double, FontWeight)>[
    ('B', 13, FontWeight.w900),
    ('330', 7, FontWeight.w700),
    ('23', 9, FontWeight.w700),
  ]) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: const Color(0xFF2E5E3A),
          fontFamilyFallback: const <String>['Roboto'],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(8, size * 3));
    painter.dispose();
  }
  canvas
    ..saveLayer(null, Paint()..color = const Color(0xE6FFFFFF))
    ..drawRawPoints(
      ui.PointMode.points,
      Float32List.fromList(<double>[60, 60]),
      Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFFFFF),
    )
    ..restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(pixels, pixels);
  picture.dispose();
  image.dispose();
}

/// The farm map drawn into image tiles, so a drag only moves images.
///
/// On the web (CanvasKit, Flutter 3.13) nothing caches what was drawn: the
/// map's picture, about 5,000 dots, was replayed on every frame of a drag.
/// On a budget phone (OPPO CPH2641, Snapdragon 662) that dragged at about
/// 30 fps; the same map as an image dragged at 58 (2026-10-23).
///
/// Tiles are drawn at the camera's exact scale, and placed on whole screen
/// pixels, so they are as sharp as the live drawing. They are drawn only
/// while the map rests: a tile mid-pinch made zooming stutter
/// (2026-10-23). Moving, the map shows the tiles it has, scaled, or else
/// draws live, so nothing is ever blank. At rest, missing tiles are drawn
/// one per frame, nearest the middle of the view first, then a ring just
/// outside it so a drag rarely meets a gap. Anything that changes the
/// drawing (selection, layers, issues) redraws the tiles.
///
/// Used on Android browsers only ([usedHere]): iPhones and computers drew
/// the map live smoothly, and copying a tile out of the GPU is slow in
/// Safari, which made zooming lag on an iPhone (owner, 2026-10-23).
class TiledMapLayer extends StatefulWidget {
  const TiledMapLayer({
    required this.painter,
    required this.transformation,
    required this.viewport,
    this.enabled,
    super.key,
  });

  /// Whether this device draws the map from tiles: the web on Android.
  static bool get usedHere =>
      kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final FarmMapPainter painter;

  /// The map viewer's camera and the size of its window, to know which
  /// tiles are on screen.
  final TransformationController transformation;
  final Size? viewport;

  /// Tiles on or off; null follows [usedHere]. Off, the painter draws live,
  /// as on iPhones, computers and native builds (and in tests).
  final bool? enabled;

  /// Tiles are this many device pixels square, plus a border of
  /// [tilePadding] drawn around them so neighbours overlap without
  /// stretching.
  static const tilePixels = 512;
  static const tilePadding = 1;

  /// The screen and a ring around it on a phone, about 30 MB.
  static const maxTiles = 30;

  /// How long the map must rest before tiles are drawn.
  static const settle = Duration(milliseconds: 250);

  @override
  State<TiledMapLayer> createState() => _TiledMapLayerState();
}

/// One tile: drawn at camera [scale] (screen points per map unit) from the
/// map drawn with markers sized for [look] (the painter's zoom step).
@immutable
class _TileKey {
  const _TileKey(this.scale, this.look, this.x, this.y);

  final double scale;
  final double look;
  final int x;
  final int y;

  @override
  bool operator ==(Object other) =>
      other is _TileKey &&
      other.scale == scale &&
      other.look == look &&
      other.x == x &&
      other.y == y;

  @override
  int get hashCode => Object.hash(scale, look, x, y);

  /// Image pixels per map unit.
  double pixelsPerUnit(double ratio) => scale * ratio;

  /// The map area the tile stands for, without its border.
  Rect area(double ratio) {
    final side = TiledMapLayer.tilePixels / pixelsPerUnit(ratio);
    return Rect.fromLTWH(x * side, y * side, side, side);
  }

  /// The map area its image covers, border included.
  Rect covered(double ratio) =>
      area(ratio).inflate(TiledMapLayer.tilePadding / pixelsPerUnit(ratio));

  /// The image pixels showing map area [rect].
  Rect source(Rect rect, double ratio) {
    final from = covered(ratio).topLeft;
    final perUnit = pixelsPerUnit(ratio);
    return Rect.fromLTWH(
      (rect.left - from.dx) * perUnit,
      (rect.top - from.dy) * perUnit,
      rect.width * perUnit,
      rect.height * perUnit,
    );
  }
}

class _TiledMapLayerState extends State<TiledMapLayer> {
  /// Tiles of the current drawing, least recently used first.
  final _tiles = <_TileKey, ui.Image>{};

  /// The whole map recorded once per look, for drawing tiles and for the
  /// live fallback.
  final _pictures = <double, ui.Picture>{};

  /// Repaints the layer when a tile arrives or the tile scale settles.
  final _changed = ValueNotifier<int>(0);

  /// Bumped whenever the drawing changes; a tile drawn for an older one is
  /// thrown away.
  int _generation = 0;
  List<_TileKey> _wanted = const <_TileKey>[];
  bool _drawing = false;
  bool _disposed = false;
  double _ratio = 1;

  /// The camera scale tiles are drawn at; follows the camera once a pinch
  /// rests for [TiledMapLayer.settle].
  double? _tileScale;
  Timer? _settle;

  /// When the camera last moved (a drag or a pinch); no tile is drawn until
  /// it has rested for [TiledMapLayer.settle].
  DateTime _lastMove = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _moving =>
      DateTime.now().difference(_lastMove) < TiledMapLayer.settle;

  @override
  void initState() {
    super.initState();
    widget.transformation.addListener(_onCamera);
  }

  @override
  void didUpdateWidget(TiledMapLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transformation != widget.transformation) {
      oldWidget.transformation.removeListener(_onCamera);
      widget.transformation.addListener(_onCamera);
    }
    if (widget.painter.drawsDifferentlyFrom(oldWidget.painter)) _invalidate();
  }

  @override
  void dispose() {
    _disposed = true;
    _settle?.cancel();
    widget.transformation.removeListener(_onCamera);
    _invalidate();
    _changed.dispose();
    super.dispose();
  }

  void _onCamera() {
    _lastMove = DateTime.now();
    final scale = widget.transformation.value.getMaxScaleOnAxis();
    final current = _tileScale;
    if (current == null) {
      _tileScale = scale;
      return;
    }
    // A drag keeps the scale; float noise is not a pinch.
    if ((scale / current - 1).abs() < 1e-4) {
      _settle?.cancel();
      return;
    }
    _settle?.cancel();
    _settle = Timer(TiledMapLayer.settle, () {
      if (_disposed) return;
      _tileScale = widget.transformation.value.getMaxScaleOnAxis();
      _changed.value++;
    });
  }

  void _invalidate() {
    _generation++;
    for (final image in _tiles.values) {
      image.dispose();
    }
    _tiles.clear();
    for (final picture in _pictures.values) {
      picture.dispose();
    }
    _pictures.clear();
  }

  /// The whole map with today's marker sizes, recorded once; the one
  /// before stays for [_fallback].
  ui.Picture get _picture => _pictures.putIfAbsent(widget.painter.zoom, () {
        while (_pictures.length > 1) {
          _pictures.remove(_pictures.keys.first)!.dispose();
        }
        final recorder = ui.PictureRecorder();
        widget.painter.paint(Canvas(recorder), MapProjection.canvasSize);
        return recorder.endRecording();
      });

  /// The map drawn live where no tile covers: while moving, an earlier
  /// recording rather than a new one mid-pinch (markers a step off for a
  /// moment).
  ui.Picture get _fallback {
    final current = _pictures[widget.painter.zoom];
    if (current != null) return current;
    if (_moving && _pictures.isNotEmpty) return _pictures.values.last;
    return _picture;
  }

  /// Called while painting with the tiles the view needs, nearest first.
  void _want(List<_TileKey> wanted) {
    _wanted = wanted;
    if (_drawing || wanted.isEmpty) return;
    _drawing = true;
    SchedulerBinding.instance.addPostFrameCallback((_) => _drawNext());
  }

  bool _current(_TileKey key) =>
      key.scale == _tileScale && key.look == widget.painter.zoom;

  /// Draws one missing tile, then waits for a frame before the next, so a
  /// burst of tiles never freezes a drag.
  Future<void> _drawNext() async {
    while (!_disposed) {
      // Never while the map moves: wait until it rests.
      if (_moving) {
        await Future<void>.delayed(
          TiledMapLayer.settle - DateTime.now().difference(_lastMove),
        );
        continue;
      }
      // A tile asked for before the scale or look changed is not needed.
      final key = _wanted
          .where((key) => _current(key) && !_tiles.containsKey(key))
          .firstOrNull;
      if (key == null) break;
      final generation = _generation;
      final image = await _drawTile(key);
      if (_disposed || generation != _generation) {
        image.dispose();
        continue;
      }
      _tiles[key] = image;
      while (_tiles.length > TiledMapLayer.maxTiles) {
        _tiles.remove(_tiles.keys.first)!.dispose();
      }
      _changed.value++;
      await SchedulerBinding.instance.endOfFrame;
    }
    _drawing = false;
  }

  Future<ui.Image> _drawTile(_TileKey key) async {
    final covered = key.covered(_ratio);
    const pixels = TiledMapLayer.tilePixels + 2 * TiledMapLayer.tilePadding;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(key.pixelsPerUnit(_ratio))
      ..translate(-covered.left, -covered.top)
      ..clipRect(covered);
    // Only what the tile shows, so it costs a tile's worth, not the farm's.
    widget.painter.paintArea(canvas, MapProjection.canvasSize, covered);
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(pixels, pixels);
    } finally {
      picture.dispose();
    }
  }

  ui.Image? _tile(_TileKey key) {
    final image = _tiles.remove(key);
    if (image != null) _tiles[key] = image; // most recently used
    return image;
  }

  @override
  Widget build(BuildContext context) {
    final viewport = widget.viewport;
    if (!(widget.enabled ?? TiledMapLayer.usedHere) || viewport == null) {
      return CustomPaint(
        size: MapProjection.canvasSize,
        painter: widget.painter,
      );
    }
    _ratio = MediaQuery.devicePixelRatioOf(context);
    _tileScale ??= widget.transformation.value.getMaxScaleOnAxis();
    return CustomPaint(
      size: MapProjection.canvasSize,
      painter: _TilesPainter(
        state: this,
        mapPainter: widget.painter,
        viewport: viewport,
        transformation: widget.transformation,
        repaint: Listenable.merge(
          <Listenable>[widget.transformation, _changed],
        ),
      ),
    );
  }
}

class _TilesPainter extends CustomPainter {
  _TilesPainter({
    required this.state,
    required this.mapPainter,
    required this.viewport,
    required this.transformation,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final _TiledMapLayerState state;
  final FarmMapPainter mapPainter;
  final Size viewport;
  final TransformationController transformation;

  @override
  void paint(Canvas canvas, Size size) {
    final ratio = state._ratio;
    final tileScale = state._tileScale!;
    final look = mapPainter.zoom;
    final camera = transformation.value;
    final inverse = Matrix4.tryInvert(camera);
    final bounds = Offset.zero & size;
    final view = inverse == null
        ? bounds
        : MatrixUtils.transformRect(inverse, Offset.zero & viewport)
            .intersect(bounds);
    if (view.isEmpty) return;
    final side = TiledMapLayer.tilePixels / (tileScale * ratio);
    final center = view.center;
    List<_TileKey> keysIn(Rect area) => <_TileKey>[
          for (var y = (area.top / side).floor(); y * side < area.bottom; y++)
            for (var x = (area.left / side).floor(); x * side < area.right; x++)
              _TileKey(tileScale, look, x, y),
        ]..sort((a, b) =>
            _distance(a, side, center).compareTo(_distance(b, side, center)));
    final keys = keysIn(view);
    // Drawn ahead at rest, as far as the cache allows.
    final ring = keysIn(view.inflate(side * 0.75).intersect(bounds))
        .where((key) => !keys.contains(key))
        .take(math.max(0, TiledMapLayer.maxTiles - 4 - keys.length));

    // At the tiles' own scale, move them onto whole screen pixels: the
    // camera's offset can fall between pixels, which would blur them.
    final cameraScale = camera.getMaxScaleOnAxis();
    final aligned = (cameraScale / tileScale - 1).abs() < 1e-4;
    final shift = aligned
        ? Offset(
              _fraction(camera.storage[12] * ratio),
              _fraction(camera.storage[13] * ratio),
            ) /
            (cameraScale * ratio)
        : Offset.zero;

    final missing = Path();
    var anyMissing = false;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (final key in keys) {
      final rect = key.area(ratio);
      // Half a device pixel of overlap, from each tile's own border, hides
      // seams between tiles.
      final target = rect.inflate(0.5 / (tileScale * ratio));
      final tile = state._tile(key);
      if (tile != null) {
        canvas.drawImageRect(
          tile,
          key.source(target, ratio),
          target.shift(-shift),
          paint,
        );
      } else if (_olderTile(key, target) case (final image, final source)) {
        canvas.drawImageRect(image, source, target, paint);
      } else {
        missing.addRect(rect);
        anyMissing = true;
      }
    }
    if (anyMissing) {
      canvas
        ..save()
        ..clipPath(missing, doAntiAlias: false)
        ..drawPicture(state._fallback)
        ..restore();
    }
    state._want(<_TileKey>[...keys, ...ring]);
  }

  /// How far [value] is past the nearest whole number (-0.5 to 0.5).
  static double _fraction(double value) => value - value.roundToDouble();

  /// A tile of another scale or look covering [rect], scaled, while this
  /// one is drawn; null when there is none.
  (ui.Image, Rect)? _olderTile(_TileKey key, Rect rect) {
    final ratio = state._ratio;
    for (final MapEntry(key: old, value: image) in state._tiles.entries) {
      if (old == key || !_contains(old.covered(ratio), rect)) continue;
      return (image, old.source(rect, ratio));
    }
    return null;
  }

  static bool _contains(Rect outer, Rect inner) =>
      outer.left <= inner.left + 1e-6 &&
      outer.top <= inner.top + 1e-6 &&
      outer.right >= inner.right - 1e-6 &&
      outer.bottom >= inner.bottom - 1e-6;

  static double _distance(_TileKey key, double side, Offset center) {
    final dx = (key.x + 0.5) * side - center.dx;
    final dy = (key.y + 0.5) * side - center.dy;
    return math.sqrt(dx * dx + dy * dy);
  }

  @override
  bool shouldRepaint(covariant _TilesPainter oldDelegate) =>
      oldDelegate.mapPainter.shouldRepaint(mapPainter) ||
      oldDelegate.viewport != viewport;

  @override
  SemanticsBuilderCallback? get semanticsBuilder => mapPainter.semanticsBuilder;

  @override
  bool shouldRebuildSemantics(covariant _TilesPainter oldDelegate) =>
      mapPainter.shouldRebuildSemantics(oldDelegate.mapPainter);
}
