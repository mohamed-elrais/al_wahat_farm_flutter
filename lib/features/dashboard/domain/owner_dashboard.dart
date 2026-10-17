import 'package:al_wahat_farm_flutter/features/inventory/domain/inventory_models.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/schedules/domain/schedule_models.dart';

/// Every number on the owner dashboard, as returned by the database function
/// `get_owner_dashboard` (FARM_INSIGHTS_PLAN.md). The raw JSON is kept so the
/// dashboard can be cached and reopened offline.
class OwnerDashboard {
  OwnerDashboard._(this.json)
      : generatedAt = _date(json['generated_at']) ?? DateTime.now(),
        sectionId = json['section_id'] as String?,
        attention = DashboardAttention._(_map(json['attention'])),
        today = DashboardToday._(_map(json['today'])),
        coverage = DashboardCoverage._(_map(json['coverage'])),
        issues = DashboardIssues._(_map(json['issues'])),
        focus = _list(json['focus'])
            .map((row) => FocusZone._(_map(row)))
            .toList(growable: false),
        period = DashboardPeriod._(_map(json['period'])),
        coming = _list(json['coming'])
            .map((row) => ComingRun._(_map(row)))
            .where((run) => run.type != null)
            .toList(growable: false);

  factory OwnerDashboard.fromJson(Map<String, Object?> json) =>
      OwnerDashboard._(Map<String, Object?>.unmodifiable(json));

  final Map<String, Object?> json;
  final DateTime generatedAt;
  final String? sectionId;
  final DashboardAttention attention;
  final DashboardToday today;
  final DashboardCoverage coverage;
  final DashboardIssues issues;
  final List<FocusZone> focus;
  final DashboardPeriod period;
  final List<ComingRun> coming;
}

class DashboardAttention {
  DashboardAttention._(Map<String, Object?> json)
      : urgentIssues = _int(json['urgent_issues']),
        highIssues = _int(json['high_issues']),
        urgentHighUnassigned = _int(json['urgent_high_unassigned']),
        issuesToConfirm = _int(json['issues_to_confirm']),
        issuesWithoutTask = _int(json['issues_without_task']),
        tasksToReview = _int(json['tasks_to_review']),
        overdueTasks = _int(json['overdue_tasks']),
        unassignedTasks = _int(json['unassigned_tasks']),
        stuckTasks = _int(json['stuck_tasks']),
        itemsWithoutMinimum = _int(json['items_without_minimum']),
        unfinishedInspections = _list(json['unfinished_inspections'])
            .map((row) => UnfinishedInspection._(_map(row)))
            .toList(growable: false),
        lowStock = _list(json['low_stock'])
            .map((row) => LowStockItem._(_map(row)))
            .toList(growable: false),
        blockedRuns = _list(json['blocked_runs'])
            .map((row) => BlockedRun._(_map(row)))
            .toList(growable: false);

  final int urgentIssues;
  final int highIssues;
  final int urgentHighUnassigned;
  final int issuesToConfirm;
  final int issuesWithoutTask;
  final int tasksToReview;
  final int overdueTasks;
  final int unassignedTasks;
  final int stuckTasks;
  final int itemsWithoutMinimum;
  final List<UnfinishedInspection> unfinishedInspections;
  final List<LowStockItem> lowStock;
  final List<BlockedRun> blockedRuns;
}

class UnfinishedInspection {
  UnfinishedInspection._(Map<String, Object?> json)
      : sessionId = json['session_id']! as String,
        taskId = json['task_id'] as String?,
        sectionId = json['section_id'] as String?,
        sectionCode = json['section_code'] as String? ?? '',
        inspectedTrees = _int(json['inspected_trees']),
        totalTrees = _int(json['total_trees']),
        inspectorName = json['inspector_name'] as String?,
        lastActivityAt = _date(json['last_activity_at']);

