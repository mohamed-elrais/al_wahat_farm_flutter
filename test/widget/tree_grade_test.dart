import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/tree_identity.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_detail_sheet.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/font_coverage.dart';

/// TREES_AND_WALK_PLAN.md T5: grade and offshoots on the tree sheet.
void main() {
  final tree = TreeIdentity(
    id: 'tree-id',
    code: 'TREE-G-014',
    sectionCode: 'G',
    healthStatus: 'healthy',
    type: 'date_palm',
    grade: TreeGrade.average,
    gradeSetAt: DateTime.utc(2026, 10, 1, 9),
  );

  Widget app(Widget sheet, {Locale? locale}) => MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SizedBox.expand(child: sheet)),
      );

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('a manager grades the tree; the sheet shows it at once',
      (tester) async {
    tall(tester);
    final graded = <TreeGrade>[];
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      onSetGrade: (grade) async => graded.add(grade),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Average'), findsWidgets);
    expect(find.text('Graded Oct 1, 2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tree-grade-excellent')));
    await tester.pumpAndSettle();
    expect(graded, <TreeGrade>[TreeGrade.excellent]);
    expect(
      find.descendant(
        of: find.byKey(const Key('tree-grade-value')),
        matching: find.text('Excellent'),
      ),
      findsOneWidget,
    );
    expect(find.text('Grade saved. It syncs when there is internet.'),
        findsOneWidget);
    // No offshoots without the owner's callbacks.
    expect(find.byKey(const Key('tree-offshoots')), findsNothing);
  });

  testWidgets('others see the grade but no picker', (tester) async {
    tall(tester);
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: const TreeIdentity(
        id: 'tree-id',
        code: 'TREE-G-015',
        sectionCode: 'G',
        healthStatus: 'healthy',
        type: 'date_palm',
      ),
      onReportIssue: () {},
    )));
    await tester.pumpAndSettle();
    expect(find.text('Not graded'), findsOneWidget);
    expect(find.byType(TreeGradePicker), findsNothing);
  });

  testWidgets('the owner counts offshoots from the last count', (tester) async {
    tall(tester);
    final saved = <int>[];
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      loadOffshoots: () async => TreeOffshootCount(
        count: 4,
        countedAt: DateTime.utc(2026, 9, 20, 9),
      ),
      onSaveOffshoots: (count) async => saved.add(count),
    )));
    await tester.pumpAndSettle();
    expect(find.text('4 on Sep 20, 2026'), findsOneWidget);
    expect(find.text('Only you can see this.'), findsOneWidget);
    final field = find.byKey(const Key('tree-offshoots-count'));
    expect(tester.widget<TextField>(field).controller!.text, '4');

    await tester.tap(find.byKey(const Key('tree-offshoots-plus')));
    await tester.tap(find.byKey(const Key('tree-offshoots-plus')));
    await tester.tap(find.byKey(const Key('tree-offshoots-minus')));
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, '5');
    await tester.tap(find.byKey(const Key('tree-offshoots-save')));
    await tester.pumpAndSettle();
    expect(saved, <int>[5]);
    expect(find.textContaining('5 on '), findsOneWidget);
  });

  testWidgets('golden: grade and offshoots in Arabic', (tester) async {
    for (final (family, asset) in <(String, String)>[
      ('Inter', 'assets/fonts/Inter-Variable.ttf'),
      ('LibreBaskerville', 'assets/fonts/LibreBaskerville-Variable.ttf'),
      ('NotoSansArabic', 'assets/fonts/NotoSansArabic-Variable.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(
      TreeDetailSheet(
        tree: tree,
        onReportIssue: () {},
        onSetGrade: (_) async {},
        loadOffshoots: () async => TreeOffshootCount(
          count: 4,
          countedAt: DateTime.utc(2026, 9, 20, 9),
        ),
        onSaveOffshoots: (_) async {},
      ),
      locale: const Locale('ar'),
    ));
    await tester.pumpAndSettle();
    expect(textsWithoutBundledFont(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../goldens/tree_grade_ar_390.png'),
    );
  });
}
