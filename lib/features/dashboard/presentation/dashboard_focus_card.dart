import 'dart:async';

import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/app_services.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/l10n/domain_labels.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/owner_dashboard.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_controller.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_today_cards.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/owner_dashboard_screen.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/issue_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_workspace_controller.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// How many zones the card lists.
const int _shownZones = 5;

/// Stands in for the task workspace in tests that inject members.
final Listenable _noChanges = ValueNotifier<int>(0);

/// "Where to focus": irrigation zones ranked by the priority score, so the
/// owner sees places, not single issues. A zone whose water problems hit
/// many trees is a line problem: one valve-and-line job, not many trees.
class FocusCard extends StatelessWidget {
  const FocusCard({
    required this.dashboard,
    required this.controller,
    super.key,
  });

  final OwnerDashboard dashboard;
  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final zones = dashboard.focus.take(_shownZones).toList();
    return WahatCard(
      key: const Key('dashboard-focus'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DashboardCardHeader(
            eyebrow: l10n.dashboardFocusEyebrow,
            title: l10n.dashboardFocusTitle,
          ),
          const SizedBox(height: 6),
          Text(
            zones.isEmpty ? l10n.dashboardFocusNone : l10n.dashboardFocusHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          for (final zone in zones) ...<Widget>[
            const SizedBox(height: 10),
            _ZoneRow(
              zone: zone,
              now: dashboard.generatedAt,
              onFix: () => showFixTaskSheet(context, controller, zone),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const Key('dashboard-problem-map'),
              onPressed: () => context.go('/map?issues=1'),
              icon: const Icon(Icons.map_outlined),
              label: Text(l10n.dashboardProblemMap),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoneRow extends StatelessWidget {
  const _ZoneRow({required this.zone, required this.now, required this.onFix});

  final FocusZone zone;
  final DateTime now;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = zone.mainType;
    final name = '${zone.sectionCode} · ${zone.shortCode}';
    return DecoratedBox(
      key: Key('dashboard-zone-${zone.zoneId}'),
      decoration: BoxDecoration(
        border: Border.all(
          color: zone.lineProblem ? OptionColors.water : AppColors.line,
          width: zone.lineProblem ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (type != null)
                  OptionBadge(
                    type.visual,
                    size: 34,
                    semanticLabel: type.localizedLabel(l10n),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (zone.lineProblem)
                            _Tag(
                              text: l10n.dashboardLineProblem,
                              color: OptionColors.water,
                            ),
                          if (zone.urgent > 0)
                            _Tag(
                              text: l10n.dashboardUrgentCount(zone.urgent),
                              color: OptionColors.severity[3],
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.dashboardZoneIssues(
                          zone.openIssues,
                          zone.treesWithIssues,
                          zone.trees,
                        ),
                      ),
                      if (zone.lineProblem)
                        Text(
                          l10n.dashboardLineProblemHint(zone.waterTrees),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      Text(
                        l10n.dashboardZoneChecked(
                          dashboardRelativeDay(
                              context, zone.lastCheckedAt, now),
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              children: <Widget>[
                TextButton(
                  key: Key('dashboard-zone-issues-${zone.zoneId}'),
                  onPressed: () => context.go('/issues?zone=${zone.zoneId}'),
                  child: Text(l10n.dashboardZoneIssuesButton),
                ),
                TextButton(
                  key: Key('dashboard-zone-map-${zone.zoneId}'),
                  onPressed: () =>
                      context.go('/map?focus=zone:${zone.zoneId}&issues=1'),
                  child: Text(l10n.dashboardZoneMapButton),
                ),
                if (zone.assignableIssueIds.isNotEmpty &&
                    !OperationalContextScope.isReadOnly(context))
                  FilledButton.tonal(
                    key: Key('dashboard-zone-fix-${zone.zoneId}'),
                    onPressed: onFix,
                    child: Text(
                        l10n.dashboardFixTask(zone.assignableIssueIds.length)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: color.withOpacity(0.45)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ),
      );
}

/// Asks who fixes [zone]'s open issues and when, then makes one task.
Future<void> showFixTaskSheet(
  BuildContext context,
  DashboardController controller,
  FocusZone zone,
) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FixTaskSheet(
        controller: controller,
        zone: zone,
        workspace: TaskWorkspaceScope.maybeOf(context),
        issues: IssueWorkspaceScope.maybeOf(context),
        offline:
            AppServicesScope.maybeOf(context)?.connectivity.isOffline ?? false,
        onCreated: (taskId) => context.go('/tasks/$taskId'),
      ),
    );

class FixTaskSheet extends StatefulWidget {
  const FixTaskSheet({
    required this.controller,
    required this.zone,
    required this.onCreated,
    this.workspace,
    this.issues,
    this.offline = false,
    this.members,
    super.key,
  });

  final DashboardController controller;
  final FocusZone zone;
  final ValueChanged<String> onCreated;
  final TaskWorkspaceController? workspace;
  final IssueWorkspaceController? issues;
  final bool offline;

  /// Injected in tests; otherwise from [workspace].
  final List<TaskAssignee>? members;

  @override
  State<FixTaskSheet> createState() => _FixTaskSheetState();
}

class _FixTaskSheetState extends State<FixTaskSheet> {
  late final TextEditingController _title;
  String? _assignee;
  bool _tomorrow = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController();
    widget.workspace?.loadAssignableMembers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_title.text.isEmpty) {
      final l10n = context.l10n;
      final zone = widget.zone;
      final name = '${zone.sectionCode} · ${zone.shortCode}';
      _title.text = zone.lineProblem
          ? l10n.dashboardFixTitleLine(name)
          : l10n.dashboardFixTitle(
              zone.mainType?.localizedLabel(l10n) ?? '',
              name,
            );
    }
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  List<TaskAssignee> get _members {
    final members = List<TaskAssignee>.of(
      widget.members ??
          widget.workspace?.assignableMembers ??
          const <TaskAssignee>[],
    );
    // Workers first: they do the field work.
    members.sort((a, b) {
      final rank = (a.role == 'worker' ? 0 : 1) - (b.role == 'worker' ? 0 : 1);
      return rank != 0 ? rank : a.fullName.compareTo(b.fullName);
    });
    return members;
  }

  Future<void> _create() async {
    final assignee = _assignee;
    if (assignee == null || _title.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day + (_tomorrow ? 1 : 0));
    try {
      final taskId = await widget.controller.createFixTask(
        issueIds: widget.zone.assignableIssueIds,
        assigneeProfileId: assignee,
        title: _title.text.trim(),
        scheduledFor: day,
      );
      unawaited(widget.workspace?.refresh());
      unawaited(widget.issues?.load());
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onCreated(taskId);
    } on OperationFailure catch (failure) {
      setState(() {
        _busy = false;
        _error = failure.kind == OperationFailureKind.conflict
            ? context.l10n.dashboardFixConflict
            : failure.message;
      });
    } catch (_) {
      setState(() {
        _busy = false;
        _error = context.l10n.dashboardFixFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final workspace = widget.workspace;
    final body = ListenableBuilder(
      listenable: workspace ?? _noChanges,
      builder: (context, _) {
        final members = _members;
        final loading = widget.members == null &&
            (workspace?.membersLoading ?? false) &&
            members.isEmpty;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.dashboardFixSheetTitle(
                  '${widget.zone.sectionCode} · ${widget.zone.shortCode}'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(l10n
                .dashboardFixSheetHint(widget.zone.assignableIssueIds.length)),
            const SizedBox(height: 14),
            TextField(
              key: const Key('fix-task-title'),
              controller: _title,
              decoration:
                  InputDecoration(labelText: l10n.dashboardFixTitleLabel),
            ),
            const SizedBox(height: 14),
            Text(l10n.dashboardFixWho,
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            if (loading)
              const LinearProgressIndicator()
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final member in members)
                    ChoiceChip(
                      key: Key('fix-task-person-${member.profileId}'),
                      label: Text(member.fullName),
                      selected: _assignee == member.profileId,
                      onSelected: (_) =>
                          setState(() => _assignee = member.profileId),
                    ),
                ],
              ),
            const SizedBox(height: 14),
            Text(l10n.dashboardFixWhen,
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: <ButtonSegment<bool>>[
                ButtonSegment<bool>(
                  value: false,
                  label: Text(l10n.dashboardPeriodToday),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text(l10n.dashboardTomorrow),
                ),
              ],
              selected: <bool>{_tomorrow},
              onSelectionChanged: (value) =>
                  setState(() => _tomorrow = value.single),
            ),
            if (widget.offline) ...<Widget>[
              const SizedBox(height: 12),
              Text(l10n.dashboardFixOffline,
                  style: const TextStyle(color: AppColors.issue)),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.issue)),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('fix-task-create'),
              onPressed:
                  _busy || widget.offline || _assignee == null ? null : _create,
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.assignment_turned_in_outlined),
              label: Text(l10n.dashboardFixCreate),
            ),
          ],
        );
      },
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(child: body),
    );
  }
}
