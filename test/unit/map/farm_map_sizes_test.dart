import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:flutter_test/flutter_test.dart';

/// MAP_CLARITY_PLAN.md M1: markers are sized on screen, so zooming in opens
/// space between trees instead of enlarging everything.
void main() {
  // About 9 canvas units between palms, as on the farm map.
  const gap = 9.0;
  FarmMapSizes at(double zoom) => FarmMapSizes(zoom: zoom, treeGap: gap);

  test('close in, a tree keeps the same size on screen', () {
    for (final zoom in <double>[4, 6, 8]) {
      expect(at(zoom).treeRadius * zoom, closeTo(9, 1e-9));
      expect(at(zoom).valveRadius * zoom, closeTo(6, 1e-9));
    }
  });

  // From the whole-farm view on a phone (about 0.5) inwards; further out
  // trees are under 3 px apart and read as a texture.
  test('trees never touch: the gap stays at least 30% of the spacing', () {
    for (final zoom in <double>[0.5, 1, 2, 3, 5, 8]) {
      final sizes = at(zoom);
      final free = gap - 2 * sizes.treeRadius;
      expect(free / gap, greaterThanOrEqualTo(0.3), reason: 'zoom $zoom');
    }
  });

  test('zooming in opens space between trees on screen', () {
    double freePixels(double zoom) =>
        (gap - 2 * at(zoom).treeRadius) * zoom;
    expect(freePixels(8), greaterThan(freePixels(4)));
    expect(freePixels(4), greaterThan(freePixels(2)));
  });

  test('lines stop growing on screen', () {
    expect(at(8).stroke(3, 4) * 8, closeTo(4, 1e-9));
    expect(at(0.5).stroke(3, 4), 3);
  });

  test('section cards keep 44 px close in and hide when trees are far apart',
      () {
    expect(44 * at(2).labelScale * 2, closeTo(44, 1e-9));
    expect(at(0.5).labelScale, 1);
    expect(at(2).showSectionLabels, isTrue);
    expect(at(4).showSectionLabels, isFalse);
  });

  test('zoom is redrawn in 25% steps', () {
    expect(FarmMapSizes.step(1), 1);
    expect(FarmMapSizes.step(1.1), 1);
    expect(FarmMapSizes.step(1.2), 1.25);
    expect(FarmMapSizes.step(8), closeTo(7.45, 0.01));
  });

  test('issue numbers show only once the dot is big enough to read', () {
    expect(at(0.5).showIssueCounts, isFalse);
    expect(at(2).showIssueCounts, isFalse);
    expect(at(3).showIssueCounts, isTrue);
    expect(at(3).issueTreeRadius, greaterThan(at(3).treeRadius));
  });

  test('planned pits are tiny next to trees', () {
    for (final zoom in <double>[0.5, 2, 8]) {
      expect(at(zoom).plannedPitRadius, lessThan(at(zoom).treeRadius / 2));
    }
    expect(at(8).plannedPitRadius * 8, closeTo(2.5, 1e-9));
  });

  test('tree numbers show only close in, from the label code', () {
    expect(at(3).showTreeNumbers, isFalse);
    expect(at(5).showTreeNumbers, isTrue);
    expect(FarmMapPainter.treeLabelNumber('TREE-B-023'), '23');
    expect(FarmMapPainter.treeLabelNumber('TREE-A-001'), '1');
    expect(FarmMapPainter.treeLabelNumber('odd'), isNull);
  });
}
