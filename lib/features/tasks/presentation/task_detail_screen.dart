import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/l10n/domain_labels.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/media/photo_api.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/paper_background.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/core/app_services.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/inventory/domain/inventory_models.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_controller.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_item_image.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_screen.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/task_issue_work_card.dart';
import 'package:al_wahat_farm_flutter/features/schedules/domain/schedule_models.dart';
import 'package:al_wahat_farm_flutter/features/sync/presentation/sync_scope.dart';
import 'package:al_wahat_farm_flutter/features/tasks/data/offline_evidence_queue.dart';
import 'package:al_wahat_farm_flutter/features/farm/presentation/farm_hierarchy_gate.dart';
import 'package:al_wahat_farm_flutter/features/tasks/data/task_evidence_service.dart';
import 'package:al_wahat_farm_flutter/features/tasks/data/task_repository.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_evidence.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_detail_controller.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_photo_viewer.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_removal.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_widgets.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({
    required this.taskId,
    this.controller,
    this.workspace,
    this.hierarchy,
    this.role,
    this.userId,
    this.farmId,
    this.assignableMembers,
    this.photoUrls,
    this.inventoryController,
    this.planTitle,
    this.weedChain,
    this.stopWeedChain,
    super.key,
  });

  final String taskId;
  final TaskDetailController? controller;
  final TaskWorkspaceController? workspace;
  final FarmHierarchy? hierarchy;
  final FarmRole? role;
  final String? userId;
  final String? farmId;
  final List<TaskAssignee>? assignableMembers;

  /// Signed-URL resolver for evidence photos; injectable for tests. When
  /// null, a Supabase-backed one is created lazily (and skipped entirely
  /// when Supabase is not initialized, e.g. in widget tests).
  final TaskPhotoUrlProvider? photoUrls;

  /// Loads the product the task uses (name, photo, stock); injectable for
  /// tests. When null, the farm's inventory is loaded (cached offline).
  final InventoryController? inventoryController;

  /// The title of the schedule that created the task, shown to managers;
  /// injectable for tests. When null, it is read from `operation_plans`.
  final Future<String?> Function(String planId)? planTitle;

  /// The weed follow-up chain this task is the latest of, if any; default
  /// from Supabase (COLOR_BY_AND_REVIEW_PLAN.md B5).
  final Future<WeedChainInfo?> Function(String taskId)? weedChain;
  final Future<void> Function(String taskId)? stopWeedChain;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  TaskDetailController? _controller;
  TaskWorkspaceController? _workspace;
  bool _ownsController = false;
  bool _membersRequested = false;
  bool _issueWorkBlocksCompletion = false;
  TaskPhotoUrlProvider? _photoUrls;
  bool _photoUrlsResolved = false;
  InventoryController? _inventory;
  bool _ownsInventory = false;
  final Map<String, Future<String?>> _planTitles = <String, Future<String?>>{};
  Future<WeedChainInfo?>? _weedChain;
  bool _stoppingWeeds = false;

  Future<WeedChainInfo?> _weedChainFor(String taskId) =>
      _weedChain ??= () async {
        try {
          final lookup = widget.weedChain;
          if (lookup != null) return await lookup(taskId);
          final row = await Supabase.instance.client
              .from('weed_follow_up_chains')
              .select('round, stopped_at, stopped_reason')
              .eq('last_task_id', taskId)
              .maybeSingle();
          return row == null ? null : WeedChainInfo.fromJson(row);
        } catch (_) {
          return null;
        }
      }();

  Future<void> _stopWeeds(String taskId) async {
    setState(() => _stoppingWeeds = true);
    try {
      final stop = widget.stopWeedChain;
      if (stop != null) {
        await stop(taskId);
      } else {
        await Supabase.instance.client
            .rpc<void>('stop_weed_follow_ups', params: {'p_task_id': taskId});
      }
      _weedChain = null;
    } catch (_) {
      // The row below keeps showing the chain; trying again is harmless.
    } finally {
      if (mounted) setState(() => _stoppingWeeds = false);
    }
  }

  Widget _weedChainRow(FarmTask task, bool canManage) =>
      FutureBuilder<WeedChainInfo?>(
        future: _weedChainFor(task.id),
        builder: (context, snapshot) {
          final chain = snapshot.data;
          if (chain == null) return const SizedBox.shrink();
          final l10n = context.l10n;
          final text = switch (chain.stoppedReason) {
            null => l10n.taskWeedRound(chain.round),
            'resolved' => l10n.taskWeedResolved,
            _ => l10n.taskWeedStopped,
          };
          return _DetailRow(
            key: const Key('task-weed-follow-ups'),
            icon: Icons.event_repeat_outlined,
            label: l10n.taskWeedFollowUps,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(text),
                if (canManage && chain.stoppedReason == null)
                  TextButton.icon(
                    key: const Key('task-weed-stop'),
                    onPressed:
                        _stoppingWeeds ? null : () => _stopWeeds(task.id),
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: Text(l10n.taskWeedStop),
                  ),
              ],
            ),
          );
        },
      );

  TaskPhotoUrlProvider? get _photoUrlProvider {
    if (!_photoUrlsResolved) {
      _photoUrlsResolved = true;
      try {
        _photoUrls = widget.photoUrls ??
            R2PhotoUrlProvider(PhotoApi.forSupabase(Supabase.instance.client));
      } catch (_) {
        _photoUrls = widget.photoUrls; // Supabase not initialized (tests)
      }
    }
    return _photoUrls;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _workspace ??= widget.workspace ?? TaskWorkspaceScope.maybeOf(context);
    if (_controller == null) {
      final injected = widget.controller;
      if (injected != null) {
        _controller = injected;
      } else {
        final contextData = OperationalContextScope.maybeOf(context);
        final workspace = _workspace;
        final userId = widget.userId ?? contextData?.profile.id;
        final farmId = widget.farmId ?? contextData?.selectedMembership.farm.id;
        if (workspace != null && userId != null && farmId != null) {
          final client = Supabase.instance.client;
          final services = AppServicesScope.maybeOf(context);
          final syncEngine = SyncScope.maybeOf(context);
          final offlineEvidence = services != null && syncEngine != null
              ? OutboxEvidenceQueue(
                  outbox: services.outbox,
                  pendingPhotos: services.pendingPhotos,
                  syncEngine: syncEngine,
                )
              : null;
          _controller = TaskDetailController(
            repository: workspace.repository,
            evidencePicker: DeviceTaskEvidencePicker(),
            evidenceStorage:
                R2TaskEvidenceStorage(PhotoApi.forSupabase(client)),
            taskId: widget.taskId,
            farmId: farmId,
            userId: userId,
            onMutated: workspace.refresh,
            connectivity: services?.connectivity,
            offlineEvidence: offlineEvidence,
          );
          _ownsController = true;
        }
      }
      _controller?.load();
    }

    if (_inventory == null) {
      final injected = widget.inventoryController;
      if (injected != null) {
        _inventory = injected;
      } else {
        try {
          _inventory = buildInventoryController(context);
          _ownsInventory = _inventory != null;
        } catch (_) {
          _inventory = null; // Supabase not initialized (tests)
        }
      }
      if (_inventory?.status == InventoryStatus.idle) _inventory?.load();
    }

    // Names for assignments, the result and the activity list, for every
    // role (a failed load falls back to "Farm member").
    if (!_membersRequested &&
        widget.assignableMembers == null &&
        _workspace != null) {
      _membersRequested = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _workspace?.loadAssignableMembers();
      });
    }
  }

  FarmRole? get _role =>
      widget.role ??
      OperationalContextScope.maybeOf(context)?.selectedMembership.role;

  FarmHierarchy? get _hierarchy =>
      widget.hierarchy ?? FarmHierarchyScope.maybeOf(context)?.hierarchy;

  @override
  void dispose() {
    if (_ownsController) _controller?.dispose();
    if (_ownsInventory) _inventory?.dispose();
    super.dispose();
  }

  List<TaskAssignee> get _members =>
      widget.assignableMembers ??
      _workspace?.assignableMembers ??
      const <TaskAssignee>[];

  Future<String?> _planTitleFor(String planId) =>
      _planTitles.putIfAbsent(planId, () async {
        try {
          final lookup = widget.planTitle;
          if (lookup != null) return await lookup(planId);
          final row = await Supabase.instance.client
              .from('operation_plans')
              .select('title')
              .eq('id', planId)
              .maybeSingle();
          return row?['title'] as String?;
        } catch (_) {
          return null;
        }
      });

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null || _role == null) {
      return Scaffold(
        body: PaperBackground(
          child: Center(child: Text(context.l10n.taskWorkspaceUnavailable)),
        ),
      );
    }
    final workspace = _workspace;
    final inventory = _inventory;
    return Scaffold(
      body: PaperBackground(
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[
            controller,
            if (workspace != null) workspace,
            if (inventory != null) inventory,
          ]),
          builder: (context, _) => _buildBody(context, controller),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, TaskDetailController controller) {
    if (controller.status == TaskDetailStatus.loading ||
        controller.status == TaskDetailStatus.idle) {
      return const Center(child: CircularProgressIndicator());
    }
    final details = controller.details;
    if (controller.status == TaskDetailStatus.failure || details == null) {
      return _DetailFailure(
        message: controller.message?.call(context.l10n) ??
            context.l10n.unableToLoadTask,
        onRetry: controller.load,
      );
    }
    final task = details.task;
    final role = _role!;
    final product = _TaskProduct.fromInstructions(task.instructions);
    final planId = task.instructions['operation_plan_id'] as String?;
    final actions = _actions(context, controller, task, role);
    return ListView(
      key: const Key('task-detail-list'),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 110),
      children: <Widget>[
        Row(
          // Top-aligned so the back button anchors to the header's top
          // corner instead of floating at the middle of a tall wrapped
          // title (which made its position - and tap target - drift).
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            WahatBackButton(
              tooltip: context.l10n.backToTasks,
              onPressed: () => context.go('/tasks'),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Eyebrow(context.l10n.taskDetailEyebrow),
                  Text(
                    task.title,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ],
              ),
            ),
            TaskStatusBadge(task.status),
            _removalMenu(context, controller, details, role),
          ],
        ),
        if (task.isDeleted) ...<Widget>[
          const SizedBox(height: 12),
          WahatCard(
            key: const Key('task-deleted-banner'),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.delete_outline, color: AppColors.issue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(<String>[
                    context.l10n.taskDeletedBanner,
                    if (task.deletionReason != null &&
                        task.deletionReason!.trim().isNotEmpty)
                      task.deletionReason!.trim(),
                  ].join('\n')),
                ),
              ],
            ),
          ),
        ],
        if (controller.isBusy) ...<Widget>[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
          const SizedBox(height: 6),
          Text(_stageLabel(context.l10n, controller.stage)),
        ],
        if (controller.message != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            controller.message!.call(context.l10n),
            key: const Key('task-detail-message'),
            style: const TextStyle(
              color: AppColors.green,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (product != null) ...<Widget>[
          _ProductCard(
            product: product,
            item: product.itemId == null
                ? null
                : _inventory?.itemById(product.itemId!),
            categoryCode: _categoryCode(product.itemId),
            isOpen: !task.status.isClosed,
          ),
          const SizedBox(height: 12),
        ],
        WahatCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _DetailRow(
                icon: Icons.category_outlined,
                label: context.l10n.detailType,
                content: OptionLabel(
                  task.type.visual,
                  task.type.localizedLabel(context.l10n),
                  size: 24,
                ),
              ),
              _DetailRow(
                icon: Icons.event_outlined,
                label: context.l10n.detailSchedule,
                value: task.plannedDurationMinutes == null
                    ? taskScheduleLabel(context.l10n, task)
                    : '${taskScheduleLabel(context.l10n, task)} · '
                        '${context.l10n.durationMinutes(task.plannedDurationMinutes!)}',
              ),
              _DetailRow(
                icon: Icons.place_outlined,
                label: context.l10n.detailTarget,
                value: details.targets.length > 1
                    ? context.l10n.scheduleTargetCount(details.targets.length)
                    : taskTargetLabel(context.l10n, task, _hierarchy),
              ),
              if (details.targets.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 30,
                    bottom: 6,
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      // Tappable: each target opens the map focused on it.
                      for (final target in details.targets)
                        ActionChip(
                          key: Key(
                            'task-target-${target.entityId ?? 'farm'}',
                          ),
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.map_outlined, size: 16),
                          label: Text(
                            taskTargetChipLabel(
                              context.l10n,
                              target,
                              _hierarchy,
                            ),
                          ),
                          onPressed: _mapFocusToken(target) == null
                              ? null
                              : () => context.go(
                                    '/map?focus=${_mapFocusToken(target)}',
                                  ),
                        ),
                    ],
                  ),
                ),
              _DetailRow(
                icon: Icons.priority_high,
                label: context.l10n.detailPriority,
                content: TaskPriorityLabel(task.priority, fontSize: 14),
              ),
              if (task.type == TaskType.harmfulWeedControl)
                _weedChainRow(task, role.canManageTasks),
              if (role.seesManagerPages && planId != null)
                FutureBuilder<String?>(
                  future: _planTitleFor(planId),
                  builder: (context, snapshot) {
                    final title = snapshot.data;
                    if (title == null) return const SizedBox.shrink();
                    return InkWell(
                      key: const Key('task-from-schedule'),
                      onTap: () => context.go('/more/schedules/$planId'),
                      borderRadius: BorderRadius.circular(10),
                      child: _DetailRow(
                        icon: Icons.event_repeat_outlined,
                        label: context.l10n.taskFromSchedule,
                        content: Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                title,
                                style: const TextStyle(
                                  color: AppColors.green,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Icon(Icons.chevron_right,
                                size: 18, color: AppColors.green),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              if (task.description != null &&
                  task.description!.isNotEmpty) ...<Widget>[
                const Divider(height: 24),
                Text(context.l10n.detailDescription,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 5),
                Text(task.description!),
              ],
              // Only human-readable content: the free-text note plus any
              // custom keys. Machine metadata stamped by the schedule
              // generator (plan/run/target ids, dosing keys) is hidden —
              // the dosing itself is shown by the product card.
              if (_instructionNote(task.instructions) != null ||
                  _instructionExtras(task.instructions).isNotEmpty) ...<Widget>[
                const Divider(height: 24),
                Text(context.l10n.detailInstructions,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 5),
                if (_instructionNote(task.instructions) != null)
                  Text(
                    _instructionNote(task.instructions)!,
                    key: const Key('task-instructions-note'),
                  ),
                for (final entry in _instructionExtras(task.instructions))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          flex: 2,
                          child: Text(
                            entry.key,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.muted),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(flex: 3, child: Text(entry.value)),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
        if (task.status.isClosed) ...<Widget>[
          const SizedBox(height: 12),
          _ResultCard(
            task: task,
            activity: details.activity,
            members: _members,
            product: product,
            hasPhotos: details.photos.isNotEmpty,
          ),
        ],
        const SizedBox(height: 12),
        _AssignmentsCard(
          details: details,
          members: _members,
          canEdit: role.canManageTasks && !task.status.isClosed,
          isLoading: _workspace?.membersLoading ?? false,
          onEdit: () => _editAssignments(controller, details),
        ),
        const SizedBox(height: 12),
        TaskIssueWorkCard(
          taskId: task.id,
          onPendingChanged: (value) {
            if (mounted && value != _issueWorkBlocksCompletion) {
              setState(() => _issueWorkBlocksCompletion = value);
            }
          },
        ),
        if (actions.isNotEmpty)
          WahatCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(context.l10n.actionsTitle,
                    style: Theme.of(context).textTheme.titleLarge),
                for (final action in actions) ...<Widget>[
                  const SizedBox(height: 10),
                  action,
                ],
              ],
            ),
          ),
        if (details.photos.isNotEmpty || !task.status.isClosed) ...<Widget>[
          const SizedBox(height: 12),
          _EvidenceCard(photos: details.photos, urls: _photoUrlProvider),
        ],
        const SizedBox(height: 12),
        _ActivityCard(
          activity: details.activity,
          members: _members,
          product: product,
        ),
      ],
    );
  }

  String? get _userId =>
      widget.userId ??
      OperationalContextScope.maybeOf(context)?.selectedMembership.profileId;

  /// Cancel, Delete and Restore, for the roles allowed; nothing otherwise.
  Widget _removalMenu(
    BuildContext context,
    TaskDetailController controller,
    TaskDetails details,
    FarmRole role,
  ) {
    final workspace = _workspace;
    final task = details.task;
    if (workspace == null) return const SizedBox.shrink();
    final cancel = canCancelTask(role, task);
    final delete = canDeleteTask(role, task);
    final restore = canRestoreTask(role, task, userId: _userId);
    if (!cancel && !delete && !restore) return const SizedBox.shrink();
    final told = <String>[
      for (final assignment in details.assignments)
        if (assignment.isActive && assignment.assigneeProfileId != _userId)
          _memberName(context.l10n, _members, assignment.assigneeProfileId),
    ];
    Future<void> reload() => controller.load();
    return PopupMenuButton<String>(
      key: const Key('task-removal-menu'),
      tooltip: context.l10n.taskMenuMore,
      enabled: !controller.isBusy,
      icon: const Icon(Icons.more_vert),
      onSelected: (value) {
        switch (value) {
          case 'cancel':
          case 'delete':
            removeTasksWithUndo(
              context,
              workspace: workspace,
              mode: value == 'delete'
                  ? TaskRemovalMode.delete
                  : TaskRemovalMode.cancel,
              tasks: <FarmTask>[task],
              toldNames: told,
              hasPhotos: details.photos.isNotEmpty,
              onChanged: reload,
            );
          case 'restore':
            restoreTaskWithMessage(
              context,
              workspace: workspace,
              task: task,
              onChanged: reload,
            );
        }
      },
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        if (cancel)
          PopupMenuItem<String>(
            key: const Key('task-cancel-item'),
            value: 'cancel',
            child: ListTile(
              leading: const Icon(Icons.block),
              title: Text(context.l10n.taskCancelAction),
            ),
          ),
        if (restore)
          PopupMenuItem<String>(
            key: const Key('task-restore-item'),
            value: 'restore',
            child: ListTile(
              leading: const Icon(Icons.restore),
              title: Text(context.l10n.taskRestoreAction),
            ),
          ),
        if (delete)
          PopupMenuItem<String>(
            key: const Key('task-delete-item'),
            value: 'delete',
            child: ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.issue),
              title: Text(
                context.l10n.taskDeleteAction,
                style: const TextStyle(color: AppColors.issue),
              ),
            ),
          ),
      ],
    );
  }

  /// The buttons that apply to this task now, the main one first; empty
  /// when nothing can be done (the Actions card is then hidden).
  List<Widget> _actions(
    BuildContext context,
    TaskDetailController controller,
    FarmTask task,
    FarmRole role,
  ) =>
      <Widget>[
        // The view-only owner may follow an inspection, nothing else.
        if (task.hasInspectionSetup && !task.status.isClosed)
          FilledButton.icon(
            key: const Key('open-inspection-runner-button'),
            onPressed: controller.isBusy
                ? null
                : () => context.go('/tasks/${task.id}/inspection'),
            icon: const Icon(Icons.route_outlined),
            label: Text(context.l10n.inspectionOpenRunner),
          ),
        if (task.type == TaskType.treeInspection &&
            !task.hasInspectionSetup &&
            role.canManageTasks)
          FilledButton.icon(
            key: const Key('create-valid-inspection-button'),
            onPressed: controller.isBusy
                ? null
                : () => context.go('/tasks/create-inspection'),
            icon: const Icon(Icons.assignment_add),
            label: Text(context.l10n.inspectionCreateTitle),
          ),
        if (!role.isReadOnly &&
            !task.hasInspectionSetup &&
            task.status.canStart)
          FilledButton.icon(
            key: const Key('task-start-button'),
            onPressed: controller.isBusy ? null : () => controller.start(),
            icon: const Icon(Icons.play_arrow),
            label: Text(context.l10n.startTask),
          ),
        if (!role.isReadOnly &&
            !task.hasInspectionSetup &&
            task.status.canComplete)
          FilledButton.icon(
            key: const Key('task-complete-button'),
            onPressed: controller.isBusy || _issueWorkBlocksCompletion
                ? null
                : () => _showCompleteSheet(controller),
            icon: const Icon(Icons.check_circle_outline),
            label: Text(context.l10n.completeAction),
          ),
        if (!role.isReadOnly && !task.status.isClosed)
          OutlinedButton.icon(
            key: const Key('task-add-evidence-button'),
            onPressed:
                controller.isBusy ? null : () => _showEvidenceSheet(controller),
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(context.l10n.addEvidence),
          ),
      ];

  String? _categoryCode(String? itemId) {
    final inventory = _inventory;
    if (itemId == null || inventory == null) return null;
    final item = inventory.itemById(itemId);
    return item == null ? null : inventory.categoryById(item.categoryId)?.code;
  }

  Future<void> _editAssignments(
    TaskDetailController controller,
    TaskDetails details,
  ) async {
    await _workspace?.loadAssignableMembers();
    if (!mounted) return;
    final members = widget.assignableMembers ??
        _workspace?.assignableMembers ??
        const <TaskAssignee>[];
    final selected = details.assignments
        .where((assignment) => assignment.isActive)
        .map((assignment) => assignment.assigneeProfileId)
        .toSet();
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(context.l10n.editAssignments,
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 12),
                if (members.isEmpty)
                  Text(context.l10n.noOperationalMembers)
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: members
                        .map(
                          (member) => FilterChip(
                            label: Text(member.fullName),
                            selected: selected.contains(member.profileId),
                            onSelected: (value) => setSheetState(() {
                              if (value) {
                                selected.add(member.profileId);
                              } else {
                                selected.remove(member.profileId);
                              }
                            }),
                          ),
                        )
                        .toList(growable: false),
                  ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(selected),
                  child: Text(context.l10n.saveAssignments),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result != null) {
      await controller.setAssignments(result.toList(growable: false));
    }
  }

  Future<void> _showCompleteSheet(TaskDetailController controller) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => _CompleteTaskSheet(controller: controller),
    );
  }

  Future<void> _showEvidenceSheet(TaskDetailController controller) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => _AddEvidenceSheet(controller: controller),
    );
  }
}

