import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';

/// The Tasks page's status choices: the 8 database statuses grouped by what
/// someone still has to do (TASKS_FILTERS_PLAN.md).
enum TaskStatusGroup {
  /// Nobody has pressed Start: no work recorded yet.
  newTask('new', <TaskStatus>{TaskStatus.draft, TaskStatus.assigned}),

  /// Started, or sent back by the engineer to redo.
  inProgress(
      'in_progress', <TaskStatus>{TaskStatus.inProgress, TaskStatus.returned}),

  /// Finished, waiting for the engineer.
  review('review', <TaskStatus>{TaskStatus.needsEngineerReview}),

  /// Finished, with or without the engineer's approval.
  done('done', <TaskStatus>{TaskStatus.completed, TaskStatus.approved}),

  /// Stopped; readable by the owner only.
  cancelled('cancelled', <TaskStatus>{TaskStatus.cancelled});

  const TaskStatusGroup(this.wireValue, this.statuses);

  final String wireValue;
  final Set<TaskStatus> statuses;

  static TaskStatusGroup of(TaskStatus status) =>
      values.firstWhere((group) => group.statuses.contains(status));

  static TaskStatusGroup? tryParse(String value) {
    for (final group in values) {
      if (group.wireValue == value) return group;
    }
    return null;
  }

  /// Only the owner role may see cancelled tasks.
  bool visibleTo(FarmRole role) => this != cancelled || role == FarmRole.owner;
}

enum TaskDateFilter {
  /// Still open and dated before today.
  overdue('overdue'),
  today('today'),

  /// Today and the 6 days after it.
  week('week'),

  /// No scheduled or due date.
  none('none');

  const TaskDateFilter(this.wireValue);

  final String wireValue;

  static TaskDateFilter? tryParse(String? value) {
    for (final filter in values) {
      if (filter.wireValue == value) return filter;
    }
    return null;
  }
}

/// Every filter of the Tasks page, kept in the page address so a link opens
/// it already filtered (`/tasks?status=new&date=overdue`).
class TaskFilter {
  const TaskFilter({
    this.statuses = defaultStatuses,
    this.date,
    this.person,
    this.sectionId,
    this.types = const <TaskType>{},
    this.priorities = const <TaskPriority>{},
    this.calendar = false,
  });

  /// What the page opens on: everything someone still has to act on.
  static const Set<TaskStatusGroup> defaultStatuses = <TaskStatusGroup>{
    TaskStatusGroup.newTask,
    TaskStatusGroup.inProgress,
    TaskStatusGroup.review,
  };

  /// `person=me`: the signed-in member.
  static const String me = 'me';

  /// `person=none`: nobody assigned.
  static const String nobody = 'none';

  final Set<TaskStatusGroup> statuses;
  final TaskDateFilter? date;

  /// A profile id, [me] or [nobody]; null for anyone.
  final String? person;
  final String? sectionId;
  final Set<TaskType> types;
  final Set<TaskPriority> priorities;
  final bool calendar;

  /// Reads the page address. Unknown values are ignored, so an old or
  /// mistyped link still opens the page. The dashboard's older
  /// `focus=` links are read as the matching filters.
  factory TaskFilter.fromQuery(Map<String, String> query) {
    Set<T> parseList<T>(String key, T? Function(String) parse) {
      final raw = query[key];
      if (raw == null || raw.isEmpty) return <T>{};
      return <T>{
        for (final part in raw.split(','))
          if (parse(part.trim()) case final T value) value,
      };
    }

    T? tryEnum<T>(T Function(String) fromJson, String value) {
      try {
        return fromJson(value);
      } on FormatException {
        return null;
      }
    }

    var statuses = query['status'] == 'all'
        ? TaskStatusGroup.values.toSet()
        : parseList('status', TaskStatusGroup.tryParse);
    var date = TaskDateFilter.tryParse(query['date']);
    var person = _nonEmpty(query['person']);

    switch (query['focus']) {
      case 'overdue':
        date ??= TaskDateFilter.overdue;
      case 'review':
        if (statuses.isEmpty) {
          statuses = <TaskStatusGroup>{TaskStatusGroup.review};
        }
      case 'unassigned':
        person ??= nobody;
        if (statuses.isEmpty) {
          statuses = <TaskStatusGroup>{
            TaskStatusGroup.newTask,
            TaskStatusGroup.inProgress,
          };
        }
      case 'in_progress':
        if (statuses.isEmpty) {
          statuses = <TaskStatusGroup>{TaskStatusGroup.inProgress};
        }
    }

    return TaskFilter(
      statuses: statuses.isEmpty ? defaultStatuses : statuses,
      date: date,
      person: person,
      sectionId: _nonEmpty(query['section']),
      types: parseList(
          'type', (value) => tryEnum<TaskType>(TaskType.fromJson, value)),
      priorities: parseList('priority',
          (value) => tryEnum<TaskPriority>(TaskPriority.fromJson, value)),
      calendar: query['view'] == 'calendar',
    );
  }

