import 'package:al_wahat_farm_flutter/core/diagnostics/diag.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/features/tasks/data/task_repository.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_filter.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/sync_engine.dart';
import 'package:flutter/widgets.dart';

enum TaskWorkspaceStatus { idle, loading, ready, failure }

/// Still to be done by someone: not finished, waiting for review or
/// cancelled. Matches the dashboard's "open".
bool isOpenTask(FarmTask task) =>
    task.status == TaskStatus.draft ||
    task.status == TaskStatus.assigned ||
    task.status == TaskStatus.inProgress ||
    task.status == TaskStatus.returned;

class TaskWorkspaceSnapshot {
  TaskWorkspaceSnapshot({
    required this.status,
    required List<FarmTask> tasks,
    this.error,
    this.isRefreshing = false,
  }) : tasks = List<FarmTask>.unmodifiable(tasks);

  const TaskWorkspaceSnapshot.idle()
      : status = TaskWorkspaceStatus.idle,
        tasks = const <FarmTask>[],
        error = null,
        isRefreshing = false;

  final TaskWorkspaceStatus status;
  final List<FarmTask> tasks;
  final Object? error;
  final bool isRefreshing;
}

class TaskWorkspaceController extends ChangeNotifier {
  TaskWorkspaceController({
    required TaskRepository repository,
    required this.farmId,
  }) : _repository = repository;

  final TaskRepository _repository;
  final String farmId;

  TaskWorkspaceSnapshot _snapshot = const TaskWorkspaceSnapshot.idle();
  List<TaskAssignee> _assignableMembers = const <TaskAssignee>[];
  bool _membersLoading = false;
  Object? _membersError;

  TaskRepository get repository => _repository;
  TaskWorkspaceSnapshot get snapshot => _snapshot;
  List<TaskAssignee> get assignableMembers => _assignableMembers;
  bool get membersLoading => _membersLoading;
  Object? get membersError => _membersError;

  Future<void> load() async {
    Diag.hit('tasks.load');
    _snapshot = TaskWorkspaceSnapshot(
      status: TaskWorkspaceStatus.loading,
      tasks: _snapshot.tasks,
    );
    notifyListeners();
    await _fetch();
  }

  Future<void> refresh() async {
    Diag.hit('tasks.refresh');
    if (_snapshot.status == TaskWorkspaceStatus.loading ||
        _snapshot.isRefreshing) {
      return;
    }
    _snapshot = TaskWorkspaceSnapshot(
      status: _snapshot.tasks.isEmpty
          ? TaskWorkspaceStatus.loading
          : TaskWorkspaceStatus.ready,
      tasks: _snapshot.tasks,
      isRefreshing: _snapshot.tasks.isNotEmpty,
    );
    notifyListeners();
    await _fetch();
  }

  /// Cancels [taskIds] (owner or engineer) and reloads the list.
  Future<int> cancelTasks(List<String> taskIds, String reason) async {
    final count = await _repository.cancel(taskIds, reason: reason);
    await _reloadAfterChange();
    return count;
  }

  /// Deletes [taskIds] (owner only) and reloads the list.
  Future<int> deleteTasks(List<String> taskIds, String reason) async {
    final count = await _repository.delete(taskIds, reason: reason);
    await _reloadAfterChange();
    return count;
  }

  /// Puts a cancelled or deleted task back and reloads the list.
  Future<TaskRestoreResult> restoreTask(String taskId) async {
    final result = await _repository.restore(taskId);
    await _reloadAfterChange();
    return result;
  }

  /// A change made here should show at once, even when a refresh is
  /// already running (its answer may predate the change).
  Future<void> _reloadAfterChange() async {
    _snapshot = TaskWorkspaceSnapshot(
      status: _snapshot.tasks.isEmpty
          ? TaskWorkspaceStatus.loading
          : TaskWorkspaceStatus.ready,
      tasks: _snapshot.tasks,
      isRefreshing: _snapshot.tasks.isNotEmpty,
    );
    notifyListeners();
    await _fetch();
  }

  Future<void> loadAssignableMembers() async {
    if (_membersLoading || _assignableMembers.isNotEmpty) return;
    _membersLoading = true;
    _membersError = null;
    notifyListeners();
    try {
      _assignableMembers = List<TaskAssignee>.unmodifiable(
        await _repository.listAssignableMembers(farmId),
      );
    } catch (error) {
      _membersError = error;
    } finally {
      _membersLoading = false;
      notifyListeners();
    }
  }