  final String sessionId;
  final String? taskId;
  final String? sectionId;
  final String sectionCode;
  final int inspectedTrees;
  final int totalTrees;
  final String? inspectorName;
  final DateTime? lastActivityAt;
}

class LowStockItem {
  LowStockItem._(Map<String, Object?> json)
      : itemId = json['item_id']! as String,
        name = json['name'] as String? ?? '',
        unit = _unit(json['unit']),
        quantity = _double(json['quantity']),
        minimumStock = _double(json['minimum_stock']);

  final String itemId;
  final String name;
  final InventoryUnit? unit;
  final double quantity;
  final double minimumStock;
}

class BlockedRun {
  BlockedRun._(Map<String, Object?> json)
      : planId = json['operation_plan_id']! as String,
        title = json['title'] as String? ?? '',
        date = _date(json['operation_date']);

  final String planId;
  final String title;
  final DateTime? date;
}

class DashboardToday {
  DashboardToday._(Map<String, Object?> json)
      : date = _date(json['date']),
        localTime = json['local_time'] as String?,
        afterNoActivityCutoff = json['after_no_activity_cutoff'] == true,
        total = _int(json['total']),
        done = _int(json['done']),
        inProgress = _int(json['in_progress']),
        notStarted = _int(json['not_started']),
        people = _list(json['people'])
            .map((row) => PersonWork._(_map(row)))
            .toList(growable: false);

  final DateTime? date;
  final String? localTime;

  /// True from 10:00 farm time, when a person with work today and nothing
  /// started is flagged.
  final bool afterNoActivityCutoff;
  final int total;
  final int done;
  final int inProgress;
  final int notStarted;
  final List<PersonWork> people;
}

class PersonWork {
  PersonWork._(Map<String, Object?> json)
      : profileId = json['profile_id']! as String,
        fullName = json['full_name'] as String? ?? '',
        phoneNumber = json['phone_number'] as String?,
        role = json['role'] as String?,
        todayTotal = _int(json['today_total']),
        todayDone = _int(json['today_done']),
        inProgress = _int(json['in_progress']),
        openTotal = _int(json['open_total']),
        overdue = _int(json['overdue']),
        lastActivityAt = _latest(
          _date(json['last_activity_today']),
          _date(json['last_inspection_today']),
        );

  final String profileId;
  final String fullName;
  final String? phoneNumber;
  final String? role;
  final int todayTotal;
  final int todayDone;
  final int inProgress;
  final int openTotal;
  final int overdue;

  /// The newest thing this person did today (a task step or an inspected
  /// tree), or null.
  final DateTime? lastActivityAt;

  /// Has work today, none of it done, and nothing recorded today.
  bool get notStartedToday =>
      todayTotal > 0 && todayDone == 0 && lastActivityAt == null;
}

class DashboardCoverage {
  DashboardCoverage._(Map<String, Object?> json)
      : checkDays = _int(json['check_days'], fallback: 14),
        totalTrees = _int(json['total_trees']),
        checkedRecently = _int(json['checked_recently']),
        everChecked = _int(json['ever_checked']),
        nextSectionId = json['next_section_id'] as String?,
        sections = _list(json['sections'])
            .map((row) => SectionCoverage._(_map(row)))
            .toList(growable: false);

  final int checkDays;
  final int totalTrees;
  final int checkedRecently;
  final int everChecked;
  final String? nextSectionId;
  final List<SectionCoverage> sections;

  double get share => totalTrees == 0 ? 0 : checkedRecently / totalTrees;

  int get treesWithIssues =>
      sections.fold(0, (sum, section) => sum + section.treesWithIssues);

  /// Trees with an open issue among the trees ever inspected.
  double? get issueRate =>
      everChecked == 0 ? null : treesWithIssues / everChecked;

  SectionCoverage? sectionById(String? id) {
    for (final section in sections) {
      if (section.sectionId == id) return section;
    }
    return null;
  }
}

