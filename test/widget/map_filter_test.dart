import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/issues/data/issue_workspace_repository.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/issue_photo.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/issue_workspace.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/issue_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/features/farm/data/farm_hierarchy_repository.dart';
import 'package:al_wahat_farm_flutter/features/farm/presentation/farm_hierarchy_gate.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/farm_map_data.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/projected_map.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_screen.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/offshoot_controller.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/map_filter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/farm_hierarchy_fixture.dart';
import '../support/font_coverage.dart';
import '../support/projected_farm_map_fixture.dart';

class _IssueRepository implements IssueWorkspaceRepository {
  _IssueRepository(this.summaries);

  final List<TreeIssueSummary> summaries;

  @override
  Future<List<TreeIssueSummary>> listSummaries(
    String farmId, {
    IssueSummaryFilter filter = const IssueSummaryFilter(),
  }) async =>
      summaries;

  @override
  Future<List<TreeIssueSummary>> listManagerIssues(String farmId) async =>
      summaries;

  @override
  Future<List<TreeIssueOccurrence>> listTreeHistory(String treeId) async =>
      const <TreeIssueOccurrence>[];

  @override
  Future<TreeIssueDetails> loadDetails(String issueId) =>
      throw UnimplementedError();

  @override
  Future<List<TaskTreeIssueWork>> listTaskWork(String taskId) async =>
      const <TaskTreeIssueWork>[];

  @override
  Future<String> claim(String issueId) => throw UnimplementedError();

  @override
  Future<String> assign({
    required String issueId,
    required String assigneeProfileId,
    required bool requiresEngineerReview,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> changeSeverity(
    String issueId,
    IssueSeverity severity, {
    String? notes,
    String? opId,
  }) async {}

  @override
  Future<void> dismiss(String issueId, String notes, {String? opId}) async {}

  @override
  Future<void> resolve({
    required String taskId,
    required String issueId,
    String? notes,
    String? photoStoragePath,
    PreparedIssuePhoto? preparedPhoto,
    String? userId,
    String? farmId,
    String? opId,
  }) async {}

  @override
  Future<void> unableToFix({
    required String taskId,
    required String issueId,
    required TreeIssueUnableReason reason,
    String? notes,
    String? photoStoragePath,
    PreparedIssuePhoto? preparedPhoto,
    String? userId,
    String? farmId,
    String? opId,
  }) async {}
}

FarmMapPainter _mapPainter(WidgetTester tester) {
  final finder = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is FarmMapPainter,
  );
  return tester.widget<CustomPaint>(finder.last).painter! as FarmMapPainter;
}

TreeIssueSummary _issue({
  required String id,
  required FarmTree tree,
  required TreeIssueType type,
  required IssueSeverity severity,
  TreeIssueStatus status = TreeIssueStatus.open,
  int activeIssueCount = 1,
}) =>
    TreeIssueSummary(
      id: id,
      farmId: 'farm-id',
      treeId: tree.id,
      treeCode: tree.code,
      sectionId: 'section-id',
      sectionCode: tree.section,
      type: type,
      severity: severity,
      status: status,
      reportedAt: DateTime.utc(2026, 9, 3),
      activeIssueCount: activeIssueCount,
      isClaimed: false,
      claimedByCurrentUser: false,
      canViewDetails: false,
    );

Future<IssueWorkspaceController> _issues(
  WidgetTester tester,
  List<TreeIssueSummary> summaries,
) async {
  final controller = IssueWorkspaceController(
    farmId: 'farm-id',
    repository: _IssueRepository(summaries),
  );
  await controller.load();
  addTearDown(controller.dispose);
  return controller;
}

Future<void> _pumpMap(
  WidgetTester tester,
  ProjectedFarmMap map, {
  IssueWorkspaceController? issues,
  bool showIssues = false,
  MapColorBy? linkColorBy,
  OffshootController? offshoots,
  Locale? locale,
}) async {
  final app = MaterialApp(
    theme: AppTheme.light,
    debugShowCheckedModeBanner: false,
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: FarmMapScreen(
        mapFuture: Future<ProjectedFarmMap>.value(map),
        linkColorBy: showIssues ? MapColorBy.issues : linkColorBy,
      ),
    ),
  );
  final withIssues = issues == null
      ? app
      : IssueWorkspaceScope(controller: issues, child: app);
  await tester.pumpWidget(offshoots == null
      ? withIssues
      : OffshootScope(controller: offshoots, child: withIssues));
  await tester.pumpAndSettle();
}

