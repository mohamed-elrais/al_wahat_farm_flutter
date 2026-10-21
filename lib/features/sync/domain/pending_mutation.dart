/// The kinds of mutation the offline outbox can queue. O1 covers the
/// naturally-idempotent task transitions (safe to replay without backend op-id
/// dedup); later phases add creates/reviews/photos.
enum PendingMutationKind {
  startTask,
  completeTask,
  setAssignments,
  addTaskPhoto,
  createTask,
  reportIssue,
  reviewTask,
  changeIssueSeverity,
  dismissIssue,
  resolveIssue,
  unableToFixIssue,
  createInspection,
  setInspectionStatus,
  saveInspectionStation,
  submitInspection,

  /// A tree's grade or the owner's offshoot count (TREES_AND_WALK_PLAN.md).
  setTreeGrade,
  setTreeOffshoots,

  /// A tree's health set by hand from its Edit form (TREE_EDIT_PLAN.md).
  setTreeHealth;

  factory PendingMutationKind.fromWire(String value) => switch (value) {
        'start_task' => startTask,
        'complete_task' => completeTask,
        'set_assignments' => setAssignments,
        'add_task_photo' => addTaskPhoto,
        'create_task' => createTask,
        'report_tree_issue' => reportIssue,
        'review_task' => reviewTask,
        'change_tree_issue_severity' => changeIssueSeverity,
        'dismiss_tree_issue' => dismissIssue,
        'resolve_tree_issue' => resolveIssue,
        'unable_to_fix_tree_issue' => unableToFixIssue,
        'create_inspection' => createInspection,
        'set_inspection_status' => setInspectionStatus,
        'save_inspection_station' => saveInspectionStation,
        'submit_inspection' => submitInspection,
        'set_tree_grade' => setTreeGrade,
        'set_tree_offshoots' => setTreeOffshoots,
        'set_tree_health' => setTreeHealth,
        _ => throw FormatException('Unknown mutation kind: $value'),
      };

  String get wireValue => switch (this) {
        startTask => 'start_task',
        completeTask => 'complete_task',
        setAssignments => 'set_assignments',
        addTaskPhoto => 'add_task_photo',
        createTask => 'create_task',
        reportIssue => 'report_tree_issue',
        reviewTask => 'review_task',
        changeIssueSeverity => 'change_tree_issue_severity',
        dismissIssue => 'dismiss_tree_issue',
        resolveIssue => 'resolve_tree_issue',
        unableToFixIssue => 'unable_to_fix_tree_issue',
        createInspection => 'create_inspection',
        setInspectionStatus => 'set_inspection_status',
        saveInspectionStation => 'save_inspection_station',
        submitInspection => 'submit_inspection',
        setTreeGrade => 'set_tree_grade',
        setTreeOffshoots => 'set_tree_offshoots',
        setTreeHealth => 'set_tree_health',
      };
}

enum PendingMutationStatus {
  pending,
  failed;

  factory PendingMutationStatus.fromWire(String value) => switch (value) {
        'pending' => pending,
        'failed' => failed,
        _ => throw FormatException('Unknown mutation status: $value'),
      };

  String get wireValue => name;
}

/// One queued write. [opId] is a client-generated UUID that will (from O2) be
/// sent to the backend for duplicate-safe replay; in O1 it is the local dedup
/// key and outbox identity.
class PendingMutation {
  const PendingMutation({
    required this.opId,
    required this.kind,
    required this.payload,
    required this.createdAt,
    this.status = PendingMutationStatus.pending,
    this.attempts = 0,
    this.lastError,
  });

  final String opId;
  final PendingMutationKind kind;
  final Map<String, Object?> payload;
  final PendingMutationStatus status;
  final int attempts;
  final String? lastError;
  final int createdAt;
}
