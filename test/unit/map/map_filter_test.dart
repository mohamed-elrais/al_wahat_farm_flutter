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
}
