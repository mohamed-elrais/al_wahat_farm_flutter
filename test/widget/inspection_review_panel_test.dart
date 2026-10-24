import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/inspections/data/inspection_repository.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_models.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_route.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/reviews/data/inspection_approval_repository.dart';
import 'package:al_wahat_farm_flutter/features/reviews/domain/inspection_review.dart';
import 'package:al_wahat_farm_flutter/features/reviews/presentation/inspection_review_panel.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// COLOR_BY_AND_REVIEW_PLAN.md R2-R3: the inspection review page.
class _Inspections implements InspectionRepository {
  _Inspections(this.details);
  final InspectionDetails details;

  @override
  Future<InspectionDetails> loadByTask(String taskId) async => details;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Approvals implements InspectionApprovalRepository {
  final calls = <Map<String, Object?>>[];

  @override
  Future<InspectionApprovalResult> approve({
    required String taskId,
    required List<InspectionIssueDecision> decisions,
    required DateTime scheduledFor,
    required String waterTitle,
    required String weedTitle,
    String? notes,
    String? opId,
  }) async {
    calls.add(approvalParameters(
      taskId: taskId,
      decisions: decisions,
      scheduledFor: scheduledFor,
      waterTitle: waterTitle,
      weedTitle: weedTitle,
      notes: notes,
    ));
    return const InspectionApprovalResult(reviewId: 'review');
  }
}

final _start = DateTime.utc(2026, 10, 19, 9, 4);

InspectionRouteItem _tree(int n) => InspectionRouteItem(
      treeId: 'tree-$n',
      treeCode: 'TREE-G-${n.toString().padLeft(3, '0')}',
      sequenceIndex: n,
      corridorIndex: 1,
      stationIndex: n,
      side: InspectionRouteSide.left,
      latitude: 30 + n * 0.0001,
      longitude: 31,
    );

InspectionDetails _details() {
  final items = <InspectionSessionItem>[
    for (var n = 1; n <= 4; n++)
      InspectionSessionItem(
        id: 'item-$n',
        sessionId: 's',
        routeItem: _tree(n),
        status: InspectionItemStatus.inspected,
        noNewIssueFound: n == 4,
      ),
  ];
  InspectionStationObservation obs(
    String id,
    int tree,
    TreeIssueType type,
    InspectionStationObservationOutcome outcome,
    IssueSeverity severity, {
    String? notes,
    String? photo,
  }) =>
      InspectionStationObservation(
        id: id,
        sessionId: 's',
        itemId: 'item-$tree',
        treeIssueId: 'issue-$id',
        type: type,
        outcome: outcome,
        observedSeverity: severity,
        severityChanged: false,
        notes: notes,
        photoStoragePath: photo,
        observedAt: _start,
      );
  return InspectionDetails(
    session: InspectionSession(
      id: 's',
      farmId: 'farm',
      sectionId: 'section-g',
      taskId: 'task',
      inspectorProfileId: 'worker',
      createdByProfileId: 'engineer',
      startingTreeId: 'tree-1',
      status: InspectionSessionStatus.submitted,
      routeVersion: 2,
      totalStations: 4,
      totalTrees: 4,
      inspectedTrees: 4,
      requiresIssuePhoto: false,
      revision: 1,
      startedAt: _start,
      submittedAt: _start.add(const Duration(minutes: 43)),
      createdAt: _start,
      updatedAt: _start,
    ),
    items: items,
    observations: <InspectionStationObservation>[
      obs('water', 1, TreeIssueType.excessIrrigation,
          InspectionStationObservationOutcome.detected, IssueSeverity.medium,
          notes: 'pooling at the base', photo: 'u/f/t/water.jpg'),
      obs('weed', 2, TreeIssueType.harmfulWeed,
          InspectionStationObservationOutcome.detected, IssueSeverity.low),
      obs('pest', 3, TreeIssueType.pestOrDisease,
          InspectionStationObservationOutcome.confirmed, IssueSeverity.urgent),
      obs('gone', 4, TreeIssueType.treeDamage,
          InspectionStationObservationOutcome.notObserved, IssueSeverity.low),
    ],
  );
}

Widget _app(Widget child, {Locale locale = const Locale('en')}) => MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  test('approval groups match the database rule', () {
    expect(ApprovalGroup.of(TreeIssueType.insufficientIrrigation),
        ApprovalGroup.water);
    expect(
        ApprovalGroup.of(TreeIssueType.excessIrrigation), ApprovalGroup.water);
    expect(ApprovalGroup.of(TreeIssueType.dripperProblem), ApprovalGroup.water);
    expect(ApprovalGroup.of(TreeIssueType.harmfulWeed), ApprovalGroup.weeds);
    for (final type in <TreeIssueType>[
      TreeIssueType.pestOrDisease,
      TreeIssueType.treeDamage,
      TreeIssueType.dwarfism,
      TreeIssueType.yellowLeaves,
      TreeIssueType.other,
    ]) {
      expect(ApprovalGroup.of(type), ApprovalGroup.health, reason: '$type');
    }
  });