class SectionCoverage {
  SectionCoverage._(Map<String, Object?> json)
      : sectionId = json['section_id']! as String,
        code = json['code'] as String? ?? '',
        trees = _int(json['trees']),
        checkedRecently = _int(json['checked_recently']),
        everChecked = _int(json['ever_checked']),
        lastCheckedAt = _date(json['last_checked_at']),
        lastFullInspectionAt = _date(json['last_full_inspection_at']),
        treesWithIssues = _int(json['trees_with_issues']),
        openIssues = _int(json['open_issues']);

  final String sectionId;
  final String code;
  final int trees;
  final int checkedRecently;
  final int everChecked;
  final DateTime? lastCheckedAt;
  final DateTime? lastFullInspectionAt;
  final int treesWithIssues;
  final int openIssues;

  double get share => trees == 0 ? 0 : checkedRecently / trees;

  /// Shown as "not checked": nothing inspected inside the check window.
  bool get notChecked => checkedRecently == 0;

  double? get issueRate =>
      everChecked == 0 ? null : treesWithIssues / everChecked;
}

class DashboardIssues {
  DashboardIssues._(Map<String, Object?> json)
      : openTotal = _int(json['open_total']),
        treesWithIssues = _int(json['trees_with_issues']),
        inReview = _int(json['in_review']),
        bySeverity = <IssueSeverity, int>{
          for (final entry in _map(json['by_severity']).entries)
            if (_severity(entry.key) != null)
              _severity(entry.key)!: _int(entry.value),
        },
        byType = _types(_map(json['by_type']));

  final int openTotal;
  final int treesWithIssues;
  final int inReview;
  final Map<IssueSeverity, int> bySeverity;

  /// Most common first.
  final List<MapEntry<TreeIssueType, int>> byType;
}

class FocusZone {
  FocusZone._(Map<String, Object?> json)
      : zoneId = json['zone_id']! as String,
        zoneCode = json['zone_code'] as String? ?? '',
        sectionId = json['section_id'] as String?,
        sectionCode = json['section_code'] as String? ?? '',
        trees = _int(json['trees']),
        openIssues = _int(json['open_issues']),
        treesWithIssues = _int(json['trees_with_issues']),
        waterTrees = _int(json['water_trees']),
        urgent = _int(json['urgent']),
        high = _int(json['high']),
        oldIssues = _int(json['old_issues']),
        score = _int(json['score']),
        lineProblem = json['line_problem'] == true,
        mainType = _issueType(json['main_type']),
        lastCheckedAt = _date(json['last_checked_at']),
        assignableIssueIds = _list(json['assignable_issue_ids'])
            .whereType<String>()
            .toList(growable: false);

  final String zoneId;
  final String zoneCode;
  final String? sectionId;
  final String sectionCode;
  final int trees;
  final int openIssues;
  final int treesWithIssues;
  final int waterTrees;
  final int urgent;
  final int high;
  final int oldIssues;
  final int score;

  /// Water problems on at least a fifth of the zone's trees: check the
  /// valve and line before visiting trees one by one.
  final bool lineProblem;
  final TreeIssueType? mainType;
  final DateTime? lastCheckedAt;

  /// Confirmed open issues nobody is working on, which can go on one fix
  /// task.
  final List<String> assignableIssueIds;

  String get shortCode => shortZoneCode(zoneCode);
}

class DashboardPeriod {
  DashboardPeriod._(Map<String, Object?> json)
      : days = _int(json['days'], fallback: 7),
        found = _int(json['found']),
        fixed = _int(json['fixed']),
        dismissed = _int(json['dismissed']),
        foundBefore = _int(json['found_before']),
        fixedBefore = _int(json['fixed_before']),
        averageDaysToFix = _optionalDouble(json['avg_days_to_fix']),
        tasksDone = _int(json['tasks_done']),
        tasksDoneOnTime = _int(json['tasks_done_on_time']),
        tasksDoneWithDate = _int(json['tasks_done_with_date']),
        tasksReturned = _int(json['tasks_returned']),
        tasksReviewed = _int(json['tasks_reviewed']),
        weeks = _list(json['weeks'])
            .map((row) => WeekPoint._(_map(row)))
            .toList(growable: false);

