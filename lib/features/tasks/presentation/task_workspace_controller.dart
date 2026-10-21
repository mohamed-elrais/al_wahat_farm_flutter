import 'package:al_wahat_farm_flutter/core/diagnostics/diag.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/features/tasks/data/task_repository.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/sync_engine.dart';
import 'package:flutter/widgets.dart';

enum TaskWorkspaceStatus { idle, loading, ready, failure }

/// The task lists the owner dashboard links to (`/tasks?focus=`).
enum TaskFocus {
  overdue,
  review,
  unassigned,
  inProgress;

  String get wireValue => switch (this) {
        overdue => 'overdue',
        review => 'review',
        unassigned => 'unassigned',
        inProgress => 'in_progress',
      };

  static TaskFocus? tryParse(String? value) {
    for (final focus in values) {
      if (focus.wireValue == value) return focus;
    }
    return null;
  }
}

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

  List<FarmTask> tasksForDay(DateTime day) {
    final target = _dateOnly(day);
    return _snapshot.tasks
        .where((task) => _effectiveTaskDate(task) == target)
        .toList(growable: false);
  }

  /// Compact date-to-count index used by the Tasks calendar. Scheduled dates
  /// take precedence over due dates through [_effectiveTaskDate], matching
  /// [tasksForDay] exactly.
  Map<DateTime, int> taskCountsForMonth(DateTime month) {
    final counts = <DateTime, int>{};
    for (final task in _snapshot.tasks) {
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

  /// Tasks for a dashboard link: [focus] narrows to one kind, [personId] to
  /// one person's open work and today's tasks. Newest date first.
  List<FarmTask> tasksMatching({
    required DateTime today,
    TaskFocus? focus,
    String? personId,
  }) {
    final day = _dateOnly(today);
    final matches = _snapshot.tasks.where((task) {
      final date = _effectiveTaskDate(task);
      final open = isOpenTask(task);
      final focusMatch = switch (focus) {
        null => true,
        TaskFocus.overdue => open && date != null && date.isBefore(day),
        TaskFocus.review => task.status == TaskStatus.needsEngineerReview,
        TaskFocus.unassigned => open && task.assigneeIds.isEmpty,
        TaskFocus.inProgress => task.status == TaskStatus.inProgress,
      };
      final personMatch = personId == null ||
          (task.assigneeIds.contains(personId) &&
              (open || date == day) &&
              task.status != TaskStatus.cancelled);
      return focusMatch && personMatch;
    }).toList();
    matches.sort((a, b) {
      final left = _effectiveTaskDate(a);
      final right = _effectiveTaskDate(b);
      if (left == null || right == null) {
        return left == null ? (right == null ? 0 : 1) : -1;
      }
      return right.compareTo(left);
    });
    return List<FarmTask>.unmodifiable(matches);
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