  testWidgets('shows the summary, issues and what approval does; approves',
      (tester) async {
    tester.view.physicalSize = const Size(390, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final approvals = _Approvals();
    var reloaded = 0;
    await tester.pumpWidget(_app(InspectionReviewPanel(
      taskId: 'task',
      inspections: _Inspections(_details()),
      approvals: approvals,
      canApprove: true,
      today: DateTime(2026, 10, 19),
      onApproved: () async => reloaded++,
    )));
    await tester.pumpAndSettle();

    expect(find.text('1 new · 1 still there · 1 no longer seen'), findsNothing);
    expect(
        find.text('2 new · 1 still there · 1 no longer seen'), findsOneWidget);
    expect(find.text('4 of 4 trees · 4 stations'), findsOneWidget);
    expect(find.textContaining('(43 min)'), findsOneWidget);
    expect(find.text('Issues found (3)'), findsOneWidget);
    expect(find.text('No longer seen (1)'), findsOneWidget);
    expect(find.text('"pooling at the base"'), findsOneWidget);
    // Most severe first.
    final pestY = tester.getTopLeft(find.text('TREE-G-003')).dy;
    final waterY = tester.getTopLeft(find.text('TREE-G-001')).dy;
    expect(pestY, lessThan(waterY));

    expect(find.text('1 trees → one water and dripper task for all workers'),
        findsOneWidget);
    expect(
      find.text('1 trees → one weed task for all workers, then every 14 days '
          'until fixed'),
      findsOneWidget,
    );
    expect(
        find.text('1 trees → their health changes; no task'), findsOneWidget);

    // The weed was wrong; the water issue is high, not medium.
    await tester
        .tap(find.byKey(const Key('inspection-review-wrong-issue-weed')));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const Key('inspection-review-group-weeds')), findsNothing);
    await tester
        .tap(find.byKey(const Key('inspection-review-severity-issue-water')));
    await tester.pumpAndSettle();
    await tester.tap(
        find.byKey(const Key('inspection-review-severity-option-high')).last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('inspection-review-approve')));
    await tester.pumpAndSettle();
    expect(approvals.calls, hasLength(1));
    final call = approvals.calls.single;
    expect(call['p_task_id'], 'task');
    expect(call['p_scheduled_for'], '2026-10-20');
    expect(call['p_decisions'], <Map<String, Object?>>[
      {'issue_id': 'issue-weed', 'dismiss': true},
      {'issue_id': 'issue-water', 'severity': 'high'},
    ]);
    expect(call['p_water_title'], 'Water and drippers · Section ');
    expect(reloaded, 1);
    expect(
      find.text('Inspection approved. Tasks were created for the workers.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('inspection-review-approve')), findsNothing);
  });

