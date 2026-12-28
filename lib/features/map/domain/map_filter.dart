import 'package:flutter/foundation.dart';

import '../../farm/domain/farm_hierarchy.dart';
import '../../issues/domain/issue_workspace.dart';
import '../../issues/domain/tree_issue.dart';
import '../../issues/domain/tree_issue_draft.dart';
import 'farm_map_data.dart';

/// When a tree's issues count for the map's issue filters (2026-12-28):
/// open now, had before but none open now, or any time.
enum IssueTime {
  /// Open or in review now (the map's default).
  openNow,

  /// Resolved or dismissed, and none of the same kind open now.
  closedNow,

  /// Open now or closed, any time.
  anyTime;

  /// The value of the `past` link parameter: `/map?past=1` or `past=any`.
  static IssueTime fromLink(String? value) => switch (value) {
        '1' || 'closed' => closedNow,
        'any' => anyTime,
        _ => openNow,
      };

  /// The statuses that can be picked with it.
  List<TreeIssueStatus> get statuses => switch (this) {
        openNow => const <TreeIssueStatus>[
            TreeIssueStatus.open,
            TreeIssueStatus.inReview,
          ],
        closedNow => const <TreeIssueStatus>[
            TreeIssueStatus.resolved,
            TreeIssueStatus.dismissed,
          ],
        anyTime => TreeIssueStatus.values,
      };
}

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
    this.issueTime = IssueTime.openNow,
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

  /// Which issues count: open now (default), had before but none open now,
  /// or any time. Works with the chosen issue types, severities, statuses
  /// and sections.
  final IssueTime issueTime;
  final bool hideOthers;

  /// The one chosen section, or null for none or several.
  String? get section => sections.length == 1 ? sections.single : null;

  bool get filtersIssues =>
      withIssues ||
      issueTypes.isNotEmpty ||
      severities.isNotEmpty ||
      statuses.isNotEmpty ||
      issueTime != IssueTime.openNow;

  /// Whether closed issues (resolved, dismissed) count, so the map must
  /// match against every loaded issue, not only active ones.
  bool get readsClosedIssues => issueTime != IssueTime.openNow;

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
        issueTime != IssueTime.openNow,
      ].where((on) => on).length;

  bool inSections(String section) =>
      sections.isEmpty || sections.contains(section);

  /// Whether [issue] is of the chosen sections, types and severities,
  /// whatever its status.
  bool _ofKind(TreeIssueSummary issue) =>
      inSections(issue.sectionCode) &&
      (issueTypes.isEmpty || issueTypes.contains(issue.type)) &&
      (severities.isEmpty || severities.contains(issue.severity));

  bool _inTime(TreeIssueSummary issue) => switch (issueTime) {
        IssueTime.openNow => issue.isActive,
        IssueTime.closedNow => !issue.isActive,
        IssueTime.anyTime => true,
      };

  /// The issues that count: in the chosen sections, of the chosen types,
  /// severities and statuses, and open or closed as [issueTime] says.
  List<TreeIssueSummary> matchingIssues(
          Iterable<TreeIssueSummary> issues) =>
      issues
          .where((issue) =>
              _ofKind(issue) &&
              _inTime(issue) &&
              (statuses.isEmpty || statuses.contains(issue.status)))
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
    // "Had before but closed now": a tree with one of the same kind open
    // now hasn't left that problem behind.
    final openNow = issueTime == IssueTime.closedNow
        ? <String>{
            for (final issue in issues)
              if (issue.isActive && _ofKind(issue)) issue.treeId,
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
    IssueTime? issueTime,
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
        issueTime: issueTime ?? this.issueTime,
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
      other.issueTime == issueTime &&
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
        issueTime,
        hideOthers,
      );
}
