import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_offshoots_card.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/offshoot_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/font_coverage.dart';

class _Offshoots implements TreeRecordRepository {
  _Offshoots(this.counts);

  final Map<String, TreeOffshootCount> counts;

  @override
  Future<Map<String, TreeOffshootCount>> farmOffshoots(String farmId) async =>
      counts;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// The owner's offshoots card (OFFSHOOTS_DASHBOARD_PLAN.md) on a phone, in
/// both languages: six sections, some counted, one not at all.
void main() {
  setUpAll(() async {
    for (final (family, asset) in <(String, String)>[
      ('Inter', 'assets/fonts/Inter-Variable.ttf'),
      ('LibreBaskerville', 'assets/fonts/LibreBaskerville-Variable.ttf'),
      ('NotoSansArabic', 'assets/fonts/NotoSansArabic-Variable.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ('AwfIcons', 'assets/fonts/AwfIcons.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
  });

  const stamp = '2026-08-29T00:00:00.000Z';
  const codes = <String>['A', 'B', 'C', 'D', 'F', 'G'];
  final hierarchy = FarmHierarchy(
    farmId: 'farm',
    sections: <FarmSection>[
      for (final (index, code) in codes.indexed)
        FarmSection.fromJson(<String, Object?>{
          'id': 'section-$code',
          'farm_id': 'farm',
          'code': code,
          'name': 'Section $code',
          'sort_order': index,
          'is_active': true,
          'created_at': stamp,
          'updated_at': stamp,
        }),
    ],
    zones: const <IrrigationZone>[],
    trees: <FarmTreeRecord>[
      for (final code in codes)
        for (var n = 0; n < 40; n++)
          FarmTreeRecord.fromJson(<String, Object?>{
            'id': 'tree-$code-$n',
            'farm_id': 'farm',
            'section_id': 'section-$code',
            'tree_code': 'TREE-$code-$n',
            'health_status': 'healthy',
            'type': 'medjool',
            'is_active': true,
            'created_at': stamp,
            'updated_at': stamp,
          }),
    ],
  );
  // A counted in full, B half, C a few, D none; F and G a little.
  final counted = <String, int>{'A': 40, 'B': 20, 'C': 6, 'F': 3, 'G': 10};
  final counts = <String, TreeOffshootCount>{
    for (final entry in counted.entries)
      for (var n = 0; n < entry.value; n++)
        'tree-${entry.key}-$n': TreeOffshootCount(
          count: n % 4,
          countedAt: DateTime(2026, 10, 22, 10),
        ),
  };

  for (final language in <String>['en', 'ar']) {
    testWidgets('offshoots card, $language', (tester) async {
      tester.view.physicalSize = const Size(390, 520);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = OffshootController(
        repository: _Offshoots(counts),
        farmId: 'farm',
      );
      addTearDown(controller.dispose);
      await controller.load();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: OffshootsCard(
              controller: controller,
              hierarchy: hierarchy,
              sectionId: null,
              now: DateTime(2026, 10, 24, 9),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(textsWithoutBundledFont(tester), isEmpty);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../goldens/offshoots_card_${language}_390.png'),
      );
    });
  }
}
