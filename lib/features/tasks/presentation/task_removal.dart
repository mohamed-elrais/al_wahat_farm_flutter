import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/core/app_services.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:flutter/material.dart';

/// Cancel stops work that is no longer needed (owner or agricultural
/// engineer); delete is for a task made by mistake (owner only) and hides it
/// from everyone but the owner. Nothing is erased, and both can be undone.
enum TaskRemovalMode { cancel, delete }

/// How long the Undo button stays on screen.
const Duration taskUndoDuration = Duration(seconds: 10);

/// The server lets the engineer restore their own cancel for 10 minutes.
const Duration engineerRestoreWindow = Duration(minutes: 10);

bool canCancelTask(FarmRole role, FarmTask task) =>
    role.canManageTasks &&
    !task.isPendingSync &&
    !task.isDeleted &&
    task.status.canCancel;

bool canDeleteTask(FarmRole role, FarmTask task) =>
    role == FarmRole.owner &&
    !task.isPendingSync &&
    !task.isDeleted &&
    (task.status.canCancel || task.status == TaskStatus.cancelled);

bool canRestoreTask(
  FarmRole role,
  FarmTask task, {
  required String? userId,
  DateTime? now,
}) {
  if (task.status != TaskStatus.cancelled || task.isPendingSync) return false;
  if (role == FarmRole.owner) return true;
  final cancelledAt = task.cancelledAt;
  return role == FarmRole.agriculturalEngineer &&
      !task.isDeleted &&
      userId != null &&
      task.cancelledByProfileId == userId &&
      cancelledAt != null &&
      (now ?? DateTime.now()).difference(cancelledAt) < engineerRestoreWindow;
}

enum TaskRemovalReason { mistake, duplicate, notNeeded, other }

extension on TaskRemovalReason {
  String label(AppLocalizations l10n) => switch (this) {
        TaskRemovalReason.mistake => l10n.taskReasonMistake,
        TaskRemovalReason.duplicate => l10n.taskReasonDuplicate,
        TaskRemovalReason.notNeeded => l10n.taskReasonNotNeeded,
        TaskRemovalReason.other => l10n.taskReasonOther,
      };
}

/// Asks for the reason and the yes. Returns the reason to send, or null when
/// the person kept the task(s).
Future<String?> showTaskRemovalSheet(
  BuildContext context, {
  required TaskRemovalMode mode,
  required List<FarmTask> tasks,
  List<String> toldNames = const <String>[],
  bool hasPhotos = false,
}) =>
    showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TaskRemovalSheet(
        mode: mode,
        tasks: tasks,
        toldNames: toldNames,
        hasPhotos: hasPhotos,
      ),
    );

class TaskRemovalSheet extends StatefulWidget {
  const TaskRemovalSheet({
    required this.mode,
    required this.tasks,
    this.toldNames = const <String>[],
    this.hasPhotos = false,
    super.key,
  });

  final TaskRemovalMode mode;
  final List<FarmTask> tasks;
  final List<String> toldNames;
  final bool hasPhotos;

  @override
  State<TaskRemovalSheet> createState() => _TaskRemovalSheetState();
}

class _TaskRemovalSheetState extends State<TaskRemovalSheet> {
  late TaskRemovalReason? _reason =
      widget.mode == TaskRemovalMode.delete ? TaskRemovalReason.mistake : null;
  final TextEditingController _note = TextEditingController();
  bool _triedEmptyOther = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _isDelete => widget.mode == TaskRemovalMode.delete;