  testWidgets('the engineer corrects an issue type, like its severity',
      (tester) async {
    tester.view.physicalSize = const Size(390, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final approvals = _Approvals();
    await tester.pumpWidget(_app(InspectionReviewPanel(
      taskId: 'task',
      inspections: _Inspections(_details()),
      approvals: approvals,
      canApprove: true,
      today: DateTime(2026, 10, 19),
      onApproved: () async {},
    )));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const Key('inspection-review-group-weeds')), findsOneWidget);

    // The "pest or disease" was really a harmful weed: the weed task grows
    // and no tree's health changes.
    await tester
        .tap(find.byKey(const Key('inspection-review-issue-type-issue-pest')));
    await tester.pumpAndSettle();
    // The tree damage type is retired and not offered.
    expect(
      find.byKey(const Key('inspection-review-issue-type-option-treeDamage')),
      findsNothing,
    );
    await tester.tap(find
        .byKey(const Key('inspection-review-issue-type-option-harmfulWeed'))
        .last);
    await tester.pumpAndSettle();
    expect(
      find.text('2 trees → one weed task for all workers, then every 14 days '
          'until fixed'),
      findsOneWidget,
    );
    expect(
        find.byKey(const Key('inspection-review-group-health')), findsNothing);
    expect(find.text('Was: Pest or disease'), findsOneWidget);

    // Back to what the inspector reported undoes it.
    await tester
        .tap(find.byKey(const Key('inspection-review-issue-type-issue-pest')));
    await tester.pumpAndSettle();
    await tester.tap(find
        .byKey(const Key('inspection-review-issue-type-option-pestOrDisease'))
        .last);
    await tester.pumpAndSettle();
    expect(find.text('Was: Pest or disease'), findsNothing);
    expect(find.byKey(const Key('inspection-review-group-health')),
        findsOneWidget);

    // Type and severity together on the water issue.
    await tester
        .tap(find.byKey(const Key('inspection-review-issue-type-issue-water')));
    await tester.pumpAndSettle();
    await tester.tap(find
        .byKey(const Key('inspection-review-issue-type-option-dripperProblem'))
        .last);
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const Key('inspection-review-severity-issue-water')));
    await tester.pumpAndSettle();
    await tester.tap(
        find.byKey(const Key('inspection-review-severity-option-high')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inspection-review-approve')));
    await tester.pumpAndSettle();
    expect(approvals.calls.single['p_decisions'], <Map<String, Object?>>[
      {
        'issue_id': 'issue-water',
        'severity': 'high',
        'type': 'clogged_dripper'
      },
    ]);
  });

  testWidgets('a type chip and a map tree filter the list', (tester) async {
    tester.view.physicalSize = const Size(390, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(InspectionReviewPanel(
      taskId: 'task',
      inspections: _Inspections(_details()),
      canApprove: false,
      onApproved: () async {},
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspection-review-approval')), findsNothing);

    await tester
        .tap(find.byKey(const Key('inspection-review-type-harmfulWeed')));
    await tester.pumpAndSettle();
    expect(find.text('TREE-G-002'), findsOneWidget);
    expect(find.text('TREE-G-001'), findsNothing);
  });

  testWidgets('reads in Arabic', (tester) async {
    tester.view.physicalSize = const Size(390, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(
      InspectionReviewPanel(
        taskId: 'task',
        inspections: _Inspections(_details()),
        approvals: _Approvals(),
        canApprove: true,
        onApproved: () async {},
      ),
      locale: const Locale('ar'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('ملخص الفحص'), findsOneWidget);
    expect(find.text('المشكلات المكتشفة (3)'), findsOneWidget);
    expect(find.text('ما يحدث عند الاعتماد'), findsOneWidget);
    expect(find.text('اعتماد الفحص'), findsOneWidget);
  });

  testWidgets('golden: inspection review in Arabic', (tester) async {
    for (final (family, asset) in <(String, String)>[
      ('Inter', 'assets/fonts/Inter-Variable.ttf'),
      ('LibreBaskerville', 'assets/fonts/LibreBaskerville-Variable.ttf'),
      ('NotoSansArabic', 'assets/fonts/NotoSansArabic-Variable.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ('AwfIcons', 'assets/fonts/AwfIcons.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
    tester.view.physicalSize = const Size(390, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(
      Padding(
        padding: const EdgeInsets.all(16),
        child: InspectionReviewPanel(
          taskId: 'task',
          inspections: _Inspections(_details()),
          approvals: _Approvals(),
          canApprove: true,
          today: DateTime(2026, 10, 19),
          onApproved: () async {},
        ),
      ),
      locale: const Locale('ar'),
    ));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('../goldens/inspection_review_ar_390.png'),
    );
  });
}
