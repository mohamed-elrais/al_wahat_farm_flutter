import 'package:flutter/painting.dart';

/// Laid-out map labels, kept between paints and reused.
///
/// On the web (CanvasKit, Flutter 3.13) every [TextPainter] holds a native
/// paragraph that is only freed by garbage collection unless it is disposed.
/// Making new ones on every paint (hundreds of tree numbers, on each GPS fix
/// and pinch frame) ran an iPhone out of memory and Safari killed the page
/// (2026-10-21). Labels here are laid out once; the least recently used are
/// disposed past [capacity].
class LabelCache {
  LabelCache({this.capacity = 1500});

  final int capacity;
  final Map<String, TextPainter> _painters = <String, TextPainter>{};

  int get length => _painters.length;

  /// The painter for [key], laid out by [build] the first time.
  TextPainter get(String key, TextPainter Function() build) {
    final hit = _painters.remove(key);
    if (hit != null) {
      // Most recently used last.
      _painters[key] = hit;
      return hit;
    }
    final painter = build()..layout();
    _painters[key] = painter;
    while (_painters.length > capacity) {
      _painters.remove(_painters.keys.first)!.dispose();
    }
    return painter;
  }

  void clear() {
    for (final painter in _painters.values) {
      painter.dispose();
    }
    _painters.clear();
  }
}
