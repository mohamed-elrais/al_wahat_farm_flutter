import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/l10n/domain_labels.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/paper_background.dart';
import 'package:al_wahat_farm_flutter/core/widgets/section_refresh.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/farm/presentation/farm_hierarchy_gate.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_month_calendar.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_removal.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_widgets.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_filter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

enum TaskPageView { list, calendar }

class TasksScreen extends StatefulWidget {
  const TasksScreen({
    this.controller,
    this.role,
    this.hierarchy,
    this.now,
    this.onOpenTask,
    this.onOpenInspection,
    this.onCreateTask,
    this.onOpenReviews,
    this.initialFilter,
    this.legacyLink = false,
    this.myProfileId,
    super.key,
  });

  final TaskWorkspaceController? controller;
  final FarmRole? role;
  final FarmHierarchy? hierarchy;
  final DateTime Function()? now;
  final ValueChanged<String>? onOpenTask;
  final ValueChanged<String>? onOpenInspection;
  final VoidCallback? onCreateTask;
  final VoidCallback? onOpenReviews;

  /// The filters in the page address (`/tasks?status=new&date=overdue`).
  /// Null when the address carries none: the page keeps the filters it
  /// has, so coming back from a task keeps the list as it was.
  final TaskFilter? initialFilter;

  /// The address used the older `focus=` form; it is rewritten.
  final bool legacyLink;