class _AssignmentsCard extends StatelessWidget {
  const _AssignmentsCard({
    required this.details,
    required this.members,
    required this.canEdit,
    required this.isLoading,
    required this.onEdit,
  });

  final TaskDetails details;
  final List<TaskAssignee> members;
  final bool canEdit;
  final bool isLoading;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final active = details.assignments
        .where((assignment) => assignment.isActive)
        .toList(growable: false);
    return WahatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(context.l10n.assignmentsTitle,
                    style: Theme.of(context).textTheme.titleLarge),
              ),
              if (canEdit)
                TextButton.icon(
                  key: const Key('task-edit-assignments-button'),
                  onPressed: isLoading ? null : onEdit,
                  icon: const Icon(Icons.group_outlined),
                  label: Text(context.l10n.editAction),
                ),
            ],
          ),
          if (active.isEmpty)
            Text(context.l10n.noActiveAssignees)
          else
            for (final assignment in active)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline),
                title: Text(_memberName(
                    context.l10n, members, assignment.assigneeProfileId)),
                subtitle: Text(context.l10n
                    .assignedAt(taskDateTimeLabel(assignment.assignedAt))),
              ),
        ],
      ),
    );
  }
}

class _EvidenceCard extends StatelessWidget {
  const _EvidenceCard({required this.photos, required this.urls});