  String? _reasonText(AppLocalizations l10n) {
    final reason = _reason;
    if (reason == null) return null;
    final note = _note.text.trim();
    if (reason == TaskRemovalReason.other) return note.isEmpty ? null : note;
    return note.isEmpty ? reason.label(l10n) : '${reason.label(l10n)}: $note';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final count = widget.tasks.length;
    final started =
        widget.tasks.any((task) => task.status == TaskStatus.inProgress);
    final inspection = widget.tasks.any(
      (task) => task.hasInspectionSetup && task.status != TaskStatus.cancelled,
    );
    final color = _isDelete ? AppColors.issue : AppColors.green;
    final reasonText = _reasonText(l10n);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            key: const Key('task-removal-sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                _isDelete
                    ? l10n.taskDeleteTitle(count)
                    : l10n.taskCancelTitle(count),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              if (count == 1)
                Text(
                  widget.tasks.single.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              const SizedBox(height: 8),
              Text(_isDelete ? l10n.taskDeleteExplain : l10n.taskCancelExplain),
              if (!_isDelete && widget.toldNames.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  l10n.taskRemovalTold(widget.toldNames.join(', ')),
                  key: const Key('task-removal-told'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              if (started)
                _Warning(
                  key: const Key('task-removal-started'),
                  text: l10n.taskRemovalStartedWarning,
                ),
              if (inspection)
                _Warning(
                  key: const Key('task-removal-inspection'),
                  text: l10n.taskRemovalInspectionWarning,
                ),
              if (widget.hasPhotos)
                _Warning(text: l10n.taskRemovalPhotosWarning),
              const SizedBox(height: 14),
              Text(
                l10n.taskRemovalReason,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final reason in TaskRemovalReason.values)
                    ChoiceChip(
                      key: Key('task-removal-reason-${reason.name}'),
                      label: Text(reason.label(l10n)),
                      selected: _reason == reason,
                      onSelected: (_) => setState(() => _reason = reason),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('task-removal-note'),
                controller: _note,
                maxLength: 300,
                minLines: 1,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.taskRemovalNote,
                  errorText: _triedEmptyOther &&
                          _reason == TaskRemovalReason.other &&
                          _note.text.trim().isEmpty
                      ? l10n.taskRemovalNoteRequired
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('task-removal-confirm'),
                style: FilledButton.styleFrom(backgroundColor: color),
                onPressed: _reason == null
                    ? null
                    : () {
                        if (reasonText == null) {
                          setState(() => _triedEmptyOther = true);
                          return;
                        }
                        Navigator.of(context).pop(reasonText);
                      },
                child: Text(
                  _isDelete
                      ? l10n.taskDeleteConfirm(count)
                      : l10n.taskCancelConfirm(count),
                ),
              ),
              TextButton(
                key: const Key('task-removal-keep'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.taskRemovalKeep),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Warning extends StatelessWidget {
  const _Warning({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(
              Icons.warning_amber_rounded,
              size: 18,
              color: AppColors.orange,
            ),
            const SizedBox(width: 6),
            Expanded(child: Text(text)),
          ],
        ),
      );
}

/// Asks, cancels or deletes [tasks], and shows "Task cancelled · Undo" for
/// [taskUndoDuration]. Returns true when the change went through.
Future<bool> removeTasksWithUndo(
  BuildContext context, {
  required TaskWorkspaceController workspace,
  required TaskRemovalMode mode,
  required List<FarmTask> tasks,
  List<String> toldNames = const <String>[],
  bool hasPhotos = false,
  Future<void> Function()? onChanged,
}) async {
  if (tasks.isEmpty) return false;
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  if (!_isOnline(context)) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.taskRemovalNeedsInternet)),
    );
    return false;
  }
  final reason = await showTaskRemovalSheet(
    context,
    mode: mode,
    tasks: tasks,
    toldNames: toldNames,
    hasPhotos: hasPhotos,
  );
  if (reason == null) return false;
  final ids = <String>[for (final task in tasks) task.id];
  final int count;
  try {
    count = mode == TaskRemovalMode.delete
        ? await workspace.deleteTasks(ids, reason)
        : await workspace.cancelTasks(ids, reason);
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(_failureText(l10n, error))));
    return false;
  }
  await onChanged?.call();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const Key('task-removal-done'),
        duration: taskUndoDuration,
        content: Text(
          mode == TaskRemovalMode.delete
              ? l10n.taskDeletedDone(count)
              : l10n.taskCancelledDone(count),
        ),
        action: SnackBarAction(
          key: const Key('task-removal-undo'),
          label: l10n.taskUndo,
          onPressed: () async {
            var moved = 0;
            try {
              for (final id in ids) {
                moved += (await workspace.restoreTask(id)).issuesNotRestored;
              }
            } catch (error) {
              messenger.showSnackBar(
                SnackBar(content: Text(_failureText(l10n, error))),
              );
              return;
            }
            await onChanged?.call();
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  moved == 0
                      ? l10n.taskRestoredDone
                      : l10n.taskRestoredIssuesMoved(moved),
                ),
              ),
            );
          },
        ),
      ),
    );
  return true;
}

/// Restores one cancelled or deleted task and says how it went.
Future<bool> restoreTaskWithMessage(
  BuildContext context, {
  required TaskWorkspaceController workspace,
  required FarmTask task,
  Future<void> Function()? onChanged,
}) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  if (!_isOnline(context)) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.taskRemovalNeedsInternet)),
    );
    return false;
  }
  try {
    final result = await workspace.restoreTask(task.id);
    await onChanged?.call();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.issuesNotRestored == 0
              ? l10n.taskRestoredDone
              : l10n.taskRestoredIssuesMoved(result.issuesNotRestored),
        ),
      ),
    );
    return true;
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(_failureText(l10n, error))));
    return false;
  }
}

bool _isOnline(BuildContext context) =>
    AppServicesScope.maybeOf(context)?.connectivity.isOnline ?? true;

String _failureText(AppLocalizations l10n, Object error) {
  if (error is OperationFailure) {
    if (error.kind == OperationFailureKind.offline) {
      return l10n.taskRemovalNeedsInternet;
    }
    if (error.kind == OperationFailureKind.invalidInput &&
        error.message.trim().isNotEmpty) {
      return error.message;
    }
  }
  return l10n.taskRemovalFailed;
}
