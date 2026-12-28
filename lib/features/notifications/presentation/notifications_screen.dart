import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/l10n/domain_labels.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/paper_background.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/dashboard_attention.dart';
import 'package:al_wahat_farm_flutter/features/inventory/domain/inventory_models.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/notifications/domain/app_notification.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/notifications_controller.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/push_setup_card.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The bell's list: newest first, unread in bold with a dot. Each line has
/// the icon and colour of its task or issue type, so it can be recognised
/// without reading. Tapping opens what it is about and marks it read.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({this.controller, super.key});

  /// Injected in tests; otherwise the signed-in app's controller.
  final NotificationsController? controller;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller ?? NotificationsScope.maybeOf(context);
    final l10n = context.l10n;
    return PaperBackground(
      child: Material(
        type: MaterialType.transparency,
        child: controller == null
            ? Center(child: Text(l10n.notificationsLoadFailed))
            : ListenableBuilder(
                listenable: controller,
                builder: (context, _) => RefreshIndicator(
                  onRefresh: controller.load,
                  child: ListView(
                    key: const Key('notifications-list'),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          WahatBackButton(
                            tooltip: l10n.commonBack,
                            onPressed: () => context.canPop()
                                ? context.pop()
                                : context.go('/home'),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              l10n.notifications,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ),
                          if (controller.unreadCount > 0)
                            TextButton.icon(
                              key: const Key('notifications-mark-all'),
                              onPressed: controller.markAllRead,
                              icon: const Icon(Icons.done_all, size: 18),
                              label: Text(l10n.notificationsMarkAllRead),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const PushSetupCard(showHelp: true),
                      if (controller.status == NotificationsStatus.loading &&
                          controller.items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(30),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (controller.status ==
                              NotificationsStatus.failure &&
                          controller.items.isEmpty)
                        _Message(l10n.notificationsLoadFailed)
                      else if (controller.items.isEmpty)
                        _Message(l10n.notificationsEmpty)
                      else
                        WahatCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: <Widget>[
                              for (final item in controller.items)
                                _NotificationTile(
                                  item: item,
                                  onTap: () {
                                    controller.markRead(item);
                                    final route = item.route;
                                    if (route != null) context.go(route);
                                  },
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            children: <Widget>[
              const Icon(Icons.notifications_none,
                  size: 44, color: AppColors.muted),
              const SizedBox(height: 8),
              Text(text, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});

  final AppNotification item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final note = switch (item.kind) {
      NotificationKind.taskReturned => item.text('note'),
      NotificationKind.taskCancelled => item.text('reason'),
      NotificationKind.voiceSummary => item.text('details'),
      _ => null,
    };
    return InkWell(
      key: Key('notification-${item.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            OptionBadge(notificationVisual(item), size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    notificationLine(l10n, item),
                    style: TextStyle(
                      fontWeight:
                          item.isRead ? FontWeight.w500 : FontWeight.w800,
                    ),
                  ),
                  if (note != null && note.isNotEmpty)
                    Text(note, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 2),
                  Text(
                    taskDateTimeLabel(item.createdAt),
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.muted),
                  ),
                ],
              ),
            ),
            if (!item.isRead)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8, top: 6),
                child: Container(
                  key: Key('notification-unread-${item.id}'),
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: item.urgent ? AppColors.issue : AppColors.green,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The line for a notification, in the reader's language.
String notificationLine(AppLocalizations l10n, AppNotification item) {
  final title = item.text('title') ?? '';
  return switch (item.kind) {
    NotificationKind.taskAssigned => l10n.notifTaskAssigned(title),
    NotificationKind.taskReturned => l10n.notifTaskReturned(title),
    NotificationKind.taskCancelled => l10n.notifTaskCancelled(title),
    NotificationKind.taskRestored => l10n.notifTaskRestored(title),
    NotificationKind.taskNeedsReview => l10n.notifTaskNeedsReview(title),
    NotificationKind.taskReminder => l10n.notifTaskReminder(title),
    NotificationKind.issueReported => l10n.notifIssueReported(
        _issueType(item)?.localizedLabel(l10n) ?? l10n.notifUnknown,
        item.text('tree_code') ?? '',
      ),
    NotificationKind.stockSkipped => l10n.notifStockSkipped(
        item.text('plan_title') ?? '',
        item.text('item_name') ?? '',
      ),
    NotificationKind.stockLow => l10n.notifStockLow(
        item.text('item_name') ?? '',
        item.text('quantity') ?? '',
        _unit(item)?.localizedLabel(l10n) ?? '',
      ),
    NotificationKind.dailyTasks =>
      l10n.notifDailyTasks(item.text('count') ?? '0'),
    NotificationKind.dailySummary =>
      (int.tryParse(item.text('overdue') ?? '') ?? 0) > 0
          ? l10n.notifDailySummaryOverdue(
              item.text('completed') ?? '0',
              item.text('issues') ?? '0',
              item.text('review') ?? '0',
              item.text('overdue')!,
            )
          : l10n.notifDailySummary(
              item.text('completed') ?? '0',
              item.text('issues') ?? '0',
              item.text('review') ?? '0',
            ),
    NotificationKind.peopleNotStarted =>
      l10n.notifPeopleNotStarted(item.text('names') ?? ''),
    NotificationKind.issuesUnhandled =>
      l10n.notifIssuesUnhandled(item.text('count') ?? '0'),
    NotificationKind.lineProblem => l10n.notifLineProblem(
        item.text('zone') ?? '',
        item.text('water_trees') ?? '0',
        item.text('trees') ?? '0',
      ),
    NotificationKind.sectionsNotChecked =>
      l10n.notifSectionsNotChecked(item.text('codes') ?? ''),
    NotificationKind.voiceSummary => l10n.notifVoiceSummary(
        item.text('changes') ?? '0',
        item.text('requests') ?? '0',
      ),
    NotificationKind.unknown => l10n.notifUnknown,
  };
}

/// The picture for a notification: its task or issue type, with a corner
/// mark for returned, review and reminder.
OptionVisual notificationVisual(AppNotification item) {
  OptionVisual task([IconData? corner]) {
    final visual = _taskType(item)?.visual ??
        const OptionVisual(Icons.assignment_outlined, AppColors.green);
    final icon = visual.icon;
    if (corner == null || icon == null) return visual;
    return OptionVisual(icon, visual.color, corner: corner);
  }

  return switch (item.kind) {
    NotificationKind.taskAssigned => task(),
    NotificationKind.taskReturned => task(Icons.undo),
    NotificationKind.taskCancelled => task(Icons.block),
    NotificationKind.taskRestored => task(Icons.restore),
    NotificationKind.taskNeedsReview => task(Icons.rate_review),
    NotificationKind.taskReminder => task(Icons.alarm),
    NotificationKind.issueReported => _issueType(item)?.visual ??
        const OptionVisual(Icons.report_problem_outlined, AppColors.issue),
    NotificationKind.stockSkipped => const OptionVisual(
        Icons.event_busy_outlined,
        AppColors.issue,
        corner: Icons.inventory_2,
      ),
    NotificationKind.stockLow =>
      const OptionVisual(Icons.inventory_2_outlined, AppColors.issue),
    NotificationKind.dailyTasks =>
      const OptionVisual(Icons.wb_sunny_outlined, AppColors.green),
    NotificationKind.dailySummary =>
      const OptionVisual(Icons.insights_outlined, AppColors.green),
    NotificationKind.peopleNotStarted => AttentionKind.notStarted.visual,
    NotificationKind.issuesUnhandled => AttentionKind.urgentIssues.visual,
    NotificationKind.lineProblem => TreeIssueType.insufficientIrrigation.visual,
    NotificationKind.sectionsNotChecked => TaskType.treeInspection.visual,
    NotificationKind.voiceSummary =>
      const OptionVisual(Icons.record_voice_over_outlined, AppColors.green),
    NotificationKind.unknown =>
      const OptionVisual(Icons.notifications_none, AppColors.green),
  };
}

TaskType? _taskType(AppNotification item) {
  final wire = item.text('task_type');
  if (wire == null) return null;
  try {
    return TaskType.fromJson(wire);
  } catch (_) {
    return null;
  }
}

TreeIssueType? _issueType(AppNotification item) {
  final wire = item.text('issue_type');
  if (wire == null) return null;
  try {
    return TreeIssueType.fromJson(wire);
  } catch (_) {
    return null;
  }
}

InventoryUnit? _unit(AppNotification item) {
  final wire = item.text('unit');
  if (wire == null) return null;
  try {
    return InventoryUnit.fromJson(wire);
  } catch (_) {
    return null;
  }
}