  final List<TaskPhoto> photos;
  final TaskPhotoUrlProvider? urls;

  @override
  Widget build(BuildContext context) => WahatCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(context.l10n.evidenceCount(photos.length),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (photos.isEmpty)
              Text(context.l10n.noEvidence)
            else
              for (var index = 0; index < photos.length; index++)
                ListTile(
                  key: Key('evidence-photo-$index'),
                  contentPadding: EdgeInsets.zero,
                  leading: TaskPhotoThumbnail(
                    photo: photos[index],
                    urls: urls,
                  ),
                  title: Text(photos[index].caption ??
                      photos[index].photoType.localizedLabel(context.l10n)),
                  subtitle: Text(
                    '${photos[index].photoType.localizedLabel(context.l10n)} · ${taskDateTimeLabel(photos[index].createdAt)}',
                  ),
                  trailing:
                      urls == null ? null : const Icon(Icons.chevron_right),
                  onTap: urls == null
                      ? null
                      : () => TaskPhotoViewer.open(
                            context,
                            photos: photos,
                            initialIndex: index,
                            urls: urls!,
                          ),
                ),
          ],
        ),
      );
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.members,
    required this.product,
  });

  final List<TaskActivity> activity;
  final List<TaskAssignee> members;
  final _TaskProduct? product;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return WahatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.activityTitle,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          if (activity.isEmpty)
            Text(l10n.noActivity)
          else
            for (final item in activity)
              ListTile(
                key: Key('task-activity-${item.id}'),
                contentPadding: EdgeInsets.zero,
                leading: OptionBadge(item.action.visual, size: 32),
                title: Text(item.localizedLabel(l10n)),
                subtitle: Text(<String>[
                  ..._details(l10n, item, _listSeparator(context)),
                  if (item.note != null &&
                      item.note!.isNotEmpty &&
                      item.event != TaskActivity.restoredEvent)
                    item.note!,
                  '${_memberName(l10n, members, item.actorProfileId)} · '
                      '${taskDateTimeLabel(item.createdAt)}',
                ].join('\n')),
              ),
        ],
      ),
    );
  }

  /// "To: Hassan, Al-Saghir" for assignments and "Used 3 Pieces" for a
  /// completion that took stock.
  List<String> _details(
    AppLocalizations l10n,
    TaskActivity item,
    String separator,
  ) {
    final ids = item.metadata['assignee_profile_ids'];
    if (item.action == TaskActivityAction.assigned && ids is List) {
      return <String>[
        l10n.taskAssignedTo(
          ids.map((id) => _memberName(l10n, members, '$id')).join(separator),
        ),
      ];
    }
    final used = _consumed(item);
    if (used != null && used > 0 && product != null) {
      return <String>[
        l10n.taskUsedAmount(formatQuantity(used), product!.unitLabel(l10n))
      ];
    }
    return const <String>[];
  }
}

