import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/tree_identity.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_detail_sheet.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Offshoot and tree issue history plan (2026-12-27): the tree sheet lists
/// every offshoot count with its change and where it came from.
void main() {
  const tree = TreeIdentity(
    id: 'tree-id',
    code: 'TREE-B-014',
    sectionCode: 'B',
    healthStatus: 'healthy',
    type: 'date_palm',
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
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  final history = TreeOffshootHistory(<TreeOffshootEntry>[
    TreeOffshootEntry(
      id: 'first',
      count: 2,
      countedAt: DateTime.utc(2026, 10, 21, 9),
      countedByName: 'Mohammed',
      sessionId: 'session-1',
      sectionCode: 'B',
    ),
    TreeOffshootEntry(
      id: 'second',
      count: 4,
      countedAt: DateTime.utc(2026, 12, 3, 9),
      countedByName: 'Mohammed',
    ),
    TreeOffshootEntry(
      id: 'third',
      count: 6,
      countedAt: DateTime.utc(2026, 12, 27, 9),
      countedByName: 'Mohammed',
      sessionId: 'session-2',
      sectionCode: 'B',
    ),
  ]);

  testWidgets('every count shows with its change, source and a chart',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      loadOffshoots: () async => TreeOffshootCount(
        count: 6,
        countedAt: DateTime.utc(2026, 12, 27, 9),
      ),
      loadOffshootHistory: () async => history,
    )));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tree-offshoot-history')), findsOneWidget);
    expect(find.byKey(const Key('tree-offshoot-chart')), findsOneWidget);
    expect(find.byKey(const Key('tree-offshoot-entry-third')), findsOneWidget);
    expect(find.textContaining('+2 since Dec 3'), findsOneWidget);
    expect(find.textContaining('+2 since Oct 21'), findsOneWidget);
    expect(
      find.text('Inspection of section B · Mohammed'),
      findsNWidgets(2),
    );
    expect(find.text('Edit form · Mohammed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one count shows no chart and no change', (tester) async {
    tall(tester);
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      loadOffshootHistory: () async => TreeOffshootHistory(
        <TreeOffshootEntry>[history.entries.last],
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tree-offshoot-chart')), findsNothing);
    expect(find.textContaining('since'), findsNothing);
  });

  testWidgets('a failed load offers a retry, then shows the history',
      (tester) async {
    tall(tester);
    var calls = 0;
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      loadOffshootHistory: () async {
        calls++;
        if (calls == 1) throw StateError('offline');
        return history;
      },
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tree-offshoot-history-retry')));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byKey(const Key('tree-offshoot-entry-first')), findsOneWidget);
  });

  testWidgets('no history loader hides the section (not the owner)',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tree-offshoot-history')), findsNothing);
  });

  testWidgets('reads right to left in Arabic', (tester) async {
    tall(tester);
    await tester.pumpWidget(app(
      TreeDetailSheet(
        tree: tree,
        onReportIssue: () {},
        loadOffshootHistory: () async => history,
      ),
      locale: const Locale('ar'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('سجل الفسائل'), findsOneWidget);
    expect(find.byKey(const Key('tree-offshoot-chart')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
