import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/web/web_platform.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/dashboard_attention.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/owner_dashboard.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/owner_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// A dashboard card's eyebrow and title, with an optional figure on the
/// trailing side.
class DashboardCardHeader extends StatelessWidget {
  const DashboardCardHeader({
    required this.eyebrow,
    required this.title,
    this.trailing,
    super.key,
  });

  final String eyebrow;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Eyebrow(eyebrow),
                const SizedBox(height: 6),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      );
}

/// "Needs your attention": one line per thing that needs a decision,
/// worst first, each opening the list or screen that settles it.
class AttentionCard extends StatelessWidget {
  const AttentionCard({required this.items, required this.now, super.key});

  final List<AttentionItem> items;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final actionable = items.where((item) => !item.isInfo).toList();
    final info = items.where((item) => item.isInfo).toList();
    return WahatCard(
      key: const Key('dashboard-attention'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DashboardCardHeader(
            eyebrow: l10n.dashboardAttentionEyebrow,
            title: l10n.dashboardAttentionTitle,
          ),
          const SizedBox(height: 8),
          if (actionable.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.check_circle, color: AppColors.green),
                  const SizedBox(width: 10),
                  Expanded(child: Text(l10n.dashboardAttentionNone)),
                ],
              ),
            ),
          for (final item in actionable) _AttentionTile(item: item, now: now),
          for (final item in info)
            _AttentionTile(item: item, now: now, muted: true),
        ],
      ),
    );
  }
}

class _AttentionTile extends StatelessWidget {
  const _AttentionTile({
    required this.item,
    required this.now,
    this.muted = false,
  });

  final AttentionItem item;
  final DateTime now;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final subtitle = _subtitle(context, l10n);
    return ListTile(
      key: Key('attention-${item.kind.name}-${item.name ?? ''}'),
      contentPadding: EdgeInsets.zero,
      leading: OptionBadge(item.kind.visual, size: muted ? 32 : 40),
      title: Text(
        _title(l10n),
        style: TextStyle(
          color: muted ? AppColors.muted : AppColors.ink,
          fontWeight: muted ? FontWeight.w600 : FontWeight.w700,
        ),
      ),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            _action(l10n),
            style: const TextStyle(
              color: AppColors.green,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.green),
        ],
      ),
      onTap: () => context.go(item.route),
    );
  }

  String _title(AppLocalizations l10n) => switch (item.kind) {
        AttentionKind.urgentIssues => l10n.dashboardUrgentIssues(item.count),
        AttentionKind.highIssues => l10n.dashboardHighIssues(item.count),
        AttentionKind.tasksToReview => l10n.dashboardTasksToReview(item.count),
        AttentionKind.overdueTasks => l10n.dashboardOverdueTasks(item.count),
        AttentionKind.notStarted => item.name == null
            ? l10n.dashboardPeopleNotStarted(item.count)
            : l10n.dashboardPersonNotStarted(item.name!),
        AttentionKind.unfinishedInspection =>
          l10n.dashboardUnfinishedInspection(item.name ?? ''),
        AttentionKind.issuesToConfirm =>
          l10n.dashboardIssuesToConfirm(item.count),
        AttentionKind.unassignedTasks =>
          l10n.dashboardUnassignedTasks(item.count),
        AttentionKind.stuckTasks => l10n.dashboardStuckTasks(item.count),
        AttentionKind.issuesWithoutTask =>
          l10n.dashboardIssuesWithoutTask(item.count),
        AttentionKind.lowStock => l10n.dashboardLowStock(item.name ?? ''),
        AttentionKind.blockedRun => l10n.dashboardBlockedRun(item.name ?? ''),
        AttentionKind.noMinimums => l10n.dashboardNoMinimums(item.count),
      };

  String? _subtitle(BuildContext context, AppLocalizations l10n) =>
      switch (item.kind) {
        AttentionKind.unfinishedInspection => l10n.dashboardInspectionProgress(
            item.detail ?? '',
            dashboardRelativeDay(context, item.date, now),
          ),
        AttentionKind.lowStock => l10n.dashboardStockLeft(item.detail ?? ''),
        AttentionKind.blockedRun => item.date == null
            ? null
            : DateFormat.MMMEd(Localizations.localeOf(context).toString())
                .format(item.date!),
        AttentionKind.issuesWithoutTask => l10n.dashboardIssuesWithoutTaskHint,
        AttentionKind.issuesToConfirm => l10n.dashboardIssuesToConfirmHint,
        AttentionKind.noMinimums => l10n.dashboardNoMinimumsHint,
        _ => null,
      };

  String _action(AppLocalizations l10n) => switch (item.kind) {
        AttentionKind.tasksToReview => l10n.dashboardActionReview,
        AttentionKind.overdueTasks ||
        AttentionKind.stuckTasks =>
          l10n.dashboardActionPlan,
        AttentionKind.unassignedTasks ||
        AttentionKind.issuesWithoutTask =>
          l10n.dashboardActionAssign,
        AttentionKind.lowStock => l10n.dashboardActionAddStock,
        AttentionKind.noMinimums => l10n.dashboardActionSet,
        _ => l10n.dashboardActionOpen,
      };
}