/// The amount a completion took from stock, from its activity metadata.
double? _consumed(TaskActivity? item) {
  final inventory = item?.metadata['inventory'];
  if (inventory is! Map) return null;
  return (inventory['consumed'] as num?)?.toDouble();
}

double? _shortfall(TaskActivity? item) {
  final inventory = item?.metadata['inventory'];
  if (inventory is! Map) return null;
  return (inventory['shortfall'] as num?)?.toDouble();
}

TaskActivity? _latest(List<TaskActivity> activity, TaskActivityAction action) {
  TaskActivity? latest;
  for (final item in activity) {
    if (item.action != action) continue;
    if (latest == null || item.createdAt.isAfter(latest.createdAt)) {
      latest = item;
    }
  }
  return latest;
}

/// The product a schedule-made task uses, from its instructions.
class _TaskProduct {
  const _TaskProduct({
    required this.itemId,
    required this.quantity,
    required this.unit,
    required this.unitWire,
    required this.method,
  });

  final String? itemId;
  final double quantity;
  final InventoryUnit? unit;
  final String unitWire;
  final ApplicationMethod? method;

  static _TaskProduct? fromInstructions(Map<String, Object?> instructions) {
    final itemId = instructions['inventory_item_id'];
    final quantity = instructions['required_quantity'];
    if (itemId == null || quantity is! num) return null;
    final unitWire = '${instructions['required_unit'] ?? ''}';
    InventoryUnit? unit;
    try {
      unit = InventoryUnit.fromJson(unitWire);
    } catch (_) {
      // Unknown unit string: shown raw.
    }
    ApplicationMethod? method;
    final methodWire = instructions['application_method'];
    if (methodWire != null) {
      try {
        method = ApplicationMethod.fromJson('$methodWire');
      } catch (_) {
        // Unknown method: not shown.
      }
    }
    return _TaskProduct(
      itemId: '$itemId',
      quantity: quantity.toDouble(),
      unit: unit,
      unitWire: unitWire,
      method: method,
    );
  }

