import 'package:flutter/foundation.dart';

import '../../farm/domain/farm_hierarchy.dart';
import '../../issues/domain/issue_workspace.dart';
import '../../issues/domain/tree_issue.dart';
import '../../issues/domain/tree_issue_draft.dart';
import 'farm_map_data.dart';

/// Which trees the farm map shows (MAP_FILTERS_PLAN.md). An empty set means
/// any. [sections] choose where: other sections recede and their trees go.
/// The rest choose which trees: trees that don't match are faded, or hidden
/// with [hideOthers]. What colour trees are is a separate choice (colour by).
@immutable
class MapFilter {
  const MapFilter({
    this.sections = const <String>{},
    this.health = const <TreeHealthStatus>{},
    this.grades = const <TreeGrade?>{},
    this.withIssues = false,
    this.issueTypes = const <TreeIssueType>{},
    this.severities = const <IssueSeverity>{},
    this.statuses = const <TreeIssueStatus>{},
    this.pastIssuesOnly = false,
    this.hideOthers = false,
  });

  static const none = MapFilter();

  /// Map section codes ("A", "B").
  final Set<String> sections;
  final Set<TreeHealthStatus> health;

  /// Null in the set stands for "not graded".
  final Set<TreeGrade?> grades;

  /// Only trees with an active issue, of any kind.
  final bool withIssues;
  final Set<TreeIssueType> issueTypes;
  final Set<IssueSeverity> severities;
  final Set<TreeIssueStatus> statuses;

  /// Only trees that had an issue before (resolved or dismissed) and have
  /// none open now (offshoot and tree issue history plan, 2026-12-27).
  final bool pastIssuesOnly;
  final bool hideOthers;

  /// The one chosen section, or null for none or several.
  String? get section => sections.length == 1 ? sections.single : null;

  bool get filtersIssues =>
      withIssues ||
      issueTypes.isNotEmpty ||
      severities.isNotEmpty ||
      statuses.isNotEmpty ||
      pastIssuesOnly;

  /// Whether closed issues (resolved, dismissed) count, so the map must
  /// match against every loaded issue, not only active ones.
  bool get readsClosedIssues =>
      pastIssuesOnly ||
      statuses.contains(TreeIssueStatus.resolved) ||
      statuses.contains(TreeIssueStatus.dismissed);

  /// Whether anything but the sections narrows the trees.
  bool get filtersTrees =>
      health.isNotEmpty || grades.isNotEmpty || filtersIssues;

  bool get isEmpty => sections.isEmpty && !filtersTrees;

  /// How many kinds of filter are on, sections included.
  int get count => <bool>[
        sections.isNotEmpty,
        health.isNotEmpty,
        grades.isNotEmpty,
        withIssues,
        issueTypes.isNotEmpty,
        severities.isNotEmpty,
        statuses.isNotEmpty,
        pastIssuesOnly,
      ].where((on) => on).length;

  bool inSections(String section) =>
      sections.isEmpty || sections.contains(section);

  /// The issues that count: in the chosen sections, of the chosen types,
  /// severities and statuses. With no status chosen that is the active
  /// ones, or the closed ones for [pastIssuesOnly].
  List<TreeIssueSummary> matchingIssues(
          Iterable<TreeIssueSummary> issues) =>
      issues
          .where((issue) =>
              inSections(issue.sectionCode) &&
              (issueTypes.isEmpty || issueTypes.contains(issue.type)) &&
              (severities.isEmpty || severities.contains(issue.severity)) &&
              (statuses.isNotEmpty
                  ? statuses.contains(issue.status)
                  : issue.isActive != pastIssuesOnly))
          .toList(growable: false);

  /// The ids of the trees in the chosen sections that match, or null when
  /// only sections are chosen (every tree there matches).
  Set<String>? matchingTrees(
    Iterable<FarmTree> trees,
    Iterable<TreeIssueSummary> issues,
  ) {
    if (!filtersTrees) return null;
    final withIssue = filtersIssues
        ? matchingIssues(issues).map((issue) => issue.treeId).toSet()
        : const <String>{};
    // A tree with an open issue now hasn't left its problem behind.
    final openNow = pastIssuesOnly
        ? <String>{
            for (final issue in issues)
              if (issue.isActive) issue.treeId,
          }
        : const <String>{};
    return <String>{
      for (final tree in trees)
        if (inSections(tree.section) &&
            (health.isEmpty ||
                health.contains(TreeHealthStatus.fromJson(tree.health))) &&
            (grades.isEmpty || grades.contains(tree.grade)) &&
            (!filtersIssues || withIssue.contains(tree.id)) &&
            !openNow.contains(tree.id))
          tree.id,
    };
  }

  MapFilter copyWith({
    Set<String>? sections,
    Set<TreeHealthStatus>? health,
    Set<TreeGrade?>? grades,
    bool? withIssues,
    Set<TreeIssueType>? issueTypes,
    Set<IssueSeverity>? severities,
    Set<TreeIssueStatus>? statuses,
    bool? pastIssuesOnly,
    bool? hideOthers,
  }) =>
      MapFilter(
        sections: sections ?? this.sections,
        health: health ?? this.health,
        grades: grades ?? this.grades,
        withIssues: withIssues ?? this.withIssues,
        issueTypes: issueTypes ?? this.issueTypes,
        severities: severities ?? this.severities,
        statuses: statuses ?? this.statuses,
        pastIssuesOnly: pastIssuesOnly ?? this.pastIssuesOnly,
        hideOthers: hideOthers ?? this.hideOthers,
      );

  @override
  bool operator ==(Object other) =>
      other is MapFilter &&
      setEquals(other.sections, sections) &&
      setEquals(other.health, health) &&
      setEquals(other.grades, grades) &&
      other.withIssues == withIssues &&
      setEquals(other.issueTypes, issueTypes) &&
      setEquals(other.severities, severities) &&
      setEquals(other.statuses, statuses) &&
      other.pastIssuesOnly == pastIssuesOnly &&
      other.hideOthers == hideOthers;

  @override
  int get hashCode => Object.hash(
        Object.hashAllUnordered(sections),
        Object.hashAllUnordered(health),
        Object.hashAllUnordered(grades),
        withIssues,
        Object.hashAllUnordered(issueTypes),
        Object.hashAllUnordered(severities),
        Object.hashAllUnordered(statuses),
        pastIssuesOnly,
        hideOthers,
      );
}
