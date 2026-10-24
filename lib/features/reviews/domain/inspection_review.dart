import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_models.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_route.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';

/// What approving an inspection does with a confirmed issue
/// (COLOR_BY_AND_REVIEW_PLAN.md, owner decisions 2026-10-19). Must match
/// `approve_inspection_review` and `private.health_status_for_issue`.
enum ApprovalGroup {
  /// One water-and-dripper task for the section.
  water,

  /// A weed task for the section, followed up every 14 days.
  weeds,

  /// No task; the tree's health status changes.
  health;

  static ApprovalGroup of(TreeIssueType type) => switch (type) {
        TreeIssueType.insufficientIrrigation ||
        TreeIssueType.excessIrrigation ||
        TreeIssueType.dripperProblem =>
          water,
        TreeIssueType.harmfulWeed => weeds,
        _ => health,
      };
}

/// One issue the inspector recorded, with its tree.
class InspectionReviewIssue {
  const InspectionReviewIssue({required this.observation, required this.tree});

  final InspectionStationObservation observation;
  final InspectionRouteItem tree;

  String? get issueId => observation.treeIssueId;
  TreeIssueType get type => observation.type;
  IssueSeverity get severity =>
      observation.observedSeverity ?? IssueSeverity.low;
  InspectionStationObservationOutcome get outcome => observation.outcome;
  String? get notes {
    final text = observation.notes?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  String? get photoPath => observation.photoStoragePath;

  /// New or still there: the engineer can dismiss it or correct its
  /// severity or type.
  bool get decidable =>
      issueId != null &&
      outcome != InspectionStationObservationOutcome.notObserved;
}

/// The engineer's change to one issue; issues without one are confirmed.
/// A null [severity] or [type] keeps what the inspector reported.
class InspectionIssueDecision {
  const InspectionIssueDecision({
    required this.issueId,
    this.dismiss = false,
    this.severity,
    this.type,
  });

  final String issueId;
  final bool dismiss;
  final IssueSeverity? severity;
  final TreeIssueType? type;

  bool get changesNothing => !dismiss && severity == null && type == null;

  Map<String, Object?> toJson() => <String, Object?>{
        'issue_id': issueId,
        if (dismiss) 'dismiss': true,
        if (!dismiss && severity != null) 'severity': severity!.name,
        if (!dismiss && type != null) 'type': type!.wireValue,
      };
}

/// The numbers and issues behind an inspection review.
class InspectionReview {
  InspectionReview._(this.details, this.issues);

  factory InspectionReview.from(InspectionDetails details) {
    final items = {for (final item in details.items) item.id: item};
    final issues = <InspectionReviewIssue>[
      for (final observation in details.observations)
        if (items[observation.itemId] case final item?)
          InspectionReviewIssue(
            observation: observation,
            tree: item.routeItem,
          ),
    ]..sort((a, b) {
        final bySeverity = b.severity.index.compareTo(a.severity.index);
        if (bySeverity != 0) return bySeverity;
        return a.tree.sequenceIndex.compareTo(b.tree.sequenceIndex);
      });
    return InspectionReview._(details, List.unmodifiable(issues));
  }

  final InspectionDetails details;

  /// Most severe first, then in walking order.
  final List<InspectionReviewIssue> issues;

  InspectionSession get session => details.session;

  /// Issues found or still there (not the ones no longer seen).
  List<InspectionReviewIssue> get found =>
      issues.where((issue) => issue.decidable).toList(growable: false);

  int count(InspectionStationObservationOutcome outcome) =>
      issues.where((issue) => issue.outcome == outcome).length;

  Map<IssueSeverity, int> get bySeverity => <IssueSeverity, int>{
        for (final severity in IssueSeverity.values)
          severity: found.where((issue) => issue.severity == severity).length,
      };

  /// Issue types found, most common first.
  List<MapEntry<TreeIssueType, int>> get byType {
    final counts = <TreeIssueType, int>{};
    for (final issue in found) {
      counts.update(issue.type, (n) => n + 1, ifAbsent: () => 1);
    }
    return counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  Duration? get duration {
    final started = session.startedAt;
    final ended = session.submittedAt;
    if (started == null || ended == null || ended.isBefore(started)) {
      return null;
    }
    return ended.difference(started);
  }

  /// Trees each approval group would cover, after [decisions].
  Map<ApprovalGroup, int> treesByGroup(
    Map<String, InspectionIssueDecision> decisions,
  ) {
    final trees = <ApprovalGroup, Set<String>>{
      for (final group in ApprovalGroup.values) group: <String>{},
    };
    for (final issue in found) {
      final decision = decisions[issue.issueId];
      if (decision?.dismiss ?? false) continue;
      trees[ApprovalGroup.of(decision?.type ?? issue.type)]!
          .add(issue.tree.treeId);
    }
    return trees.map((group, set) => MapEntry(group, set.length));
  }

  /// The worst severity per tree after [decisions], for the map.
  Map<String, IssueSeverity> worstByTree(
    Map<String, InspectionIssueDecision> decisions,
  ) {
    final worst = <String, IssueSeverity>{};
    for (final issue in found) {
      final decision = decisions[issue.issueId];
      if (decision?.dismiss ?? false) continue;
      final severity = decision?.severity ?? issue.severity;
      final current = worst[issue.tree.treeId];
      if (current == null || severity.index > current.index) {
        worst[issue.tree.treeId] = severity;
      }
    }
    return worst;
  }
}