  String unitLabel(AppLocalizations l10n) =>
      unit?.localizedLabel(l10n) ?? unitWire;

  String amount(AppLocalizations l10n, double value) =>
      l10n.taskProductQuantity(formatQuantity(value), unitLabel(l10n));
}

/// "What to use": the product's photo and name, the amount in large type,
/// the method, and the stock. A worker who cannot read recognises the bag by
/// its photo.
class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.item,
    required this.categoryCode,
    required this.isOpen,
  });

  final _TaskProduct product;
  final InventoryItem? item;
  final String? categoryCode;
  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final item = this.item;
    const photoSize = 88.0;
    final short = isOpen && item != null && item.quantity < product.quantity;
    return WahatCard(
      key: const Key('task-product-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Eyebrow(l10n.taskWhatToUse),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (item == null)
                OptionBadge(
                  inventoryCategoryVisual(categoryCode),
                  size: photoSize,
                )
              else
                InventoryItemImage(
                  item: item,
                  categoryCode: categoryCode,
                  size: photoSize,
                  onTap: () => showInventoryPhoto(context, item: item),
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item?.name ?? l10n.taskProductUnknown,
                      key: const Key('task-product-name'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      product.amount(l10n, product.quantity),
                      key: const Key('task-product-amount'),
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (product.method != null) ...<Widget>[
                      const SizedBox(height: 6),
                      OptionLabel(
                        product.method!.visual,
                        product.method!.localizedLabel(l10n),
                        size: 22,
                      ),
                    ],
                    if (item != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        l10n.taskInStock(
                          formatQuantity(item.quantity),
                          product.unitLabel(l10n),
                        ),
                        key: const Key('task-product-stock'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if (short)
                      Text(
                        l10n.taskStockShort,
                        key: const Key('task-product-short'),
                        style: const TextStyle(
                          color: AppColors.issue,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What happened, for a closed task: who finished it and when, what it
/// used, the review, or why it was cancelled.
class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.task,
    required this.activity,
    required this.members,
    required this.product,
    required this.hasPhotos,
  });

  final FarmTask task;
  final List<TaskActivity> activity;
  final List<TaskAssignee> members;
  final _TaskProduct? product;
  final bool hasPhotos;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final completed = _latest(activity, TaskActivityAction.completed);
    final approved = _latest(activity, TaskActivityAction.reviewedApproved);
    final returned = _latest(activity, TaskActivityAction.reviewedReturned);
    final doneBy = completed?.actorProfileId ?? task.completedByProfileId;
    final doneAt = completed?.createdAt ?? task.completedAt;
    final used = _consumed(completed);
    final short = _shortfall(completed);
    final product = this.product;
    final lines = <Widget>[
      if (doneBy != null && doneAt != null)
        _ResultLine(
          key: const Key('task-result-done'),
          icon: Icons.check_circle,
          color: AppColors.green,
          text: l10n.taskDoneBy(
            _memberName(l10n, members, doneBy),
            taskDateTimeLabel(doneAt),
          ),
        ),
      if (product != null && used != null && used > 0)
        _ResultLine(
          key: const Key('task-result-used'),
          icon: Icons.inventory_2_outlined,
          color: AppColors.green,
          text: l10n.taskUsedAmount(
            formatQuantity(used),
            product.unitLabel(l10n),
          ),
        ),
      if (product != null && short != null && short > 0)
        _ResultLine(
          key: const Key('task-result-short'),
          icon: Icons.warning_amber_rounded,
          color: AppColors.issue,
          text: l10n.taskShortBy(
            formatQuantity(short),
            product.unitLabel(l10n),
          ),
        ),
      if (approved != null)
        _ResultLine(
          icon: Icons.verified_outlined,
          color: AppColors.green,
          text: l10n.taskApprovedBy(
            _memberName(l10n, members, approved.actorProfileId),
            taskDateTimeLabel(approved.createdAt),
          ),
        ),
      if (returned != null &&
          (approved == null || returned.createdAt.isAfter(approved.createdAt)))
        _ResultLine(
          icon: Icons.undo,
          color: AppColors.issue,
          text: l10n.taskReturnedBy(
            _memberName(l10n, members, returned.actorProfileId),
            taskDateTimeLabel(returned.createdAt),
          ),
        ),
      if (task.cancelledByProfileId != null && task.cancelledAt != null)
        _ResultLine(
          key: const Key('task-result-cancelled'),
          icon: Icons.cancel_outlined,
          color: AppColors.issue,
          text: <String>[
            l10n.taskCancelledBy(
              _memberName(l10n, members, task.cancelledByProfileId!),
              taskDateTimeLabel(task.cancelledAt!),
            ),
            if (task.cancellationReason != null &&
                task.cancellationReason!.trim().isNotEmpty)
              task.cancellationReason!.trim(),
          ].join('\n'),
        ),
      if (task.deletedByProfileId != null && task.deletedAt != null)
        _ResultLine(
          key: const Key('task-result-deleted'),
          icon: Icons.delete_outline,
          color: AppColors.issue,
          text: l10n.taskDeletedBy(
            _memberName(l10n, members, task.deletedByProfileId!),
            taskDateTimeLabel(task.deletedAt!),
          ),
        ),
      if (!hasPhotos)
        _ResultLine(
          key: const Key('task-result-no-photos'),
          icon: Icons.no_photography_outlined,
          color: AppColors.muted,
          text: l10n.taskNoPhotos,
        ),
    ];
    return WahatCard(
      key: const Key('task-result-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.taskResultTitle,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          ...lines,
        ],
      ),
    );
  }
}

class _ResultLine extends StatelessWidget {
  const _ResultLine({
    required this.icon,
    required this.color,
    required this.text,
    super.key,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      );
}

class _CompleteTaskSheet extends StatefulWidget {
  const _CompleteTaskSheet({required this.controller});

  final TaskDetailController controller;

  @override
  State<_CompleteTaskSheet> createState() => _CompleteTaskSheetState();
}

class _CompleteTaskSheetState extends State<_CompleteTaskSheet> {
  final _noteController = TextEditingController();
  final _captionController = TextEditingController();
  bool _requiresReview = false;
  TaskPhotoType _type = TaskPhotoType.after;

  @override
  void dispose() {
    _noteController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(context.l10n.completeTaskTitle,
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteController,
                  minLines: 2,
                  maxLines: 4,
                  decoration:
                      InputDecoration(labelText: context.l10n.completionNote),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.l10n.sendForReview),
                  value: _requiresReview,
                  onChanged: widget.controller.isBusy
                      ? null
                      : (value) => setState(() => _requiresReview = value),
                ),
                const Divider(),
                Text(context.l10n.optionalCompletionEvidence,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: widget.controller.isBusy
                          ? null
                          : () => widget.controller
                              .pickEvidence(TaskEvidenceSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(context.l10n.commonCamera),
                    ),
                    OutlinedButton.icon(
                      onPressed: widget.controller.isBusy
                          ? null
                          : () => widget.controller
                              .pickEvidence(TaskEvidenceSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(context.l10n.commonGallery),
                    ),
                  ],
                ),
                if (widget.controller.evidence != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(context.l10n
                      .selectedFile(widget.controller.evidence!.filename)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<TaskPhotoType>(
                    value: _type,
                    decoration: InputDecoration(
                        labelText: context.l10n.evidenceTypeLabel),
                    items: TaskPhotoType.values
                        .map(
                          (type) => DropdownMenuItem<TaskPhotoType>(
                            value: type,
                            child: Text(type.localizedLabel(context.l10n)),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: widget.controller.isBusy
                        ? null
                        : (value) => setState(() => _type = value ?? _type),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _captionController,
                    decoration: InputDecoration(
                        labelText: context.l10n.evidenceCaptionLabel),
                  ),
                ],
                if (widget.controller.message != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(widget.controller.message!.call(context.l10n)),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const Key('task-confirm-complete-button'),
                  onPressed: widget.controller.isBusy ? null : _complete,
                  icon: const Icon(Icons.check),
                  label: Text(widget.controller.isBusy
                      ? _stageLabel(context.l10n, widget.controller.stage)
                      : context.l10n.confirmCompletion),
                ),
              ],
            ),
          ),
        ),
      );

  Future<void> _complete() async {
    final success = await widget.controller.complete(
      note: _noteController.text,
      requiresEngineerReview: _requiresReview,
      evidenceType: _type,
      evidenceCaption: _captionController.text,
    );
    if (success && mounted) Navigator.of(context).pop();
  }
}

class _AddEvidenceSheet extends StatefulWidget {
  const _AddEvidenceSheet({required this.controller});

  final TaskDetailController controller;

  @override
  State<_AddEvidenceSheet> createState() => _AddEvidenceSheetState();
}

class _AddEvidenceSheetState extends State<_AddEvidenceSheet> {
  final _captionController = TextEditingController();
  TaskPhotoType _type = TaskPhotoType.evidence;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(context.l10n.addTaskEvidenceTitle,
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: widget.controller.isBusy
                          ? null
                          : () => widget.controller
                              .pickEvidence(TaskEvidenceSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(context.l10n.commonCamera),
                    ),
                    OutlinedButton.icon(
                      onPressed: widget.controller.isBusy
                          ? null
                          : () => widget.controller
                              .pickEvidence(TaskEvidenceSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(context.l10n.commonGallery),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(widget.controller.evidence == null
                    ? context.l10n.choosePhotoToContinue
                    : context.l10n
                        .selectedFile(widget.controller.evidence!.filename)),
                const SizedBox(height: 10),
                DropdownButtonFormField<TaskPhotoType>(
                  value: _type,
                  decoration: InputDecoration(
                      labelText: context.l10n.evidenceTypeLabel),
                  items: TaskPhotoType.values
                      .map(
                        (type) => DropdownMenuItem<TaskPhotoType>(
                          value: type,
                          child: Text(type.localizedLabel(context.l10n)),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: widget.controller.isBusy
                      ? null
                      : (value) => setState(() => _type = value ?? _type),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _captionController,
                  decoration:
                      InputDecoration(labelText: context.l10n.captionLabel),
                ),
                if (widget.controller.message != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(widget.controller.message!.call(context.l10n)),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const Key('task-save-evidence-button'),
                  onPressed: widget.controller.isBusy ||
                          widget.controller.evidence == null
                      ? null
                      : _save,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: Text(widget.controller.isBusy
                      ? _stageLabel(context.l10n, widget.controller.stage)
                      : context.l10n.saveEvidence),
                ),
              ],
            ),
          ),
        ),
      );

  Future<void> _save() async {
    final success = await widget.controller.addEvidence(
      type: _type,
      caption: _captionController.text,
    );
    if (success && mounted) Navigator.of(context).pop();
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    this.value = '',
    this.content,
    super.key,
  });

  final IconData icon;
  final String label;
  final String value;

  /// Shown instead of [value] (an option's badge and word).
  final Widget? content;

  /// The label sits above the value, so long values use the full width.
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 20, color: AppColors.green),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.muted),
                  ),
                  const SizedBox(height: 2),
                  if (content == null) Text(value) else content!,
                ],
              ),
            ),
          ],
        ),
      );
}