  final int days;
  final int found;
  final int fixed;
  final int dismissed;
  final int foundBefore;
  final int fixedBefore;
  final double? averageDaysToFix;
  final int tasksDone;
  final int tasksDoneOnTime;
  final int tasksDoneWithDate;
  final int tasksReturned;
  final int tasksReviewed;

  /// Oldest first, the last one ending now.
  final List<WeekPoint> weeks;

  double? get onTimeShare =>
      tasksDoneWithDate == 0 ? null : tasksDoneOnTime / tasksDoneWithDate;
}

class WeekPoint {
  WeekPoint._(Map<String, Object?> json)
      : endsOn = _date(json['ends_on']),
        open = _int(json['open']),
        found = _int(json['found']),
        fixed = _int(json['fixed']);

  final DateTime? endsOn;
  final int open;
  final int found;
  final int fixed;
}

class ComingRun {
  ComingRun._(Map<String, Object?> json)
      : planId = json['operation_plan_id']! as String,
        title = json['title'] as String? ?? '',
        type = _planType(json['operation_type']),
        date = _date(json['operation_date']),
        targets = _int(json['targets']),
        farmWide = json['farm_wide'] == true,
        generated = _int(json['generated']),
        assigneeCount = _int(json['assignee_count']),
        stockShort = json['stock_short'] == true;

  final String planId;
  final String title;
  final OperationPlanType? type;
  final DateTime? date;
  final int targets;
  final bool farmWide;
  final int generated;

  /// Default people on the schedule; 0 means all workers.
  final int assigneeCount;
  final bool stockShort;
}

/// "SM01-05" from "IRR-ZCV-B-SM01-05": the submain and valve, which is
/// what people on the farm call the zone.
String shortZoneCode(String code) {
  final match = RegExp(r'(SM\d+-\d+)$').firstMatch(code);
  return match?.group(1) ?? code;
}

Map<String, Object?> _map(Object? value) =>
    value is Map ? Map<String, Object?>.from(value) : const <String, Object?>{};

List<Object?> _list(Object? value) =>
    value is List ? value : const <Object?>[];

int _int(Object? value, {int fallback = 0}) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? fallback;

double _double(Object? value) => _optionalDouble(value) ?? 0;

double? _optionalDouble(Object? value) => value is num
    ? value.toDouble()
    : value is String
        ? double.tryParse(value)
        : null;

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

DateTime? _latest(DateTime? a, DateTime? b) {
  if (a == null) return b;
  if (b == null) return a;
  return a.isAfter(b) ? a : b;
}

IssueSeverity? _severity(String value) {
  try {
    return IssueSeverity.fromJson(value);
  } on FormatException {
    return null;
  }
}

TreeIssueType? _issueType(Object? value) {
  if (value is! String) return null;
  try {
    return TreeIssueType.fromJson(value);
  } on FormatException {
    return null;
  }
}

OperationPlanType? _planType(Object? value) {
  if (value is! String) return null;
  try {
    return OperationPlanType.fromJson(value);
  } on FormatException {
    return null;
  }
}

InventoryUnit? _unit(Object? value) {
  if (value is! String) return null;
  try {
    return InventoryUnit.fromJson(value);
  } on FormatException {
    return null;
  }
}

/// Issue types merge in the app (the retired dripper type parses as the
/// current one), so counts are summed per app type.
List<MapEntry<TreeIssueType, int>> _types(Map<String, Object?> json) {
  final counts = <TreeIssueType, int>{};
  for (final entry in json.entries) {
    final type = _issueType(entry.key);
    if (type == null) continue;
    counts.update(type, (n) => n + _int(entry.value),
        ifAbsent: () => _int(entry.value));
  }
  final entries = counts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return List<MapEntry<TreeIssueType, int>>.unmodifiable(entries);
}