/// "Today's work": one progress bar, then one row per person with work.
class TodayCard extends StatelessWidget {
  const TodayCard({required this.today, super.key});

  final DashboardToday today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final share = today.total == 0 ? 0.0 : today.done / today.total;
    return WahatCard(
      key: const Key('dashboard-today'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DashboardCardHeader(
            eyebrow: l10n.dashboardTodayEyebrow,
            title: l10n.dashboardTodayTitle,
            trailing: Text(
              l10n.dashboardDoneOf(today.done, today.total),
              key: const Key('dashboard-today-done'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 10,
              color: AppColors.green,
              backgroundColor: AppColors.softGreen,
              semanticsLabel: l10n.dashboardTodayTitle,
              semanticsValue: l10n.dashboardDoneOf(today.done, today.total),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            today.total == 0
                ? l10n.dashboardNoTasksToday
                : l10n.dashboardTodayBreakdown(
                    today.inProgress, today.notStarted),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (today.people.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            const Divider(height: 1),
            for (final person in today.people)
              _PersonRow(
                person: person,
                flagNotStarted: today.afterNoActivityCutoff,
              ),
          ],
          if (!OperationalContextScope.isReadOnly(context)) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  key: const Key('dashboard-new-task'),
                  onPressed: () => context.go('/tasks/create'),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.dashboardNewTask),
                ),
                OutlinedButton.icon(
                  key: const Key('dashboard-new-inspection'),
                  onPressed: () => context.go('/tasks/create-inspection'),
                  icon: const Icon(Icons.route_outlined),
                  label: Text(l10n.inspectionCreateTitle),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person, required this.flagNotStarted});

  final PersonWork person;
  final bool flagNotStarted;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final warn = flagNotStarted && person.notStartedToday;
    final last = person.lastActivityAt;
    final status = warn
        ? l10n.dashboardNotStarted
        : last != null
            ? l10n.dashboardLastActivity(
                DateFormat.Hm(Localizations.localeOf(context).toString())
                    .format(last.toLocal()),
              )
            : person.todayTotal == 0
                ? l10n.dashboardNothingToday
                : null;
    final details = <String>[
      if (person.todayTotal > 0)
        l10n.dashboardPersonToday(person.todayDone, person.todayTotal),
      l10n.dashboardPersonOpen(person.openTotal),
      if (person.overdue > 0) l10n.dashboardPersonOverdue(person.overdue),
    ].join(' · ');
    return InkWell(
      key: Key('dashboard-person-${person.profileId}'),
      onTap: () => context.go('/tasks?person=${person.profileId}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: <Widget>[
            CircleAvatar(
              radius: 20,
              backgroundColor: warn
                  ? OptionColors.paused.withOpacity(0.15)
                  : AppColors.softGreen,
              foregroundColor: warn ? OptionColors.paused : AppColors.green,
              child: Text(
                _initials(person.fullName),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    person.fullName,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(details, style: Theme.of(context).textTheme.bodySmall),
                  if (status != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Row(
                      children: <Widget>[
                        if (warn) ...<Widget>[
                          const Icon(Icons.warning_amber_rounded,
                              size: 15, color: OptionColors.paused),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  warn ? FontWeight.w800 : FontWeight.w600,
                              color: warn ? AppColors.ink : AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (person.phoneNumber != null &&
                person.phoneNumber!.trim().isNotEmpty)
              IconButton(
                key: Key('dashboard-call-${person.profileId}'),
                tooltip: l10n.dashboardCall(person.fullName),
                icon: const Icon(Icons.call_outlined),
                onPressed: () => _call(context, person.phoneNumber!),
              ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }

  void _call(BuildContext context, String number) {
    if (openPhoneDialer(number)) return;
    Clipboard.setData(ClipboardData(text: number));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.dashboardNumberCopied(number))),
    );
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first;
  if (parts.length == 1) return first.toUpperCase();
  return '$first${parts.last.characters.first}'.toUpperCase();
}
