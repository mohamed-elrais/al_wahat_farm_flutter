import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/issue_workspace.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/tree_identity.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_detail_sheet.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/font_coverage.dart';

/// TREE_EDIT_PLAN.md E3: the tree sheet shows health, grade and offshoots;
/// changes go through its Edit form.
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

  Future<TreeOffshootCount?> lastCount() async =>
      TreeOffshootCount(count: 4, countedAt: DateTime.utc(2026, 9, 20, 9));

  TreeIssueSummary issue(TreeIssueType type) => TreeIssueSummary(
        id: 'issue-${type.name}',
        farmId: 'farm-id',
        treeId: tree.id,
        treeCode: tree.code,
        sectionId: 'section-id',
        sectionCode: tree.sectionCode,
        type: type,
        severity: IssueSeverity.high,
        status: TreeIssueStatus.open,
        reportedAt: DateTime.utc(2026, 10, 20),
        activeIssueCount: 1,
        isClaimed: false,
        claimedByCurrentUser: false,
        canViewDetails: true,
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

  Future<void> loadFonts() async {
    for (final (family, asset) in <(String, String)>[
      ('Inter', 'assets/fonts/Inter-Variable.ttf'),
      ('LibreBaskerville', 'assets/fonts/LibreBaskerville-Variable.ttf'),
      ('NotoSansArabic', 'assets/fonts/NotoSansArabic-Variable.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ('AwfIcons', 'assets/fonts/AwfIcons.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
  }

  Finder healthValue(String text) => find.descendant(
        of: find.byType(TreeDetailContent),
        matching: find.text(text),
      );

  testWidgets('the sheet only shows: no pickers, no Edit without the right',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
    )));
    await tester.pumpAndSettle();
    expect(find.text('Average'), findsOneWidget);
    expect(find.text('Graded Oct 1, 2026'), findsOneWidget);
    expect(find.byType(TreeGradePicker), findsNothing);
    expect(find.byType(OffshootStepper), findsNothing);
    expect(find.byKey(const Key('tree-edit')), findsNothing);
    // No offshoots for anyone but the owner.
    expect(find.byKey(const Key('tree-offshoots')), findsNothing);
  });

  testWidgets('an engineer edits health and grade with one Save',
      (tester) async {
    tall(tester);
    final edits = <TreeEdit>[];
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      onEdit: (edit) async => edits.add(edit),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tree-edit')));
    await tester.pumpAndSettle();
    expect(find.text('Edit TREE-G-014'), findsOneWidget);
    expect(textsWithoutBundledFont(tester), isEmpty);
    // Every health status; offshoots are the owner's.
    for (final health in TreeEditScreen.healthChoices) {
      expect(
        find.byKey(Key('tree-edit-health-${health.name}')),
        findsOneWidget,
      );
    }
    expect(find.byType(OffshootStepper), findsNothing);
    final save = find.byKey(const Key('tree-edit-save'));
    expect(tester.widget<ButtonStyleButton>(save).enabled, isFalse);

    await tester.tap(find.byKey(const Key('tree-edit-health-stunted')));
    await tester.pump();
    expect(
      tester.widget<OptionTile>(
          find.byKey(const Key('tree-edit-health-stunted'))).selected,
      isTrue,
    );
    await tester.ensureVisible(find.byKey(const Key('tree-grade-excellent')));
    await tester.tap(find.byKey(const Key('tree-grade-excellent')));
    await tester.pump();
    // No open health issues, no warning.
    expect(find.byKey(const Key('tree-edit-health-warning')), findsNothing);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(edits, hasLength(1));
    expect(edits.single.health, TreeHealthStatus.stunted);
    expect(edits.single.grade, TreeGrade.excellent);
    expect(edits.single.offshoots, isNull);
    // Back on the sheet, which shows the change at once.
    expect(find.byType(TreeEditScreen), findsNothing);
    expect(healthValue('Stunted'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('tree-grade-value')),
        matching: find.text('Excellent'),
      ),
      findsOneWidget,
    );
    expect(find.text('Saved. It syncs when there is internet.'),
        findsOneWidget);
  });

  testWidgets('choosing health against open health issues warns',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: const TreeIdentity(
        id: 'tree-id',
        code: 'TREE-G-014',
        sectionCode: 'G',
        healthStatus: 'diseased',
        type: 'date_palm',
      ),
      activeIssues: <TreeIssueSummary>[
        issue(TreeIssueType.pestOrDisease),
        // Irrigation issues don't set health.
        issue(TreeIssueType.dripperProblem),
      ],
      onReportIssue: () {},
      onEdit: (_) async {},
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tree-edit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tree-edit-health-warning')), findsNothing);
    await tester.tap(find.byKey(const Key('tree-edit-health-healthy')));
    await tester.pump();
    expect(find.byKey(const Key('tree-edit-health-warning')), findsOneWidget);
    expect(
      find.text('This tree has 1 open health issue. When it changes, health '
          'follows the issues again.'),
      findsOneWidget,
    );
    // Back to its status: nothing to warn about, nothing to save.
    await tester.tap(find.byKey(const Key('tree-edit-health-diseased')));
    await tester.pump();
    expect(find.byKey(const Key('tree-edit-health-warning')), findsNothing);
    expect(
      tester
          .widget<ButtonStyleButton>(find.byKey(const Key('tree-edit-save')))
          .enabled,
      isFalse,
    );
  });

  testWidgets('the owner records offshoots from the Edit form',
      (tester) async {
    tall(tester);
    final edits = <TreeEdit>[];
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      loadOffshoots: lastCount,
      onEdit: (edit) async => edits.add(edit),
    )));
    await tester.pumpAndSettle();
    expect(find.text('4 on Sep 20, 2026'), findsOneWidget);
    expect(find.byType(OffshootStepper), findsNothing);

    await tester.tap(find.byKey(const Key('tree-edit')));
    await tester.pumpAndSettle();
    expect(find.text('Last count: 4 on Sep 20, 2026'), findsOneWidget);
    expect(find.text('Only you can see this.'), findsOneWidget);
    final count = find.byKey(const Key('tree-offshoots-count'));
    await tester.ensureVisible(count);
    expect(tester.widget<Text>(count).data, '—');
    for (var tap = 0; tap < 2; tap++) {
      await tester.tap(find.byKey(const Key('tree-offshoots-plus')));
      await tester.pump();
    }
    expect(tester.widget<Text>(count).data, '2');
    await tester.tap(find.byKey(const Key('tree-edit-save')));
    await tester.pumpAndSettle();

    expect(edits.single.offshoots, 2);
    expect(edits.single.health, isNull);
    expect(edits.single.grade, isNull);
    expect(find.textContaining('2 on '), findsOneWidget);
  });

  testWidgets('a failed save keeps the form open with the reason',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      onEdit: (_) async => throw StateError('disk full'),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tree-edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tree-edit-health-damaged')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('tree-edit-save')));
    await tester.pumpAndSettle();
    expect(find.byType(TreeEditScreen), findsOneWidget);
    expect(find.textContaining('Not saved: '), findsOneWidget);
    expect(
      tester
          .widget<ButtonStyleButton>(find.byKey(const Key('tree-edit-save')))
          .enabled,
      isTrue,
    );
  });

  testWidgets('golden: the sheet and the Edit form in Arabic', (tester) async {
    await loadFonts();
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(
      TreeDetailSheet(
        tree: tree,
        activeIssues: <TreeIssueSummary>[issue(TreeIssueType.dwarfism)],
        onReportIssue: () {},
        loadOffshoots: lastCount,
        onEdit: (_) async {},
      ),
      locale: const Locale('ar'),
    ));
    await tester.pumpAndSettle();
    expect(textsWithoutBundledFont(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../goldens/tree_grade_ar_390.png'),
    );

    await tester.tap(find.byKey(const Key('tree-edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tree-edit-health-needsMonitoring')));
    await tester.pumpAndSettle();
    expect(textsWithoutBundledFont(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../goldens/tree_edit_ar_390.png'),
    );
  });
}
