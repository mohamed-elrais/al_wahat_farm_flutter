/// What a notification is about (`notifications.kind` in the database;
/// NOTIFICATIONS_PLAN.md).
enum NotificationKind {
  taskAssigned,
  taskReturned,
  taskNeedsReview,
  issueReported,
  stockSkipped,
  stockLow,
  taskReminder,
  dailyTasks,
  dailySummary,
  peopleNotStarted,
  issuesUnhandled,
  lineProblem,
  sectionsNotChecked,
  taskCancelled,
  taskRestored,

  /// The owner's daily voice assistant summary; `details` lists each person
  /// and the changes they confirmed with the green button.
  voiceSummary,

  /// A kind added on the server after this app version was built.
  unknown;

  factory NotificationKind.fromJson(String value) => switch (value) {
        'task_assigned' => taskAssigned,
        'task_returned' => taskReturned,
        'task_needs_review' => taskNeedsReview,
        'issue_reported' => issueReported,
        'stock_skipped' => stockSkipped,
        'stock_low' => stockLow,
        'task_reminder' => taskReminder,
        'daily_tasks' => dailyTasks,
        'daily_summary' => dailySummary,
        'people_not_started' => peopleNotStarted,
        'issues_unhandled' => issuesUnhandled,
        'line_problem' => lineProblem,
        'sections_not_checked' => sectionsNotChecked,
        'task_cancelled' => taskCancelled,
        'task_restored' => taskRestored,
        'voice_summary' => voiceSummary,
        _ => unknown,
      };

  String get wireValue => switch (this) {
        taskAssigned => 'task_assigned',
        taskReturned => 'task_returned',
        taskNeedsReview => 'task_needs_review',
        issueReported => 'issue_reported',
        stockSkipped => 'stock_skipped',
        stockLow => 'stock_low',
        taskReminder => 'task_reminder',
        dailyTasks => 'daily_tasks',
        dailySummary => 'daily_summary',
        peopleNotStarted => 'people_not_started',
        issuesUnhandled => 'issues_unhandled',
        lineProblem => 'line_problem',
        sectionsNotChecked => 'sections_not_checked',
        taskCancelled => 'task_cancelled',
        taskRestored => 'task_restored',
        voiceSummary => 'voice_summary',
        unknown => 'unknown',
      };
}

/// One row of the person's inbox. The database writes it; the app only
/// reads it and marks it read.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.data,
    required this.urgent,
    required this.createdAt,
    this.taskId,
    this.treeIssueId,
    this.operationPlanId,
    this.inventoryItemId,
    this.readAt,
  });

  static const columns = 'id, kind, task_id, tree_issue_id, operation_plan_id, '
      'inventory_item_id, data, urgent, created_at, read_at';

  final String id;
  final NotificationKind kind;
  final String? taskId;
  final String? treeIssueId;
  final String? operationPlanId;
  final String? inventoryItemId;

  /// What the line needs: task title and type, issue type and severity,
  /// counts, and so on.
  final Map<String, Object?> data;
  final bool urgent;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  /// Where tapping the line goes, or null when there is nothing to open.
  String? get route {
    if (taskId != null) return '/tasks/$taskId';
    if (treeIssueId != null) return '/issues/$treeIssueId';
    if (operationPlanId != null) return '/more/schedules/$operationPlanId';
    if (inventoryItemId != null) return '/more/inventory/item/$inventoryItemId';
    return switch (kind) {
      NotificationKind.dailyTasks => '/tasks',
      NotificationKind.dailySummary ||
      NotificationKind.peopleNotStarted =>
        '/home',
      NotificationKind.issuesUnhandled =>
        (int.tryParse(text('urgent') ?? '') ?? 0) > 0
            ? '/issues?severity=urgent'
            : '/issues?severity=high',
      NotificationKind.lineProblem => text('zone_id') == null
          ? '/issues'
          : '/issues?zone=${text('zone_id')}',
      NotificationKind.sectionsNotChecked => '/tasks/create-inspection',
      _ => null,
    };
  }

  String? text(String key) {
    final value = data[key];
    return value == null ? null : '$value';
  }

  AppNotification markedRead(DateTime at) => AppNotification(
        id: id,
        kind: kind,
        taskId: taskId,
        treeIssueId: treeIssueId,
        operationPlanId: operationPlanId,
        inventoryItemId: inventoryItemId,
        data: data,
        urgent: urgent,
        createdAt: createdAt,
        readAt: readAt ?? at,
      );

  factory AppNotification.fromJson(Map<String, Object?> json) =>
      AppNotification(
        id: json['id']! as String,
        kind: NotificationKind.fromJson(json['kind']! as String),
        taskId: json['task_id'] as String?,
        treeIssueId: json['tree_issue_id'] as String?,
        operationPlanId: json['operation_plan_id'] as String?,
        inventoryItemId: json['inventory_item_id'] as String?,
        data: Map<String, Object?>.unmodifiable(
          Map<String, Object?>.from(
            json['data'] as Map? ?? const <String, Object?>{},
          ),
        ),
        urgent: json['urgent'] as bool? ?? false,
        createdAt: DateTime.parse(json['created_at']! as String),
        readAt: json['read_at'] == null
            ? null
            : DateTime.parse(json['read_at']! as String),
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind.wireValue,
        'task_id': taskId,
        'tree_issue_id': treeIssueId,
        'operation_plan_id': operationPlanId,
        'inventory_item_id': inventoryItemId,
        'data': data,
        'urgent': urgent,
        'created_at': createdAt.toIso8601String(),
        'read_at': readAt?.toIso8601String(),
      };
}