class _Offshoots implements TreeRecordRepository {
  _Offshoots(this.counts);

  final Map<String, TreeOffshootCount> counts;

  @override
  Future<Map<String, TreeOffshootCount>> farmOffshoots(String farmId) async =>
      counts;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Future<void> _colorBy(WidgetTester tester, MapColorBy mode) async {
  await tester.tap(find.byKey(const Key('map-color-by')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('map-color-by-${mode.name}')).last);
  await tester.pumpAndSettle();
}

/// Taps a chip in the filter sheet, scrolling it into view first.
Future<void> _tapChip(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pump();
}

void _phone(WidgetTester tester, [Size size = const Size(430, 932)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('the section chip lists sections and switches the heading', (
    tester,
  ) async {
    _phone(tester);
    final map = await tester.runAsync(loadComposedFarmMap);
    final hierarchy = (await DefaultFarmHierarchyRepository(
      CanonicalFarmHierarchyDataSource.load(),
      MemoryFarmHierarchyCache(),
    ).load(CanonicalFarmHierarchyDataSource.farmId))
        .hierarchy;

    await tester.pumpWidget(
      FarmHierarchyScope(
        snapshot: FarmHierarchySnapshot(
          hierarchy: hierarchy,
          source: FarmHierarchySource.network,
        ),
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body:
                FarmMapScreen(mapFuture: Future<ProjectedFarmMap>.value(map!)),
          ),
        ),
      ),
    );
    await tester.pump();
    final chip = find.byKey(const Key('map-section-chip'));
    expect(
      find.descendant(of: chip, matching: find.text('All 12 sections')),
      findsOneWidget,
    );
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final sectionE = find.byKey(const Key('map-section-E'));
    await tester.scrollUntilVisible(sectionE, 200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('map-section-list')),
              matching: find.byType(Scrollable),
            )
            .first);
    await tester.tap(sectionE);
    await tester.pumpAndSettle();
    expect(find.text('Section E · Unplanted'), findsOneWidget);
    expect(_mapPainter(tester).sections, <String>{'E'});
    expect(
      find.descendant(of: chip, matching: find.text('Section E')),
      findsOneWidget,
    );
  });

  testWidgets('a dashboard link opens the map coloured by active issues',
      (tester) async {
    _phone(tester);
    final map = await tester.runAsync(loadComposedFarmMap);
    final trees = map!.data.trees;
    final controller = await _issues(tester, <TreeIssueSummary>[
      _issue(
        id: 'issue-1',
        tree: trees.first,
        type: TreeIssueType.dripperProblem,
        severity: IssueSeverity.high,
      ),
      // History in the managers' list never marks a tree.
      _issue(
        id: 'issue-2',
        tree: trees[1],
        type: TreeIssueType.dripperProblem,
        severity: IssueSeverity.high,
        status: TreeIssueStatus.resolved,
      ),
    ]);
    await _pumpMap(tester, map, issues: controller, showIssues: true);
    final painter = _mapPainter(tester);
    expect(painter.colorBy, MapColorBy.issues);
    expect(painter.issueMarkers!.keys, <String>[trees.first.id]);
    expect(find.byKey(const Key('map-color-legend')), findsOneWidget);
    expect(find.text('No open issue'), findsOneWidget);
  });

  testWidgets('one filter for sections and issues, with any colour',
      (tester) async {
    _phone(tester);
    final map = await tester.runAsync(loadComposedFarmMap);
    final firstTree = map!.data.trees.first;
    final secondTree = map.data.trees.firstWhere(
        (tree) => tree.section == firstTree.section && tree != firstTree);
    final controller = await _issues(tester, <TreeIssueSummary>[
      _issue(
        id: 'issue-1',
        tree: firstTree,
        type: TreeIssueType.dripperProblem,
        severity: IssueSeverity.low,
        activeIssueCount: 2,
      ),
      _issue(
        id: 'issue-2',
        tree: firstTree,
        type: TreeIssueType.pestOrDisease,
        severity: IssueSeverity.urgent,
        status: TreeIssueStatus.inReview,
        activeIssueCount: 2,
      ),
      _issue(
        id: 'issue-3',
        tree: secondTree,
        type: TreeIssueType.palmWeevil,
        severity: IssueSeverity.medium,
      ),
    ]);
    await _pumpMap(tester, map, issues: controller);

    // No issues chip any more: issues are a colour.
    expect(find.byKey(const Key('map-active-issue-layer')), findsNothing);
    expect(_mapPainter(tester).issueMarkers, isNull);
    await _colorBy(tester, MapColorBy.issues);
    var painter = _mapPainter(tester);
    expect(painter.issueMarkers, hasLength(2));
    expect(painter.issueMarkers![firstTree.id]!.count, 2);
    expect(
      painter.issueMarkers![firstTree.id]!.severity,
      IssueSeverity.urgent,
    );
    expect(painter.matchingTreeIds, isNull);
    expect(
      find.bySemanticsLabel(
        'Issue layer: 2 matching trees with 3 active issues',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('map-filters')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map-filters-sheet')), findsOneWidget);
    expect(find.text('Show ${map.data.trees.length} trees'), findsOneWidget);

    // Several types at once, with a live count.
    await _tapChip(tester, const Key('map-filter-type-dripperProblem'));
    await _tapChip(tester, const Key('map-filter-type-palmWeevil'));
    await tester.pump();
    expect(find.text('2 trees match'), findsOneWidget);
    expect(find.text('Show 2 trees'), findsOneWidget);
    await _tapChip(tester, const Key('map-filter-type-palmWeevil'));
    await tester.pump();
    expect(find.text('1 tree matches'), findsOneWidget);

    // Several sections: another section with no issues keeps nothing.
    final otherSection =
        map.data.sections.firstWhere((s) => s.id != firstTree.section).id;
    await _tapChip(tester, Key('map-filter-section-$otherSection'));
    await tester.pump();
    expect(find.text('No trees match'), findsOneWidget);
    await _tapChip(tester, Key('map-filter-section-${firstTree.section}'));
    await tester.pump();
    expect(find.text('1 tree matches'), findsOneWidget);

    final hide = find.byKey(const Key('map-filter-hide-others'));
    await tester.ensureVisible(hide);
    await tester.pumpAndSettle();
    await tester.tap(hide);
    await tester.pump();
    await tester.tap(find.byKey(const Key('map-filters-apply')));
    await tester.pumpAndSettle();

    painter = _mapPainter(tester);
    expect(painter.sections, <String>{otherSection, firstTree.section});
    expect(painter.matchingTreeIds, <String>{firstTree.id});
    expect(painter.hideUnmatched, isTrue);
    // Markers count only the issues the filter keeps.
    expect(painter.issueMarkers, hasLength(1));
    expect(painter.issueMarkers![firstTree.id]!.count, 1);
    // The filter line shows what is on, and the button how many kinds.
    expect(
      find.descendant(
        of: find.byKey(const Key('map-section-chip')),
        matching: find.text('2 sections'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('map-filter-chip-type')),
        matching: find.text('Dripper problem'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('map-filters')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );

    // Another colour keeps the filter: no markers, same trees.
    await _colorBy(tester, MapColorBy.grade);
    painter = _mapPainter(tester);
    expect(painter.issueMarkers, isNull);
    expect(painter.matchingTreeIds, <String>{firstTree.id});

    // Full screen has the same filter line and button.
    await tester.tap(find.byIcon(Icons.fullscreen));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fullscreen-map-filters')), findsOneWidget);
    expect(find.byKey(const Key('map-filter-chip-type')), findsOneWidget);
    expect(_mapPainter(tester).matchingTreeIds, <String>{firstTree.id});

    // ✕ on a chip drops that filter; only the sections are left.
    await tester.ensureVisible(find.byKey(const Key('map-filter-chip-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byKey(const Key('map-filter-chip-type')),
      matching: find.byIcon(Icons.close),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map-filter-chip-type')), findsNothing);
    expect(find.byKey(const Key('map-filters-clear')), findsNothing);
    painter = _mapPainter(tester);
    expect(painter.matchingTreeIds, isNull);
    expect(painter.sections, <String>{otherSection, firstTree.section});

    await tester.tap(find.byKey(const Key('fullscreen-map-filters')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map-filters-sheet')), findsOneWidget);
  });

  testWidgets('dwarfism with open now, had before but closed now, or any time',
      (tester) async {
    _phone(tester);
    final map = await tester.runAsync(loadComposedFarmMap);
    final trees = map!.data.trees;
    final stillOpen = trees[0];
    final closed = trees[1];
    final controller = await _issues(tester, <TreeIssueSummary>[
      _issue(
        id: 'dwarf-open',
        tree: stillOpen,
        type: TreeIssueType.dwarfism,
        severity: IssueSeverity.medium,
      ),
      _issue(
        id: 'dwarf-resolved',
        tree: closed,
        type: TreeIssueType.dwarfism,
        severity: IssueSeverity.medium,
        status: TreeIssueStatus.resolved,
        activeIssueCount: 0,
      ),
    ]);
    await _pumpMap(tester, map, issues: controller);

    Future<Set<String>?> pick(IssueTime time) async {
      await tester.tap(find.byKey(const Key('map-filters')));
      await tester.pumpAndSettle();
      await _tapChip(tester, Key('map-filter-issue-time-${time.name}'));
      await tester.tap(find.byKey(const Key('map-filters-apply')));
      await tester.pumpAndSettle();
      return _mapPainter(tester).matchingTreeIds;
    }

    await tester.tap(find.byKey(const Key('map-filters')));
    await tester.pumpAndSettle();
    // Open now is the default, with only open and in-review statuses.
    expect(
      tester
          .widget<FilterChip>(
            find.byKey(const Key('map-filter-issue-time-openNow')),
          )
          .selected,
      isTrue,
    );
    expect(find.byKey(const Key('map-filter-status-resolved')), findsNothing);
    await _tapChip(tester, const Key('map-filter-type-dwarfism'));
    await tester.tap(find.byKey(const Key('map-filters-apply')));
    await tester.pumpAndSettle();
    expect(_mapPainter(tester).matchingTreeIds, <String>{stillOpen.id});

    expect(await pick(IssueTime.closedNow), <String>{closed.id});
    expect(
      await pick(IssueTime.anyTime),
      <String>{stillOpen.id, closed.id},
    );
    expect(await pick(IssueTime.openNow), <String>{stillOpen.id});
  });

  testWidgets('the owner colours the map by offshoots; no one else can',
      (tester) async {
    _phone(tester);
    final map = await tester.runAsync(loadComposedFarmMap);
    final trees = map!.data.trees;
    final at = DateTime.utc(2026, 10, 22);
    final offshoots = OffshootController(
      repository: _Offshoots(<String, TreeOffshootCount>{
        trees[0].id: TreeOffshootCount(count: 0, countedAt: at),
        trees[1].id: TreeOffshootCount(count: 3, countedAt: at),
      }),
      farmId: 'farm',
    );
    addTearDown(offshoots.dispose);
    await offshoots.load();

    // Not the owner: not offered, and a link falls back to zones.
    await _pumpMap(tester, map, linkColorBy: MapColorBy.offshoots);
    expect(_mapPainter(tester).colorBy, MapColorBy.zone);
    expect(_mapPainter(tester).offshoots, isNull);
    await tester.tap(find.byKey(const Key('map-color-by')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map-color-by-offshoots')), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // The owner, from the dashboard's link.
    await tester.pumpWidget(const SizedBox());
    await _pumpMap(tester, map,
        linkColorBy: MapColorBy.offshoots, offshoots: offshoots);
    final painter = _mapPainter(tester);
    expect(painter.colorBy, MapColorBy.offshoots);
    expect(painter.offshoots, <String, int>{trees[0].id: 0, trees[1].id: 3});
    expect(
      FarmMapPainter.treeColorFor(trees[1], MapColorBy.offshoots, map,
          offshoots: painter.offshoots),
      MapPalettes.offshoots(3),
    );
    expect(
      FarmMapPainter.treeColorFor(trees[2], MapColorBy.offshoots, map,
          offshoots: painter.offshoots),
      MapPalettes.notChecked,
    );
    expect(find.text('Not counted'), findsOneWidget);
    expect(find.text('2–3'), findsOneWidget);

    // A count made on the phone recolours at once.
    offshoots.show(trees[2].id, 5, DateTime.utc(2026, 10, 24));
    await tester.pump();
    expect(_mapPainter(tester).offshoots![trees[2].id], 5);

    await tester.tap(find.byKey(const Key('map-color-by')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map-color-by-offshoots')), findsOneWidget);
  });

  testWidgets('tapping a section label chooses it; a tree keeps the section',
      (tester) async {
    _phone(tester);
    final map = await tester.runAsync(loadComposedFarmMap);
    await _pumpMap(tester, map!);
    final canvas = tester.renderObject<RenderBox>(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is FarmMapPainter,
      ),
    );
    final section = map.sections.firstWhere((s) => s.section.id == 'C');
    await tester.tapAt(canvas.localToGlobal(section.label));
    await tester.pumpAndSettle();
    expect(_mapPainter(tester).sections, <String>{'C'});
    expect(find.textContaining('Section C'), findsWidgets);

    // Back to the whole farm, then zoom in and tap a tree.
    await tester.tap(find.byTooltip('Show the whole farm'));
    await tester.pumpAndSettle();
    expect(_mapPainter(tester).sections, isEmpty);
    for (var step = 0; step < 4; step++) {
      await tester.tap(find.byKey(const Key('map-zoom-in')));
      await tester.pump();
    }
    final viewer =
        tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    final scale = viewer.transformationController!.value.getMaxScaleOnAxis();
    final open = tester.getRect(find.byType(InteractiveViewer)).deflate(60);
    final tree = map.trees.firstWhere(
      (tree) =>
          open.contains(canvas.localToGlobal(tree.point)) &&
          FarmMapPainter.sectionLabelAt(map, tree.point, scale) == null,
    );
    await tester.tapAt(canvas.localToGlobal(tree.point));
    await tester.pumpAndSettle();
    if (find.byType(BottomSheet).evaluate().isNotEmpty) {
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await tester.pumpAndSettle();
    }
    final painter = _mapPainter(tester);
    expect(painter.selectedTreeId, tree.tree.id);
    expect(painter.sections, isEmpty);
  });

  testWidgets('golden: the filter sheet in Arabic, several choices and a count',
      (tester) async {
    for (final (family, asset) in <(String, String)>[
      ('Inter', 'assets/fonts/Inter-Variable.ttf'),
      ('LibreBaskerville', 'assets/fonts/LibreBaskerville-Variable.ttf'),
      ('NotoSansArabic', 'assets/fonts/NotoSansArabic-Variable.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ('AwfIcons', 'assets/fonts/AwfIcons.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
    _phone(tester, const Size(390, 844));
    final map = await tester.runAsync(loadComposedFarmMap);
    final trees = map!.data.trees;
    final types = <TreeIssueType>[
      TreeIssueType.dwarfism,
      TreeIssueType.yellowLeaves,
      TreeIssueType.harmfulWeed,
      TreeIssueType.dripperProblem,
    ];
    final controller = await _issues(tester, <TreeIssueSummary>[
      for (var index = 0; index < 24; index++)
        _issue(
          id: 'issue-$index',
          tree: trees[index * 37 % trees.length],
          type: types[index % types.length],
          severity: IssueSeverity.values[index % IssueSeverity.values.length],
        ),
    ]);
    await _pumpMap(tester, map, issues: controller, locale: const Locale('ar'));
    await tester.tap(find.byKey(const Key('map-filters')));
    await tester.pumpAndSettle();
    await _tapChip(tester, Key('map-filter-section-${trees.first.section}'));
    await _tapChip(tester, const Key('map-filter-grade-good'));
    await _tapChip(tester, const Key('map-filter-type-dwarfism'));
    await _tapChip(tester, const Key('map-filter-type-yellowLeaves'));
    await tester.pumpAndSettle();
    expect(textsWithoutBundledFont(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../goldens/map_filters_sheet_ar_390.png'),
    );

    // Applied: the filter line under the header, coloured by grade.
    await _tapChip(tester, const Key('map-filter-grade-good'));
    await tester.tap(find.byKey(const Key('map-filters-apply')));
    await tester.pumpAndSettle();
    await _colorBy(tester, MapColorBy.grade);
    expect(textsWithoutBundledFont(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../goldens/map_filters_line_ar_390.png'),
    );
  });
}
