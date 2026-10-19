import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// COLOR_BY_AND_REVIEW_PLAN.md C1: map colour-by palettes.
void main() {
  double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
  }

  for (final (name, colors) in <(String, List<Color>)>[
    ('isolation valves', MapPalettes.isolationValves),
    ('sections', MapPalettes.sections.values.toList()),
  ]) {
    test('$name: every colour is its own and stands out on the map', () {
      expect(colors.map((c) => c.value).toSet(), hasLength(colors.length));
      for (final color in colors) {
        expect(contrast(color, AppColors.card), greaterThanOrEqualTo(3),
            reason: '$color');
        expect(color, isNot(MapPalettes.notChecked));
      }
    });
  }

  test('valves ML-01 to ML-10 each get a colour; others none', () {
    expect(MapPalettes.isolationValve('IRR-IV-ML-01'),
        MapPalettes.isolationValves.first);
    expect(MapPalettes.isolationValve('IRR-IV-ML-10'),
        MapPalettes.isolationValves.last);
    expect(MapPalettes.isolationValve('IRR-IV-MOSQUE-01'), isNull);
  });

  test('all 12 map sections have a colour', () {
    for (final code in 'ABCDEFGLMNOQ'.split('')) {
      expect(MapPalettes.section(code), isNot(MapPalettes.unknown));
    }
  });
}
