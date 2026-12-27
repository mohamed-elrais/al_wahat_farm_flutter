import 'package:al_wahat_farm_flutter/features/dashboard/domain/owner_dashboard.dart';

/// The kinds of line in "Needs your attention", worst first.
enum AttentionKind {
  urgentIssues,
  highIssues,
  tasksToReview,
  overdueTasks,
  notStarted,
  unfinishedInspection,
  issuesToConfirm,
  unassignedTasks,
  stuckTasks,
  issuesWithoutTask,
  lowStock,
  blockedRun,
  noMinimums,
}

/// One line of the attention list: what it is, how many, and where its
/// button goes.
class AttentionItem {
  const AttentionItem(
    this.kind, {
    required this.count,
    required this.route,
    this.name,
    this.detail,
    this.date,
  });

  final AttentionKind kind;
  final int count;
  final String route;

  /// A section code, product or schedule name, or a person's name.
  final String? name;

  /// For stock: "8 / 12"; for inspections: "85 / 298".
  final String? detail;
  final DateTime? date;

  /// Shown, but not counted as needing attention.
  bool get isInfo => kind == AttentionKind.noMinimums;
}

/// The attention list for [dashboard], worst first. Lines with nothing to
/// do are left out.
List<AttentionItem> attentionItems(OwnerDashboard dashboard) {
  final a = dashboard.attention;
  final today = dashboard.today;
  final section = dashboard.sectionId;
  String issues(String query) =>
      '/issues?$query${section == null ? '' : '&section=$section'}';

  final notStarted = today.afterNoActivityCutoff
      ? today.people.where((person) => person.notStartedToday).toList()
      : const <PersonWork>[];

  return <AttentionItem>[
    if (a.urgentIssues > 0)
      AttentionItem(AttentionKind.urgentIssues,
          count: a.urgentIssues, route: issues('severity=urgent')),
    if (a.highIssues > 0)
      AttentionItem(AttentionKind.highIssues,
          count: a.highIssues, route: issues('severity=high')),
    if (a.tasksToReview > 0)
      AttentionItem(AttentionKind.tasksToReview,
          count: a.tasksToReview, route: '/tasks/reviews'),
    if (a.overdueTasks > 0)
      AttentionItem(AttentionKind.overdueTasks,
          count: a.overdueTasks,
          route: '/tasks?status=new,in_progress&date=overdue'),
    if (notStarted.isNotEmpty)
      AttentionItem(
        AttentionKind.notStarted,
        count: notStarted.length,
        name: notStarted.length == 1 ? notStarted.single.fullName : null,
        route: notStarted.length == 1
            ? '/tasks?person=${notStarted.single.profileId}'
            : '/tasks',
      ),
    for (final inspection in a.unfinishedInspections)
      AttentionItem(
        AttentionKind.unfinishedInspection,
        count: 1,
        name: inspection.sectionCode,
        detail: '${inspection.inspectedTrees} / ${inspection.totalTrees}',
        date: inspection.lastActivityAt,
        route: inspection.taskId == null
            ? '/tasks'
            : '/tasks/${inspection.taskId}',
      ),
    if (a.issuesToConfirm > 0)
      AttentionItem(AttentionKind.issuesToConfirm,
          count: a.issuesToConfirm, route: issues('status=in_review')),
    if (a.unassignedTasks > 0)
      AttentionItem(AttentionKind.unassignedTasks,
          count: a.unassignedTasks,
          route: '/tasks?status=new,in_progress&person=none'),
    if (a.stuckTasks > 0)
      AttentionItem(AttentionKind.stuckTasks,
          count: a.stuckTasks, route: '/tasks?status=in_progress'),
    if (a.issuesWithoutTask > 0)
      AttentionItem(AttentionKind.issuesWithoutTask,
          count: a.issuesWithoutTask, route: issues('status=open&assigned=no')),
    for (final item in a.lowStock)
      AttentionItem(
        AttentionKind.lowStock,
        count: 1,
        name: item.name,
        detail: '${_amount(item.quantity)} / ${_amount(item.minimumStock)}',
        route: '/more/inventory/item/${item.itemId}',
      ),
    for (final run in a.blockedRuns)
      AttentionItem(
        AttentionKind.blockedRun,
        count: 1,
        name: run.title,
        date: run.date,
        route: '/more/schedules/${run.planId}',
      ),
    if (a.itemsWithoutMinimum > 0)
      AttentionItem(AttentionKind.noMinimums,
          count: a.itemsWithoutMinimum, route: '/more/inventory'),
  ];
}

/// Whole numbers without decimals, others to at most two places.
String _amount(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}