  /// The signed-in member, for `person=me`; read from the session when null.
  final String? myProfileId;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> with SectionReturnAware {
  late DateTime _selectedDate;
  late DateTime _visibleMonth;
  final GlobalKey _calendarResultsKey = GlobalKey();
  TaskFilter _filter = const TaskFilter();

  /// Tasks ticked for Cancel or Delete (a long-press starts selecting).
  final Set<String> _selected = <String>{};

  bool _canSelect(FarmRole role, FarmTask task) =>
      canCancelTask(role, task) || canDeleteTask(role, task);

  void _toggle(String taskId) => setState(() {
        if (!_selected.remove(taskId)) _selected.add(taskId);
      });

  @override
  void initState() {
    super.initState();
    _selectedDate = _currentDate();
    _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
    _filter = widget.initialFilter ?? const TaskFilter();
    if (widget.legacyLink) _syncAddress();
  }

  /// The Tasks tab stays alive, so a new link arrives as an update. An
  /// address with no filters (the back button of a task) keeps the current
  /// filters and puts them back in the address.
  @override
  void didUpdateWidget(TasksScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final linked = widget.initialFilter;
    if (linked == null) {
      if (oldWidget.initialFilter != null || !_filter.isDefault) {
        _syncAddress();
      }
      return;
    }
    if (linked != oldWidget.initialFilter && linked != _filter) {
      _filter = linked;
    }
    if (widget.legacyLink) _syncAddress();
  }

  TaskPageView get _pageView =>
      _filter.calendar ? TaskPageView.calendar : TaskPageView.list;

  /// Applies [filter] and writes it to the page address, so a refresh, the
  /// Back button or a copied link shows the same list.
  void _setFilter(TaskFilter filter) {
    if (filter == _filter) return;
    setState(() => _filter = filter);
    _syncAddress();
  }

  void _syncAddress() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = GoRouter.maybeOf(context);
      if (router == null) return;
      final location = _filter.location;
      final current = router.routerDelegate.currentConfiguration.uri;
      // Only rewrite the list's own address, never a task's page on top.
      if (current.path != '/tasks' || current.toString() == location) return;
      router.go(location);
    });
  }

  /// Returning to the Tasks section re-pulls the list (new/updated tasks
  /// from schedules, reviews or other members) while keeping the current
  /// data on screen — refresh() no-ops when one is already in flight.
  @override
  void onSectionReturn() {
    (widget.controller ?? TaskWorkspaceScope.maybeOf(context))?.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller ?? TaskWorkspaceScope.maybeOf(context);
    final role = widget.role ??
        OperationalContextScope.maybeOf(context)?.selectedMembership.role;
    final hierarchy =
        widget.hierarchy ?? FarmHierarchyScope.maybeOf(context)?.hierarchy;

    return PaperBackground(
      child: Material(
        type: MaterialType.transparency,
        child: controller == null || role == null
            ? Center(child: Text(context.l10n.taskWorkspaceUnavailable))
            : ListenableBuilder(
                listenable: controller,
                builder: (context, _) => _buildList(
                  context,
                  controller,
                  role,
                  hierarchy,
                ),
              ),
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    TaskWorkspaceController controller,
    FarmRole role,
    FarmHierarchy? hierarchy,
  ) {
    final snapshot = controller.snapshot;
    final today = _currentDate();
    final filter = _filter.forRole(role);
    final myProfileId = widget.myProfileId ??
        OperationalContextScope.maybeOf(context)?.selectedMembership.profileId;
    final sectionOf = _sectionResolver(hierarchy);
    if (filter.person != null &&
        filter.person != TaskFilter.me &&
        filter.person != TaskFilter.nobody &&
        controller.assignableMembers.isEmpty &&
        !controller.membersLoading &&
        controller.membersError == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => controller.loadAssignableMembers(),
      );
    }
    final calendar = _pageView == TaskPageView.calendar;
    final listTasks = controller.tasksFor(
      filter,
      today: today,
      myProfileId: myProfileId,
      sectionOf: sectionOf,
      ignoreDate: calendar,
    );
    final counts = controller.statusCounts(
      filter,
      today: today,
      myProfileId: myProfileId,
      sectionOf: sectionOf,
      ignoreDate: calendar,
    );
    final calendarTasks =
        controller.tasksForDay(_selectedDate, tasks: listTasks);
    final selectedTasks = <FarmTask>[
      for (final task in snapshot.tasks)
        if (_selected.contains(task.id) && _canSelect(role, task)) task,
    ];
    if (selectedTasks.length != _selected.length) {
      // Some left the list or can no longer be changed (after a refresh).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _selected
          ..clear()
          ..addAll(selectedTasks.map((task) => task.id)));
      });
    }
    return Stack(
      children: <Widget>[
        _listView(context, controller, role, hierarchy, filter, today,
            listTasks, counts, calendar, calendarTasks),
        if (selectedTasks.isNotEmpty)
          PositionedDirectional(
            start: 16,
            end: 16,
            bottom: 16,
            child: _SelectionBar(
              tasks: selectedTasks,
              role: role,
              onCancel: () => _removeSelected(
                  context, controller, TaskRemovalMode.cancel, selectedTasks),
              onDelete: () => _removeSelected(
                  context, controller, TaskRemovalMode.delete, selectedTasks),
              onDone: () => setState(_selected.clear),
            ),
          ),
      ],
    );
  }

  Future<void> _removeSelected(
    BuildContext context,
    TaskWorkspaceController controller,
    TaskRemovalMode mode,
    List<FarmTask> tasks,
  ) async {
    final done = await removeTasksWithUndo(
      context,
      workspace: controller,
      mode: mode,
      tasks: tasks,
    );
    if (done && mounted) setState(_selected.clear);
  }

  Widget _listView(
    BuildContext context,
    TaskWorkspaceController controller,
    FarmRole role,
    FarmHierarchy? hierarchy,
    TaskFilter filter,
    DateTime today,
    List<FarmTask> listTasks,
    Map<TaskStatusGroup, int> counts,
    bool calendar,
    List<FarmTask> calendarTasks,
  ) {
    final snapshot = controller.snapshot;
    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView(
        key: const Key('tasks-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 110),
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Eyebrow(context.l10n.tasksEyebrow),
                    const SizedBox(height: 6),
                    Text(
                      context.l10n.tasksTitle,
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                  ],
                ),
              ),
              if (role.canManageTasks)
                FilledButton.icon(
                  key: const Key('create-task-button'),
                  onPressed:
                      widget.onCreateTask ?? () => context.go('/tasks/create'),
                  icon: const Icon(Icons.add),
                  label: Text(context.l10n.tasksCreate),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (role.canManageTasks) ...<Widget>[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                key: const Key('create-inspection-button'),
                onPressed: () => context.go('/tasks/create-inspection'),
                icon: const Icon(Icons.route_outlined),
                label: Text(context.l10n.inspectionCreateTitle),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SegmentedButton<TaskPageView>(
                key: const Key('tasks-view-switch'),
                segments: <ButtonSegment<TaskPageView>>[
                  ButtonSegment<TaskPageView>(
                    value: TaskPageView.list,
                    icon: const Icon(Icons.view_list_outlined),
                    label: Text(
                      context.l10n.tasksViewList,
                      key: const Key('tasks-list-view'),
                    ),
                  ),
                  ButtonSegment<TaskPageView>(
                    value: TaskPageView.calendar,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(
                      context.l10n.tasksViewCalendar,
                      key: const Key('tasks-calendar-view'),
                    ),
                  ),
                ],
                selected: <TaskPageView>{_pageView},
                onSelectionChanged: (selection) => _setFilter(
                  _filter.copyWith(
                    calendar: selection.single == TaskPageView.calendar,
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('tasks-issues-shortcut'),
                onPressed: () => context.go('/issues'),
                icon: const Icon(Icons.report_problem_outlined, size: 18),
                label: Text(context.l10n.issuesTitle),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _StatusChips(
            role: role,
            selected: filter.statuses,
            counts: counts,
            onChanged: (statuses) =>
                _setFilter(_filter.copyWith(statuses: statuses)),
          ),
          const SizedBox(height: 8),
          _FilterBar(
            filter: filter,
            calendar: calendar,
            labels: _filterChipLabels(context, controller, filter, hierarchy),
            onOpenSheet: () => _openFilterSheet(
              context,
              controller,
              role,
              hierarchy,
            ),
            onClear: _setFilter,
            onClearAll: () => _setFilter(
              TaskFilter(calendar: _filter.calendar),
            ),
            onShare: () => _copyLink(context),
          ),
          if (role.seesManagerPages) ...<Widget>[
            const SizedBox(height: 10),
            _ReviewQueueEntry(
              count: snapshot.tasks
                  .where(
                      (task) => task.status == TaskStatus.needsEngineerReview)
                  .length,
              onTap: widget.onOpenReviews ?? () => context.go('/tasks/reviews'),
            ),
          ],
          if (snapshot.isRefreshing) ...<Widget>[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: 14),
          if (snapshot.status == TaskWorkspaceStatus.loading &&
              snapshot.tasks.isEmpty)
            _TaskMessage(
              icon: Icons.cloud_sync_outlined,
              title: context.l10n.tasksLoadingTitle,
              message: context.l10n.tasksLoadingMessage,
              progress: true,
            )
          else if (snapshot.status == TaskWorkspaceStatus.failure &&
              snapshot.tasks.isEmpty)
            _TaskMessage(
              icon: Icons.sync_problem_outlined,
              title: context.l10n.tasksLoadFailedTitle,
              message: taskFailureMessage(context.l10n, snapshot.error),
              action: OutlinedButton(
                onPressed: controller.refresh,
                child: Text(context.l10n.commonRetry),
              ),
            )
          else ...<Widget>[
            if (snapshot.status == TaskWorkspaceStatus.failure)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: MaterialBanner(
                  content:
                      Text(taskFailureMessage(context.l10n, snapshot.error)),
                  actions: <Widget>[
                    TextButton(
                      onPressed: controller.refresh,
                      child: Text(context.l10n.commonRetry),
                    ),
                  ],
                ),
              ),
            if (_pageView == TaskPageView.list) ...<Widget>[
              if (listTasks.isEmpty && !filter.isDefault)
                _TaskMessage(
                  icon: Icons.task_alt_outlined,
                  title: context.l10n.tasksFilterEmptyTitle,
                  message: context.l10n.tasksFilterEmptyMessage,
                )
              else if (listTasks.isEmpty)
                _TaskMessage(
                  icon: Icons.task_alt_outlined,
                  title: context.l10n.tasksEmptyAllTitle,
                  message: role.canManageTasks
                      ? context.l10n.tasksEmptyManager
                      : role.isReadOnly
                          ? context.l10n.tasksEmptyObserver
                          : context.l10n.tasksEmptyWorker,
                )
              else
                ..._taskTiles(
                    context, listTasks, hierarchy, controller, today, role),
            ] else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TaskMonthCalendar(
                    visibleMonth: _visibleMonth,
                    selectedDate: _selectedDate,
                    today: today,
                    taskCounts: controller.taskCountsForMonth(
                      _visibleMonth,
                      tasks: listTasks,
                    ),
                    onDateSelected: _selectCalendarDate,
                    onPreviousMonth: () => _moveMonth(-1),
                    onNextMonth: () => _moveMonth(1),
                    onToday: _showToday,
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    key: _calendarResultsKey,
                    width: double.infinity,
                    child: Text(
                      context.l10n.tasksCalendarTasksForDate(
                        MaterialLocalizations.of(context)
                            .formatFullDate(_selectedDate),
                      ),
                      key: const Key('tasks-calendar-selected-date-title'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (calendarTasks.isEmpty)
                    _TaskMessage(
                      icon: Icons.event_available_outlined,
                      title: context.l10n.tasksCalendarNoTasksTitle,
                      message: role.canManageTasks
                          ? context.l10n.tasksCalendarNoTasksManager
                          : role.isReadOnly
                              ? context.l10n.tasksCalendarNoTasksObserver
                              : context.l10n.tasksCalendarNoTasksWorker,
                    )
                  else
                    ..._taskTiles(context, calendarTasks, hierarchy, controller,
                        today, role),
                ],
              ),
          ],
        ],
      ),
    );
  }

  List<Widget> _taskTiles(
    BuildContext context,
    List<FarmTask> tasks,
    FarmHierarchy? hierarchy,
    TaskWorkspaceController controller,
    DateTime today,
    FarmRole role,
  ) =>
      <Widget>[
        for (final task in tasks) ...<Widget>[
          _TaskTile(
            task: task,
            hierarchy: hierarchy,
            overdue: controller.isOverdue(task, today),
            selecting: _selected.isNotEmpty,
            selected: _selected.contains(task.id),
            onTap: _selected.isNotEmpty
                ? (_canSelect(role, task) ? () => _toggle(task.id) : null)
                : () => _openTask(context, task),
            onLongPress: _canSelect(role, task) ? () => _toggle(task.id) : null,
          ),
          const SizedBox(height: 10),
        ],
      ];

  void _openTask(BuildContext context, FarmTask task) {
    if (task.isPendingSync) {
      if (task.hasInspectionSetup) {
        final callback = widget.onOpenInspection;
        if (callback != null) {
          callback(task.id);
        } else {
          context.go('/tasks/${task.id}/inspection');
        }
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.taskPendingSyncOpen)),
      );
      return;
    }
    final callback = widget.onOpenTask;
    if (callback != null) {
      callback(task.id);
    } else {
      context.go('/tasks/${task.id}');
    }
  }

  /// A task's section: its own, or its tree's, or its zone's.
  String? Function(FarmTask task) _sectionResolver(FarmHierarchy? hierarchy) {
    if (hierarchy == null) return (task) => task.sectionId;
    final treeSections = <String, String>{
      for (final tree in hierarchy.trees) tree.id: tree.sectionId,
    };
    final zoneSections = <String, String>{
      for (final zone in hierarchy.zones) zone.id: zone.sectionId,
    };
    return (task) =>
        task.sectionId ??
        treeSections[task.treeId] ??
        zoneSections[task.irrigationZoneId];
  }

  /// The chip text for each filter in use besides Status.
  Map<_ExtraFilter, String> _filterChipLabels(
    BuildContext context,
    TaskWorkspaceController controller,
    TaskFilter filter,
    FarmHierarchy? hierarchy,
  ) {
    final l10n = context.l10n;
    final labels = <_ExtraFilter, String>{};
    if (filter.date != null) {
      labels[_ExtraFilter.date] = _dateLabel(l10n, filter.date!);
    }
    final person = filter.person;
    if (person != null) {
      labels[_ExtraFilter.person] = switch (person) {
        TaskFilter.me => l10n.tasksPersonMe,
        TaskFilter.nobody => l10n.tasksPersonNobody,
        _ => _personName(controller, person) ?? l10n.tasksFocusPerson,
      };
    }
    final sectionId = filter.sectionId;
    if (sectionId != null) {
      final section = hierarchy?.sectionById(sectionId);
      labels[_ExtraFilter.section] = section == null
          ? l10n.targetSectionGeneric
          : l10n.targetSection(section.code);
    }
    if (filter.types.isNotEmpty) {
      labels[_ExtraFilter.type] = TaskType.values
          .where(filter.types.contains)
          .map((type) => type.localizedLabel(l10n))
          .join(', ');
    }
    if (filter.priorities.isNotEmpty) {
      labels[_ExtraFilter.priority] = TaskPriority.values.reversed
          .where(filter.priorities.contains)
          .map((priority) => priority.localizedLabel(l10n))
          .join(', ');
    }
    return labels;
  }

  String? _personName(TaskWorkspaceController controller, String profileId) {
    for (final member in controller.assignableMembers) {
      if (member.profileId == profileId) return member.fullName;
    }
    return null;
  }

  Future<void> _openFilterSheet(
    BuildContext context,
    TaskWorkspaceController controller,
    FarmRole role,
    FarmHierarchy? hierarchy,
  ) async {
    if (role.canManageTasks || role.seesManagerPages) {
      controller.loadAssignableMembers();
    }
    final result = await showModalBottomSheet<TaskFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => ListenableBuilder(
        listenable: controller,
        builder: (sheetContext, __) => _TaskFilterSheet(
          initial: _filter,
          members: controller.assignableMembers,
          sections: hierarchy?.sections ?? const <FarmSection>[],
          showDate: _pageView == TaskPageView.list,
        ),
      ),
    );
    if (result != null) _setFilter(result);
  }

  Future<void> _copyLink(BuildContext context) async {
    final location = _filter.copyWith(calendar: false).location;
    final base = kIsWeb
        ? '${Uri.base.origin}${Uri.base.path}'
        : 'https://al-wahat-farm.pages.dev/';
    await Clipboard.setData(ClipboardData(text: '$base#$location'));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.tasksLinkCopied)),
    );
  }

  void _selectCalendarDate(DateTime date) {
    setState(() => _selectedDate = date);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final resultsContext = _calendarResultsKey.currentContext;
      if (resultsContext == null) return;
      Scrollable.ensureVisible(
        resultsContext,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.05,
      );
    });
  }

  void _moveMonth(int offset) {
    final month = DateTime(
      _visibleMonth.year,
      _visibleMonth.month + offset,
    );
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    final selectedDay =
        _selectedDate.day > lastDay ? lastDay : _selectedDate.day;
    setState(() {
      _visibleMonth = month;
      _selectedDate = DateTime(month.year, month.month, selectedDay);
    });
  }

  void _showToday() {
    final today = _currentDate();
    setState(() {
      _selectedDate = today;
      _visibleMonth = DateTime(today.year, today.month);
    });
  }

  DateTime _currentDate() {
    final value = (widget.now ?? DateTime.now)();
    return DateTime(value.year, value.month, value.day);
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({
    required this.task,
    required this.hierarchy,
    required this.onTap,
    this.onLongPress,
    this.overdue = false,
    this.selecting = false,
    this.selected = false,
  });

  final FarmTask task;
  final FarmHierarchy? hierarchy;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool overdue;
  final bool selecting;
  final bool selected;

  @override
  Widget build(BuildContext context) => WahatCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          key: Key('task-${task.id}'),
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                OptionBadge(
                  task.type.visual,
                  semanticLabel: task.type.localizedLabel(context.l10n),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        task.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${taskTargetLabel(context.l10n, task, hierarchy)} · '
                        '${taskScheduleLabel(context.l10n, task)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          TaskStatusBadge(task.status),
                          if (task.isDeleted) const _DeletedBadge(),
                          if (overdue) const _OverdueBadge(),
                          if (task.isPendingSync) const _PendingSyncBadge(),
                          TaskPriorityLabel(task.priority),
                        ],
                      ),
                    ],
                  ),
                ),
                if (selecting)
                  Icon(
                    selected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    key: Key('task-select-${task.id}'),
                    color: selected
                        ? AppColors.green
                        : onTap == null
                            ? AppColors.line
                            : AppColors.muted,
                  )
                else
                  Icon(
                    task.isPendingSync ? Icons.sync : Icons.chevron_right,
                    color: task.isPendingSync ? AppColors.orange : null,
                  ),
              ],
            ),
          ),
        ),
      );
}