class _DetailFailure extends StatelessWidget {
  const _DetailFailure({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: WahatCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.sync_problem_outlined, size: 38),
                const SizedBox(height: 10),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 14),
                OutlinedButton(
                    onPressed: onRetry, child: Text(context.l10n.commonRetry)),
              ],
            ),
          ),
        ),
      );
}

/// `/map?focus=` token for a task target; null for an empty target row.
String? _mapFocusToken(TaskTarget target) {
  if (target.treeId != null) return 'tree:${target.treeId}';
  if (target.irrigationZoneId != null) return 'zone:${target.irrigationZoneId}';
  if (target.sectionId != null) return 'section:${target.sectionId}';
  return null;
}

String _memberName(
    AppLocalizations l10n, List<TaskAssignee> members, String id) {
  for (final member in members) {
    if (member.profileId == id) return member.fullName;
  }
  return l10n.assignedFarmMember;
}

/// Machine metadata the schedule generator, consumption logic and inspection
/// creation stamp into `instructions`. Never shown raw: the product row
/// renders the dosing, and the ids and flags mean nothing to a field worker.
const Set<String> _internalInstructionKeys = <String>{
  'text',
  'priority',
  'inspection_route_version',
  'inspection_requires_issue_photo',
  'operation_plan_id',
  'operation_plan_target_id',
  'operation_plan_run_id',
  'operation_plan_target_ids',
  'operation_plan_run_ids',
  'inventory_item_id',
  'required_quantity',
  'required_unit',
  'application_method',
};

