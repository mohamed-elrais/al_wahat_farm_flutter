import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/issue_workspace.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/farm_map_data.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/map_filter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

FarmTree _tree(
  String id,
  String section, {
  String health = 'healthy',
  TreeGrade? grade,
}) =>
    FarmTree(
      id: id,
      code: 'TREE-$section-$id',
      section: section,
      zoneId: 'zone',
      row: 1,
      number: 1,
      latitude: 0,
      longitude: 0,
      health: health,
      type: 'date_palm',
      color: Colors.green,
      grade: grade,
    );

TreeIssueSummary _issue(
  FarmTree tree,
  TreeIssueType type, {
  IssueSeverity severity = IssueSeverity.medium,
  TreeIssueStatus status = TreeIssueStatus.open,
}) =>
    TreeIssueSummary(
      id: 'issue-${tree.id}-${type.name}',
      farmId: 'farm',
      treeId: tree.id,
      treeCode: tree.code,
      sectionId: 'section-${tree.section}',
      sectionCode: tree.section,
      type: type,
      severity: severity,
      status: status,
      reportedAt: DateTime.utc(2026, 10, 24),
      activeIssueCount: 1,
      isClaimed: false,
      claimedByCurrentUser: false,
      canViewDetails: false,
    );

/// MAP_FILTERS_PLAN.md: one filter for sections, health, grade and issues.
void main() {
  final weevil = _tree('1', 'A', health: 'weevil_infested');
  final weak = _tree('2', 'A', grade: TreeGrade.weak);
  final good = _tree('3', 'B', grade: TreeGrade.good);
  final ungraded = _tree('4', 'B');
  final trees = <FarmTree>[weevil, weak, good, ungraded];
  final issues = <TreeIssueSummary>[
    _issue(weevil, TreeIssueType.palmWeevil, severity: IssueSeverity.urgent),
    _issue(good, TreeIssueType.dripperProblem,
        status: TreeIssueStatus.inReview),
  ];

  test('sections alone keep every tree there', () {
    const filter = MapFilter(sections: <String>{'A'});
    expect(filter.matchingTrees(trees, issues), isNull);
    expect(filter.section, 'A');
    expect(filter.matchingIssues(issues).map((issue) => issue.treeId),
        <String>[weevil.id]);
  });

  test('health and grade, with "not graded"', () {
    expect(
      const MapFilter(health: <TreeHealthStatus>{
        TreeHealthStatus.weevilInfested,
      }).matchingTrees(trees, issues),
      <String>{weevil.id},
    );
    expect(
      const MapFilter(grades: <TreeGrade?>{TreeGrade.good, null})
          .matchingTrees(trees, issues),
      <String>{weevil.id, good.id, ungraded.id},
    );
  });

  test('issue filters keep trees with a matching issue', () {
    expect(const MapFilter(withIssues: true).matchingTrees(trees, issues),
        <String>{weevil.id, good.id});
    expect(
      const MapFilter(severities: <IssueSeverity>{IssueSeverity.urgent})
          .matchingTrees(trees, issues),
      <String>{weevil.id},
    );
    expect(
      const MapFilter(statuses: <TreeIssueStatus>{TreeIssueStatus.inReview})
          .matchingTrees(trees, issues),
      <String>{good.id},
    );
  });

  test('kinds combine with and, choices within a kind with or', () {
    const filter = MapFilter(
      sections: <String>{'B'},
      grades: <TreeGrade?>{TreeGrade.good, TreeGrade.weak},
      issueTypes: <TreeIssueType>{TreeIssueType.dripperProblem},
    );
    expect(filter.matchingTrees(trees, issues), <String>{good.id});
    expect(filter.count, 3);
  });

  test('equal by value, so the map keeps its tiles', () {
    expect(
      const MapFilter(sections: <String>{'A', 'B'}),
      MapFilter(sections: <String>{'B', 'A'}.toSet()),
    );
    expect(
      const MapFilter(sections: <String>{'A'}).hashCode,
      MapFilter(sections: <String>{'A'}.toSet()).hashCode,
    );
    expect(MapFilter.none.copyWith(hideOthers: true), isNot(MapFilter.none));
  });

  test('issue time: open now, had before but closed now, any time', () {
    // The farm's case on Dec 28: every dwarfism issue is still open.
    final dwarfOpen = _issue(weak, TreeIssueType.dwarfism);
    final weedResolved = _issue(
      weevil,
      TreeIssueType.harmfulWeed,
      status: TreeIssueStatus.resolved,
    );
    final weevilOpen = _issue(weevil, TreeIssueType.palmWeevil);
    final otherDismissed = _issue(
      good,
      TreeIssueType.other,
      status: TreeIssueStatus.dismissed,
    );
    final all = <TreeIssueSummary>[
      dwarfOpen,
      weedResolved,
      weevilOpen,
      otherDismissed,
    ];
    MapFilter of(IssueTime time, [TreeIssueType? type]) => MapFilter(
          issueTime: time,
          issueTypes:
              type == null ? const <TreeIssueType>{} : <TreeIssueType>{type},
        );

    // Dwarfism: open now and any time find the tree, closed now doesn't.
    expect(
      of(IssueTime.openNow, TreeIssueType.dwarfism).matchingTrees(trees, all),
      <String>{weak.id},
    );
    expect(
      of(IssueTime.anyTime, TreeIssueType.dwarfism).matchingTrees(trees, all),
      <String>{weak.id},
    );
    expect(
      of(IssueTime.closedNow, TreeIssueType.dwarfism).matchingTrees(trees, all),
      isEmpty,
    );

    // Closed now is per kind: the weevil tree had its weed resolved, and
    // its open weevil doesn't stop it matching weeds.
    expect(
      of(IssueTime.closedNow, TreeIssueType.harmfulWeed)
          .matchingTrees(trees, all),
      <String>{weevil.id},
    );
    // With no type, any open issue keeps the tree out.
    expect(
      of(IssueTime.closedNow).matchingTrees(trees, all),
      <String>{good.id},
    );
    // Any time with no type: every tree that ever had an issue.
    expect(
      of(IssueTime.anyTime).matchingTrees(trees, all),
      <String>{weak.id, weevil.id, good.id},
    );

    expect(of(IssueTime.openNow).readsClosedIssues, isFalse);
    expect(of(IssueTime.closedNow).readsClosedIssues, isTrue);
    expect(of(IssueTime.anyTime).filtersTrees, isTrue);
    expect(of(IssueTime.anyTime).count, 1);
    expect(MapFilter.none.filtersTrees, isFalse);
    expect(
        of(IssueTime.anyTime), const MapFilter(issueTime: IssueTime.anyTime));
    expect(of(IssueTime.anyTime) == of(IssueTime.closedNow), isFalse);
  });

  test('a status narrows within the time', () {
    final resolved = _issue(
      good,
      TreeIssueType.other,
      status: TreeIssueStatus.resolved,
    );
    final dismissed = _issue(
      weak,
      TreeIssueType.other,
      status: TreeIssueStatus.dismissed,
    );
    const filter = MapFilter(
      issueTime: IssueTime.closedNow,
      statuses: <TreeIssueStatus>{TreeIssueStatus.resolved},
    );
    expect(
      filter.matchingTrees(trees, <TreeIssueSummary>[resolved, dismissed]),
      <String>{good.id},
    );
    expect(IssueTime.openNow.statuses, <TreeIssueStatus>[
      TreeIssueStatus.open,
      TreeIssueStatus.inReview,
    ]);
    expect(IssueTime.anyTime.statuses, TreeIssueStatus.values);
  });

  test('links: past=1 is closed now, past=any is any time', () {
    expect(IssueTime.fromLink('1'), IssueTime.closedNow);
    expect(IssueTime.fromLink('any'), IssueTime.anyTime);
    expect(IssueTime.fromLink(null), IssueTime.openNow);
    expect(IssueTime.fromLink('nonsense'), IssueTime.openNow);
  });

  test('history by tree lists each tree once, latest closed first', () {
    TreeIssueSummary closed(FarmTree tree, TreeIssueType type, DateTime at) =>
        TreeIssueSummary(
          id: 'closed-${tree.id}-${type.name}',
          farmId: 'farm',
          treeId: tree.id,
          treeCode: tree.code,
          sectionId: 'section-${tree.section}',
          sectionCode: tree.section,
          type: type,
          severity: IssueSeverity.low,
          status: TreeIssueStatus.resolved,
          reportedAt: DateTime.utc(2026, 9),
          closedAt: at,
          activeIssueCount: 0,
          isClaimed: false,
          claimedByCurrentUser: false,
          canViewDetails: true,
        );
    final grouped = PastIssueTree.group(<TreeIssueSummary>[
      closed(weak, TreeIssueType.harmfulWeed, DateTime.utc(2026, 10, 1)),
      closed(good, TreeIssueType.other, DateTime.utc(2026, 11, 1)),
      closed(weak, TreeIssueType.dripperProblem, DateTime.utc(2026, 12, 1)),
    ]);
    expect(grouped.map((tree) => tree.treeId), <String>[weak.id, good.id]);
    expect(grouped.first.count, 2);
    expect(grouped.first.last.type, TreeIssueType.dripperProblem);
    expect(grouped.last.count, 1);
  });
}