class _DeletedBadge extends StatelessWidget {
  const _DeletedBadge();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        key: const Key('task-deleted-badge'),
        decoration: BoxDecoration(
          color: AppColors.issue.withOpacity(0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(
            context.l10n.taskDeletedBadge,
            style: const TextStyle(
              color: AppColors.issue,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
}

/// Shown while tasks are ticked: how many, and Cancel / Delete for them.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.tasks,
    required this.role,
    required this.onCancel,
    required this.onDelete,
    required this.onDone,
  });

  final List<FarmTask> tasks;
  final FarmRole role;
  final VoidCallback onCancel;
  final VoidCallback onDelete;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canCancel = tasks.every((task) => canCancelTask(role, task));
    final canDelete = tasks.every((task) => canDeleteTask(role, task));
    return Material(
      key: const Key('tasks-selection-bar'),
      elevation: 6,
      color: AppColors.card,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.tasksSelectCount(tasks.length),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (canCancel)
              TextButton.icon(
                key: const Key('tasks-selection-cancel'),
                onPressed: onCancel,
                icon: const Icon(Icons.block),
                label: Text(l10n.tasksSelectCancel),
              ),
            if (role == FarmRole.owner && canDelete)
              TextButton.icon(
                key: const Key('tasks-selection-delete'),
                style: TextButton.styleFrom(foregroundColor: AppColors.issue),
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
                label: Text(l10n.tasksSelectDelete),
              ),
            IconButton(
              key: const Key('tasks-selection-done'),
              tooltip: l10n.tasksSelectDone,
              onPressed: onDone,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingSyncBadge extends StatelessWidget {
  const _PendingSyncBadge();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        key: const Key('task-pending-sync-badge'),
        decoration: BoxDecoration(
          color: AppColors.orange.withOpacity(0.12),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: AppColors.orange.withOpacity(0.35)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.sync, size: 12, color: AppColors.orange),
              const SizedBox(width: 4),
              Text(
                context.l10n.taskPendingSyncBadge,
                style: const TextStyle(
                  color: AppColors.orange,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );
}

class _ReviewQueueEntry extends StatelessWidget {
  const _ReviewQueueEntry({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => WahatCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          key: const Key('open-review-queue-button'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: <Widget>[
                const CircleAvatar(
                  backgroundColor: AppColors.softGreen,
                  foregroundColor: AppColors.green,
                  child: Icon(Icons.fact_check_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        context.l10n.reviewQueueEntryTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        count == 0
                            ? context.l10n.reviewQueueEntryNone
                            : context.l10n.reviewQueueEntryCount(count),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (count > 0)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.issue.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: AppColors.issue.withOpacity(0.35),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          color: AppColors.issue,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      );
}

class _TaskMessage extends StatelessWidget {
  const _TaskMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.progress = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  final bool progress;

  @override
  Widget build(BuildContext context) => WahatCard(
        child: Column(
          children: <Widget>[
            Icon(icon, size: 38, color: AppColors.green),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
            if (progress) ...<Widget>[
              const SizedBox(height: 16),
              const CircularProgressIndicator(),
            ],
            if (action != null) ...<Widget>[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      );
}

class _OverdueBadge extends StatelessWidget {
  const _OverdueBadge();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        key: const Key('task-overdue-badge'),
        decoration: BoxDecoration(
          color: AppColors.issue.withOpacity(0.10),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: AppColors.issue.withOpacity(0.35)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.schedule, size: 12, color: AppColors.issue),
              const SizedBox(width: 4),
              Text(
                context.l10n.tasksOverdueBadge,
                style: const TextStyle(
                  color: AppColors.issue,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );
}

enum _ExtraFilter { date, person, section, type, priority }

String _dateLabel(AppLocalizations l10n, TaskDateFilter date) => switch (date) {
      TaskDateFilter.overdue => l10n.tasksDateOverdue,
      TaskDateFilter.today => l10n.tasksDateToday,
      TaskDateFilter.week => l10n.tasksDateWeek,
      TaskDateFilter.none => l10n.tasksDateNone,
    };

String _statusGroupLabel(AppLocalizations l10n, TaskStatusGroup group) =>
    switch (group) {
      TaskStatusGroup.newTask => l10n.tasksStatusNew,
      TaskStatusGroup.inProgress => l10n.tasksStatusInProgress,
      TaskStatusGroup.review => l10n.tasksStatusReview,
      TaskStatusGroup.done => l10n.tasksStatusDone,
      TaskStatusGroup.cancelled => l10n.tasksStatusCancelled,
    };

/// Status first: one chip per choice the role may see, with its count.
/// At least one stays on.
class _StatusChips extends StatelessWidget {
  const _StatusChips({
    required this.role,
    required this.selected,
    required this.counts,
    required this.onChanged,
  });

  final FarmRole role;
  final Set<TaskStatusGroup> selected;
  final Map<TaskStatusGroup, int> counts;
  final ValueChanged<Set<TaskStatusGroup>> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
        key: const Key('tasks-status-filters'),
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final group in TaskStatusGroup.values)
            if (group.visibleTo(role))
              FilterChip(
                key: Key('tasks-status-${group.wireValue}'),
                label: Text(
                  context.l10n.tasksStatusChip(
                    _statusGroupLabel(context.l10n, group),
                    counts[group] ?? 0,
                  ),
                ),
                selected: selected.contains(group),
                onSelected: (on) {
                  final next = Set<TaskStatusGroup>.of(selected);
                  on ? next.add(group) : next.remove(group);
                  if (next.isNotEmpty) onChanged(next);
                },
              ),
        ],
      );
}

/// The Filters button, one removable chip per filter in use, Clear all
/// and Copy link.
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filter,
    required this.calendar,
    required this.labels,
    required this.onOpenSheet,
    required this.onClear,
    required this.onClearAll,
    required this.onShare,
  });

  final TaskFilter filter;
  final bool calendar;
  final Map<_ExtraFilter, String> labels;
  final VoidCallback onOpenSheet;
  final ValueChanged<TaskFilter> onClear;
  final VoidCallback onClearAll;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final count = filter.extraFilterCount;
    TaskFilter without(_ExtraFilter kind) => switch (kind) {
          _ExtraFilter.date => filter.copyWith(date: () => null),
          _ExtraFilter.person => filter.copyWith(person: () => null),
          _ExtraFilter.section => filter.copyWith(sectionId: () => null),
          _ExtraFilter.type => filter.copyWith(types: const <TaskType>{}),
          _ExtraFilter.priority =>
            filter.copyWith(priorities: const <TaskPriority>{}),
        };
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        OutlinedButton.icon(
          key: const Key('tasks-filters-button'),
          onPressed: onOpenSheet,
          icon: const Icon(Icons.tune, size: 18),
          label: Text(
            count == 0
                ? l10n.tasksFiltersButton
                : l10n.tasksFiltersButtonCount(count),
          ),
        ),
        for (final entry in labels.entries)
          if (!(calendar && entry.key == _ExtraFilter.date))
            InputChip(
              key: Key('tasks-filter-${entry.key.name}'),
              label: Text(entry.value),
              onDeleted: () => onClear(without(entry.key)),
              deleteButtonTooltipMessage: l10n.tasksFilterClear,
              onPressed: onOpenSheet,
            ),
        if (!filter.isDefault)
          TextButton.icon(
            key: const Key('tasks-filters-clear'),
            onPressed: onClearAll,
            icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
            label: Text(l10n.tasksFilterClearAll),
          ),
        IconButton(
          key: const Key('tasks-share-link'),
          tooltip: l10n.tasksShareLink,
          onPressed: onShare,
          icon: const Icon(Icons.link),
        ),
      ],
    );
  }
}

/// Date, Person, Section, Type and Priority. Changes apply when the
/// person taps Show tasks.
class _TaskFilterSheet extends StatefulWidget {
  const _TaskFilterSheet({
    required this.initial,
    required this.members,
    required this.sections,
    required this.showDate,
  });

  final TaskFilter initial;
  final List<TaskAssignee> members;
  final List<FarmSection> sections;
  final bool showDate;

  @override
  State<_TaskFilterSheet> createState() => _TaskFilterSheetState();
}

class _TaskFilterSheetState extends State<_TaskFilterSheet> {
  late TaskFilter _draft = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final person = _draft.person;
    final personKnown = person == null ||
        person == TaskFilter.me ||
        person == TaskFilter.nobody ||
        widget.members.any((member) => member.profileId == person);
    final sections = List<FarmSection>.of(widget.sections)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final sectionKnown = _draft.sectionId == null ||
        sections.any((section) => section.id == _draft.sectionId);

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text(text, style: theme.textTheme.titleSmall),
        );

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        key: const Key('tasks-filter-sheet'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(l10n.tasksFiltersTitle, style: theme.textTheme.titleLarge),
            if (widget.showDate) ...<Widget>[
              heading(l10n.tasksFilterDate),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  ChoiceChip(
                    key: const Key('tasks-sheet-date-any'),
                    label: Text(l10n.tasksDateAny),
                    selected: _draft.date == null,
                    onSelected: (_) => setState(
                        () => _draft = _draft.copyWith(date: () => null)),
                  ),
                  for (final date in TaskDateFilter.values)
                    ChoiceChip(
                      key: Key('tasks-sheet-date-${date.wireValue}'),
                      label: Text(_dateLabel(l10n, date)),
                      selected: _draft.date == date,
                      onSelected: (_) => setState(
                          () => _draft = _draft.copyWith(date: () => date)),
                    ),
                ],
              ),
            ],
            heading(l10n.tasksFilterPerson),
            DropdownButtonFormField<String?>(
              key: const Key('tasks-sheet-person'),
              value: personKnown ? person : null,
              isExpanded: true,
              items: <DropdownMenuItem<String?>>[
                DropdownMenuItem<String?>(
                    value: null, child: Text(l10n.tasksPersonAnyone)),
                DropdownMenuItem<String?>(
                    value: TaskFilter.me, child: Text(l10n.tasksPersonMe)),
                DropdownMenuItem<String?>(
                    value: TaskFilter.nobody,
                    child: Text(l10n.tasksPersonNobody)),
                for (final member in widget.members)
                  DropdownMenuItem<String?>(
                    value: member.profileId,
                    child: Text(member.fullName),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => _draft = _draft.copyWith(person: () => value)),
            ),
            if (sections.isNotEmpty) ...<Widget>[
              heading(l10n.tasksFilterSection),
              DropdownButtonFormField<String?>(
                key: const Key('tasks-sheet-section'),
                value: sectionKnown ? _draft.sectionId : null,
                isExpanded: true,
                items: <DropdownMenuItem<String?>>[
                  DropdownMenuItem<String?>(
                      value: null, child: Text(l10n.tasksSectionAll)),
                  for (final section in sections)
                    DropdownMenuItem<String?>(
                      value: section.id,
                      child: Text(l10n.targetSection(section.code)),
                    ),
                ],
                onChanged: (value) => setState(
                    () => _draft = _draft.copyWith(sectionId: () => value)),
              ),
            ],
            heading(l10n.tasksFilterType),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final type in TaskType.values)
                  FilterChip(
                    key: Key('tasks-sheet-type-${type.wireValue}'),
                    label: Text(type.localizedLabel(l10n)),
                    selected: _draft.types.contains(type),
                    onSelected: (on) => setState(() {
                      final next = Set<TaskType>.of(_draft.types);
                      on ? next.add(type) : next.remove(type);
                      _draft = _draft.copyWith(types: next);
                    }),
                  ),
              ],
            ),
            heading(l10n.tasksFilterPriority),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final priority in TaskPriority.values.reversed)
                  FilterChip(
                    key: Key('tasks-sheet-priority-${priority.name}'),
                    label: Text(priority.localizedLabel(l10n)),
                    selected: _draft.priorities.contains(priority),
                    onSelected: (on) => setState(() {
                      final next = Set<TaskPriority>.of(_draft.priorities);
                      on ? next.add(priority) : next.remove(priority);
                      _draft = _draft.copyWith(priorities: next);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                TextButton(
                  key: const Key('tasks-sheet-reset'),
                  onPressed: () => setState(() => _draft = _draft.cleared()),
                  child: Text(l10n.tasksFiltersReset),
                ),
                const Spacer(),
                FilledButton(
                  key: const Key('tasks-sheet-apply'),
                  onPressed: () => Navigator.of(context).pop(_draft),
                  child: Text(l10n.tasksFiltersApply),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