/// The free-text note a manager typed for the task, if any.
String? _instructionNote(Map<String, Object?> instructions) {
  final text = instructions['text'];
  if (text is String && text.trim().isNotEmpty) return text.trim();
  return null;
}

/// Any remaining custom key/values, with the keys humanized
/// ("watering_depth" -> "watering depth").
List<MapEntry<String, String>> _instructionExtras(
  Map<String, Object?> instructions,
) =>
    instructions.entries
        .where((entry) =>
            !_internalInstructionKeys.contains(entry.key) &&
            entry.value != null &&
            '${entry.value}'.trim().isNotEmpty)
        .map((entry) => MapEntry(
              entry.key.replaceAll('_', ' '),
              '${entry.value}',
            ))
        .toList(growable: false);

String _stageLabel(AppLocalizations l10n, TaskMutationStage stage) =>
    switch (stage) {
      TaskMutationStage.idle => l10n.stageReady,
      TaskMutationStage.starting => l10n.stageStarting,
      TaskMutationStage.assigning => l10n.stageAssigning,
      TaskMutationStage.pickingEvidence => l10n.stagePickingEvidence,
      TaskMutationStage.uploadingEvidence => l10n.stageUploadingEvidence,
      TaskMutationStage.registeringEvidence => l10n.stageRegisteringEvidence,
      TaskMutationStage.completing => l10n.stageCompleting,
    };

/// ", " in English and "، " in Arabic.
String _listSeparator(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar' ? '، ' : ', ';

/// A weed follow-up chain as the task page shows it.
class WeedChainInfo {
  const WeedChainInfo({required this.round, this.stoppedReason});

  factory WeedChainInfo.fromJson(Map<String, Object?> json) => WeedChainInfo(
        round: (json['round'] as num?)?.toInt() ?? 1,
        stoppedReason: json['stopped_at'] == null
            ? null
            : (json['stopped_reason'] as String? ?? 'stopped'),
      );

  final int round;

  /// Null while follow-ups continue; 'resolved', 'stopped' or 'cancelled'.
  final String? stoppedReason;
}