  /// Whether the address used the dashboard's older `focus=` form.
  static bool isLegacyQuery(Map<String, String> query) =>
      query.containsKey('focus');

  bool get hasDefaultStatuses => _sameSet(statuses, defaultStatuses);

  /// No filter beyond the default status choice.
  bool get isDefault =>
      hasDefaultStatuses &&
      date == null &&
      person == null &&
      sectionId == null &&
      types.isEmpty &&
      priorities.isEmpty;

  /// The number of filters in use besides Status.
  int get extraFilterCount =>
      (date == null ? 0 : 1) +
      (person == null ? 0 : 1) +
      (sectionId == null ? 0 : 1) +
      (types.isEmpty ? 0 : 1) +
      (priorities.isEmpty ? 0 : 1);

  /// Drops what this role may not see (cancelled tasks are the owner's).
  TaskFilter forRole(FarmRole role) {
    final allowed = statuses.where((group) => group.visibleTo(role)).toSet();
    if (allowed.length == statuses.length) return this;
    return copyWith(statuses: allowed.isEmpty ? defaultStatuses : allowed);
  }

  Map<String, String> toQuery() {
    String joinOrdered<T>(Set<T> values, List<T> order, String Function(T) w) =>
        order.where(values.contains).map(w).join(',');

    return <String, String>{
      if (!hasDefaultStatuses)
        'status': _sameSet(statuses, TaskStatusGroup.values.toSet())
            ? 'all'
            : joinOrdered(
                statuses, TaskStatusGroup.values, (group) => group.wireValue),
      if (date != null) 'date': date!.wireValue,
      if (person != null) 'person': person!,
      if (sectionId != null) 'section': sectionId!,
      if (types.isNotEmpty)
        'type': joinOrdered(types, TaskType.values, (type) => type.wireValue),
      if (priorities.isNotEmpty)
        'priority': joinOrdered(priorities,
            TaskPriority.values.reversed.toList(), (priority) => priority.name),
      if (calendar) 'view': 'calendar',
    };
  }

  /// The in-app location, such as `/tasks?status=new`.
  String get location {
    final query = toQuery();
    if (query.isEmpty) return '/tasks';
    final encoded = query.entries
        .map((entry) =>
            '${entry.key}=${Uri.encodeQueryComponent(entry.value).replaceAll('%2C', ',')}')
        .join('&');
    return '/tasks?$encoded';
  }

  TaskFilter copyWith({
    Set<TaskStatusGroup>? statuses,
    TaskDateFilter? Function()? date,
    String? Function()? person,
    String? Function()? sectionId,
    Set<TaskType>? types,
    Set<TaskPriority>? priorities,
    bool? calendar,
  }) =>
      TaskFilter(
        statuses: statuses ?? this.statuses,
        date: date == null ? this.date : date(),
        person: person == null ? this.person : person(),
        sectionId: sectionId == null ? this.sectionId : sectionId(),
        types: types ?? this.types,
        priorities: priorities ?? this.priorities,
        calendar: calendar ?? this.calendar,
      );

  /// Keeps the Status choice and the view; clears every other filter.
  TaskFilter cleared() => TaskFilter(statuses: statuses, calendar: calendar);

  @override
  bool operator ==(Object other) =>
      other is TaskFilter &&
      _sameSet(other.statuses, statuses) &&
      other.date == date &&
      other.person == person &&
      other.sectionId == sectionId &&
      _sameSet(other.types, types) &&
      _sameSet(other.priorities, priorities) &&
      other.calendar == calendar;

  @override
  int get hashCode => Object.hash(
        Object.hashAllUnordered(statuses),
        date,
        person,
        sectionId,
        Object.hashAllUnordered(types),
        Object.hashAllUnordered(priorities),
        calendar,
      );

  @override
  String toString() => 'TaskFilter($location)';
}

bool _sameSet<T>(Set<T> a, Set<T> b) =>
    a.length == b.length && a.containsAll(b);

String? _nonEmpty(String? value) =>
    value == null || value.trim().isEmpty ? null : value.trim();