  List<FarmTask> tasksForDay(DateTime day, {Iterable<FarmTask>? tasks}) {
    final target = _dateOnly(day);
    return (tasks ?? _snapshot.tasks)
        .where((task) => _effectiveTaskDate(task) == target)
        .toList(growable: false);
  }

  /// Compact date-to-count index used by the Tasks calendar. Scheduled dates
  /// take precedence over due dates through [_effectiveTaskDate], matching
  /// [tasksForDay] exactly.
  Map<DateTime, int> taskCountsForMonth(
    DateTime month, {
    Iterable<FarmTask>? tasks,
  }) {
    final counts = <DateTime, int>{};
    for (final task in tasks ?? _snapshot.tasks) {
      final date = _effectiveTaskDate(task);
      if (date == null ||
          date.year != month.year ||
          date.month != month.month) {
        continue;
      }
      counts.update(date, (count) => count + 1, ifAbsent: () => 1);
    }
    return Map<DateTime, int>.unmodifiable(counts);
  }

  /// Tasks that pass [filter]: everything but the status, unless
  /// [ignoreStatus], and everything but the date, unless [ignoreDate] (the
  /// calendar picks its own day). [myProfileId] resolves `person=me`;
  /// [sectionOf] finds a task's section, also through its tree or zone.
  ///
  /// Order: when any open status is chosen, overdue first (oldest at the
  /// top), then today, then upcoming, then undated. A list of closed tasks
  /// only (Done, Cancelled) shows the newest first.
  List<FarmTask> tasksFor(
    TaskFilter filter, {
    required DateTime today,
    String? myProfileId,
    String? Function(FarmTask task)? sectionOf,
    bool ignoreDate = false,
  }) {
    final day = _dateOnly(today);
    final matches = _snapshot.tasks
        .where((task) =>
            filter.statuses.contains(TaskStatusGroup.of(task.status)) &&
            _matchesOthers(task, filter,
                day: day,
                myProfileId: myProfileId,
                sectionOf: sectionOf,
                ignoreDate: ignoreDate))
        .toList();
    final closedOnly = filter.statuses.every((group) =>
        group == TaskStatusGroup.done || group == TaskStatusGroup.cancelled);
    matches.sort((a, b) {
      final left = _effectiveTaskDate(a);
      final right = _effectiveTaskDate(b);
      if (left == null || right == null) {
        return left == null ? (right == null ? 0 : 1) : -1;
      }
      return closedOnly ? right.compareTo(left) : left.compareTo(right);
    });
    return List<FarmTask>.unmodifiable(matches);
  }

  /// How many tasks each status choice holds under the other filters.
  Map<TaskStatusGroup, int> statusCounts(
    TaskFilter filter, {
    required DateTime today,
    String? myProfileId,
    String? Function(FarmTask task)? sectionOf,
    bool ignoreDate = false,
  }) {
    final day = _dateOnly(today);
    final counts = <TaskStatusGroup, int>{
      for (final group in TaskStatusGroup.values) group: 0,
    };
    for (final task in _snapshot.tasks) {
      if (!_matchesOthers(task, filter,
          day: day,
          myProfileId: myProfileId,
          sectionOf: sectionOf,
          ignoreDate: ignoreDate)) {
        continue;
      }
      counts.update(TaskStatusGroup.of(task.status), (count) => count + 1);
    }
    return Map<TaskStatusGroup, int>.unmodifiable(counts);
  }

  bool _matchesOthers(
    FarmTask task,
    TaskFilter filter, {
    required DateTime day,
    required String? myProfileId,
    required String? Function(FarmTask task)? sectionOf,
    required bool ignoreDate,
  }) {
    final date = _effectiveTaskDate(task);
    final dateMatch = ignoreDate ||
        switch (filter.date) {
          null => true,
          TaskDateFilter.overdue =>
            isOpenTask(task) && date != null && date.isBefore(day),
          TaskDateFilter.today => date == day,
          TaskDateFilter.week => date != null &&
              !date.isBefore(day) &&
              date.isBefore(day.add(const Duration(days: 7))),
          TaskDateFilter.none => date == null,
        };
    if (!dateMatch) return false;
    final person = filter.person;
    final personMatch = switch (person) {
      null => true,
      TaskFilter.nobody => task.assigneeIds.isEmpty,
      TaskFilter.me =>
        myProfileId != null && task.assigneeIds.contains(myProfileId),
      _ => task.assigneeIds.contains(person),
    };
    if (!personMatch) return false;
    if (filter.sectionId != null &&
        (sectionOf ?? (task) => task.sectionId)(task) != filter.sectionId) {
      return false;
    }
    if (filter.types.isNotEmpty && !filter.types.contains(task.type)) {
      return false;
    }
    if (filter.priorities.isNotEmpty &&
        !filter.priorities.contains(task.priority)) {
      return false;
    }
    return true;
  }

  /// Whether [task] is still open and dated before [today].
  bool isOverdue(FarmTask task, DateTime today) {
    final date = _effectiveTaskDate(task);
    return isOpenTask(task) && date != null && date.isBefore(_dateOnly(today));
  }

  FarmTask? taskById(String id) {
    for (final task in _snapshot.tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  Future<void> _fetch() async {
    try {
      _snapshot = TaskWorkspaceSnapshot(
        status: TaskWorkspaceStatus.ready,
        tasks: await _repository.listForFarm(farmId),
      );
    } catch (error) {
      _snapshot = TaskWorkspaceSnapshot(
        status: TaskWorkspaceStatus.failure,
        tasks: _snapshot.tasks,
        error: error,
      );
    }
    notifyListeners();
  }
}

class TaskWorkspaceScope extends InheritedWidget {
  const TaskWorkspaceScope({
    required this.controller,
    required super.child,
    super.key,
  });

  final TaskWorkspaceController controller;

  static TaskWorkspaceController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<TaskWorkspaceScope>()
      ?.controller;

  @override
  bool updateShouldNotify(TaskWorkspaceScope oldWidget) =>
      oldWidget.controller != controller;
}

class TaskWorkspaceProvider extends StatefulWidget {
  const TaskWorkspaceProvider({
    required this.farmId,
    required this.repository,
    required this.child,
    this.syncEngine,
    super.key,
  });

  final String farmId;
  final TaskRepository repository;
  final Widget child;
  final SyncEngine? syncEngine;

  @override
  State<TaskWorkspaceProvider> createState() => _TaskWorkspaceProviderState();
}

class _TaskWorkspaceProviderState extends State<TaskWorkspaceProvider> {
  late TaskWorkspaceController _controller;
  int? _lastSyncMillis;

  @override
  void initState() {
    super.initState();
    _controller = _createController();
    _listenToSync();
  }

  @override
  void didUpdateWidget(TaskWorkspaceProvider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.syncEngine != widget.syncEngine) {
      oldWidget.syncEngine?.removeListener(_handleSync);
      _listenToSync();
    }
    if (oldWidget.farmId != widget.farmId ||
        oldWidget.repository != widget.repository) {
      _controller.dispose();
      _controller = _createController();
    }
  }

  TaskWorkspaceController _createController() => TaskWorkspaceController(
        repository: widget.repository,
        farmId: widget.farmId,
      )..load();

  @override
  void dispose() {
    widget.syncEngine?.removeListener(_handleSync);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TaskWorkspaceScope(
        controller: _controller,
        child: widget.child,
      );

  void _listenToSync() {
    _lastSyncMillis = widget.syncEngine?.lastSyncedAtMillis;
    widget.syncEngine?.addListener(_handleSync);
  }

  void _handleSync() {
    Diag.hit('tasks.onSync');
    final engine = widget.syncEngine;
    final completedAt = engine?.lastSyncedAtMillis;
    if (engine == null ||
        engine.isSyncing ||
        completedAt == null ||
        completedAt == _lastSyncMillis) {
      return;
    }
    _lastSyncMillis = completedAt;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.refresh();
    });
  }
}

String taskFailureMessage(AppLocalizations l10n, Object? error) =>
    switch (error) {
      OperationFailure(:final message) => message,
      _ => l10n.tasksFailureDefault,
    };

DateTime? _effectiveTaskDate(FarmTask task) {
  final scheduled = task.scheduledFor;
  if (scheduled != null) return _dateOnly(scheduled);
  final due = task.dueAt?.toLocal();
  return due == null ? null : _dateOnly(due);
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);
