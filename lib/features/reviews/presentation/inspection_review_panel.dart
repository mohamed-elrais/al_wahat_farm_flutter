import 'dart:math' as math;

import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/l10n/domain_labels.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/media/photo_links.dart';
import 'package:al_wahat_farm_flutter/core/media/stored_photo.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/inspections/data/inspection_repository.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_models.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_walk.dart';
import 'package:al_wahat_farm_flutter/features/inspections/presentation/inspection_walk_map.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/reviews/data/inspection_approval_repository.dart';
import 'package:al_wahat_farm_flutter/features/reviews/domain/inspection_review.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:flutter/material.dart';

/// The review of a tree inspection (COLOR_BY_AND_REVIEW_PLAN.md B): what was
/// found and where, each issue with its photo for the engineer to confirm,
/// dismiss or re-grade, and one approval that creates the work.
class InspectionReviewPanel extends StatefulWidget {
  const InspectionReviewPanel({
    required this.taskId,
    required this.inspections,
    required this.canApprove,
    required this.onApproved,
    this.approvals,
    this.hierarchy,
    this.links,
    this.isOnline,
    this.today,
    super.key,
  });

  final String taskId;
  final InspectionRepository inspections;

  /// Null hides the approve button (no connection to Supabase).
  final InspectionApprovalRepository? approvals;

  /// Whether the task is waiting for a decision.
  final bool canApprove;

  /// Reloads the review and the task list after approval.
  final Future<void> Function() onApproved;
  final FarmHierarchy? hierarchy;
  final PhotoLinkProvider? links;
  final bool Function()? isOnline;
  final DateTime? today;

  @override
  State<InspectionReviewPanel> createState() => _InspectionReviewPanelState();
}

class _InspectionReviewPanelState extends State<InspectionReviewPanel> {
  InspectionReview? _review;
  Object? _loadError;
  final Map<String, InspectionIssueDecision> _decisions =
      <String, InspectionIssueDecision>{};
  TreeIssueType? _type;
  String? _tree;
  late DateTime _date = _tomorrow();
  bool _busy = false;
  String? _message;
  bool _approved = false;

  DateTime _tomorrow() {
    final now = widget.today ?? DateTime.now();
    return DateUtils.dateOnly(now).add(const Duration(days: 1));
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final details = await widget.inspections.loadByTask(widget.taskId);
      if (mounted) setState(() => _review = InspectionReview.from(details));
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
  }

  String get _sectionCode {
    final review = _review;
    if (review == null) return '';
    return widget.hierarchy?.sectionById(review.session.sectionId)?.code ?? '';
  }

  /// Records one change to [issue], keeping its other changes; choosing what
  /// the inspector reported undoes that change.
  void _decide(
    InspectionReviewIssue issue, {
    bool? dismiss,
    IssueSeverity? severity,
    TreeIssueType? type,
  }) {
    final id = issue.issueId!;
    final current = _decisions[id];
    final nextSeverity = severity ?? current?.severity;
    final nextType = type ?? current?.type;
    final next = InspectionIssueDecision(
      issueId: id,
      dismiss: dismiss ?? current?.dismiss ?? false,
      severity: nextSeverity == issue.severity ? null : nextSeverity,
      type: nextType == issue.type ? null : nextType,
    );
    setState(() {
      if (next.changesNothing) {
        _decisions.remove(id);
      } else {
        _decisions[id] = next;
      }
    });
  }

  /// Types another kept issue on the same tree already has: one tree
  /// can't have the same issue twice.
  Set<TreeIssueType> _takenTypes(
    InspectionReview review,
    InspectionReviewIssue issue,
  ) =>
      <TreeIssueType>{
        for (final other in review.found)
          if (other.issueId != issue.issueId &&
              other.tree.treeId == issue.tree.treeId &&
              !(_decisions[other.issueId]?.dismiss ?? false))
            _decisions[other.issueId]?.type ?? other.type,
      };

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(widget.today ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: today,
      lastDate: today.add(const Duration(days: 60)),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _approve() async {
    final approvals = widget.approvals;
    if (approvals == null || _busy) return;
    final l10n = context.l10n;
    if (!(widget.isOnline?.call() ?? true)) {
      setState(() => _message = l10n.inspectionReviewNeedsConnection);
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await approvals.approve(
        taskId: widget.taskId,
        decisions: _decisions.values.toList(growable: false),
        scheduledFor: _date,
        waterTitle: l10n.inspectionReviewWaterTitle(_sectionCode),
        weedTitle: l10n.inspectionReviewWeedTitle(_sectionCode),
      );
      if (!mounted) return;
      setState(() {
        _approved = true;
        _message = l10n.inspectionReviewApproved;
      });
      await widget.onApproved();
    } catch (_) {
      if (mounted) {
        setState(() => _message = l10n.inspectionReviewApproveFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final review = _review;
    if (_loadError != null) {
      return WahatCard(
        child: Row(
          children: <Widget>[
            Expanded(child: Text(l10n.inspectionReviewLoadFailed)),
            TextButton(onPressed: _load, child: Text(l10n.commonRetry)),
          ],
        ),
      );
    }
    if (review == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      key: const Key('inspection-review-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _summary(review),
        const SizedBox(height: 12),
        if (review.found.isNotEmpty) ...<Widget>[
          _map(review),
          const SizedBox(height: 12),
        ],
        _issues(review),
        if (widget.canApprove && !_approved && widget.approvals != null) ...[
          const SizedBox(height: 12),
          _approval(review),
        ],
        if (_message != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _message!,
            key: const Key('inspection-review-message'),
            style: TextStyle(
              color: _approved ? AppColors.green : AppColors.issue,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }

  Widget _summary(InspectionReview review) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final session = review.session;
    final duration = review.duration;
    String time(DateTime value) {
      final local = value.toLocal();
      return '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}';
    }

    return WahatCard(
      key: const Key('inspection-review-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.inspectionReviewSummaryTitle,
              style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          if (duration != null)
            _Line(
              icon: Icons.schedule,
              text: l10n.inspectionReviewTime(
                time(session.startedAt!),
                time(session.submittedAt!),
                math.max(1, duration.inMinutes),
              ),
            ),
          _Line(
            icon: Icons.park_outlined,
            text: l10n.inspectionReviewCoverage(
              session.inspectedTrees,
              session.totalTrees,
              session.totalStations,
            ),
          ),
          _Line(
            icon: Icons.report_problem_outlined,
            text: l10n.inspectionReviewFound(
              review.count(InspectionStationObservationOutcome.detected),
              review.count(InspectionStationObservationOutcome.confirmed),
              review.count(InspectionStationObservationOutcome.notObserved),
            ),
          ),
          if (review.found.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: <Widget>[
                for (final entry in review.bySeverity.entries.toList().reversed)
                  if (entry.value > 0)
                    _Count(
                      visual: entry.key.visual,
                      count: entry.value,
                      label: entry.key.localizedLabel(l10n),
                    ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: <Widget>[
                for (final entry in review.byType)
                  _Count(
                    visual: entry.key.visual,
                    count: entry.value,
                    label: entry.key.localizedLabel(l10n),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _map(InspectionReview review) {
    final l10n = context.l10n;
    final details = review.details;
    final walk = InspectionWalk(details.items.map((item) => item.routeItem));
    if (!walk.hasCoordinates) return const SizedBox.shrink();
    final worst = review.worstByTree(_decisions);
    final marks = <String, InspectionTreeMark>{
      for (final item in details.items)
        if (item.status == InspectionItemStatus.inspected)
          item.routeItem.treeId: worst.containsKey(item.routeItem.treeId)
              ? InspectionTreeMark.flagged
              : InspectionTreeMark.done,
    };
    return WahatCard(
      key: const Key('inspection-review-map'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.inspectionReviewMapTitle,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) => SizedBox(
              height: InspectionWalkMap.heightFor(walk, constraints.maxWidth)
                  .clamp(160.0, 300.0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.line),
                ),
                child: InspectionWalkMap(
                  walk: walk,
                  marks: marks,
                  currentStation: -1,
                  semanticsLabel: l10n.inspectionReviewMapTitle,
                  selectedTreeId: _tree,
                  treeColors: <String, Color>{
                    for (final entry in worst.entries)
                      entry.key: entry.value.visual.color,
                  },
                  onTapTree: (tree) => setState(() {
                    _tree = worst.containsKey(tree.treeId) ? tree.treeId : null;
                  }),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _issues(InspectionReview review) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final found = review.found;
    final notSeen = review.issues
        .where((issue) =>
            issue.outcome == InspectionStationObservationOutcome.notObserved)
        .toList(growable: false);
    final shown = found
        .where((issue) => _type == null || issue.type == _type)
        .where((issue) => _tree == null || issue.tree.treeId == _tree)
        .toList(growable: false);
    final treeCode = _tree == null
        ? null
        : found.firstWhere((issue) => issue.tree.treeId == _tree).tree.treeCode;
    return WahatCard(
      key: const Key('inspection-review-issues'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.inspectionReviewIssuesTitle(found.length),
              style: theme.textTheme.titleLarge),
          if (found.isEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(l10n.inspectionReviewNoIssues),
          ] else ...<Widget>[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  if (treeCode != null) ...<Widget>[
                    InputChip(
                      key: const Key('inspection-review-tree-filter'),
                      label: Text(l10n.inspectionReviewTreeFilter(treeCode)),
                      onDeleted: () => setState(() => _tree = null),
                    ),
                    const SizedBox(width: 6),
                  ],
                  ChoiceChip(
                    key: const Key('inspection-review-type-all'),
                    label: Text(l10n.inspectionReviewAll),
                    selected: _type == null,
                    onSelected: (_) => setState(() => _type = null),
                  ),
                  for (final entry in review.byType) ...<Widget>[
                    const SizedBox(width: 6),
                    ChoiceChip(
                      key: Key('inspection-review-type-${entry.key.name}'),
                      avatar: OptionBadge(entry.key.visual, size: 22),
                      label: Text('${entry.value}'),
                      tooltip: entry.key.localizedLabel(l10n),
                      selected: _type == entry.key,
                      onSelected: (_) => setState(() => _type = entry.key),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 4),
            for (final issue in shown)
              _IssueRow(
                key: Key('inspection-review-issue-${issue.issueId}'),
                issue: issue,
                decision: _decisions[issue.issueId],
                editable: widget.canApprove && !_approved,
                links: widget.links,
                takenTypes: _takenTypes(review, issue),
                onDismiss: (dismiss) => _decide(issue, dismiss: dismiss),
                onSeverity: (severity) => _decide(issue, severity: severity),
                onType: (type) => _decide(issue, type: type),
              ),
          ],
          if (notSeen.isNotEmpty) ...<Widget>[
            const Divider(height: 24),
            Text(l10n.inspectionReviewNotSeenTitle(notSeen.length),
                style: theme.textTheme.titleSmall),
            for (final issue in notSeen)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: OptionLabel(
                  issue.type.visual,
                  '${issue.tree.treeCode} · '
                  '${issue.type.localizedLabel(l10n)}',
                  size: 24,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _approval(InspectionReview review) {
    final l10n = context.l10n;
    final trees = review.treesByGroup(_decisions);
    final date = MaterialLocalizations.of(context).formatMediumDate(_date);
    return WahatCard(
      key: const Key('inspection-review-approval'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.inspectionReviewNextTitle,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          if (trees[ApprovalGroup.water]! > 0)
            _GroupLine(
              key: const Key('inspection-review-group-water'),
              visual: TaskType.irrigation.visual,
              text: l10n.inspectionReviewWaterLine(trees[ApprovalGroup.water]!),
            ),
          if (trees[ApprovalGroup.weeds]! > 0)
            _GroupLine(
              key: const Key('inspection-review-group-weeds'),
              visual: TaskType.harmfulWeedControl.visual,
              text: l10n.inspectionReviewWeedLine(trees[ApprovalGroup.weeds]!),
            ),
          if (trees[ApprovalGroup.health]! > 0)
            _GroupLine(
              key: const Key('inspection-review-group-health'),
              visual: TreeHealthStatus.diseased.visual,
              text:
                  l10n.inspectionReviewHealthLine(trees[ApprovalGroup.health]!),
            ),
          if (trees[ApprovalGroup.water]! + trees[ApprovalGroup.weeds]! > 0)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('inspection-review-date'),
                onPressed: _busy ? null : _pickDate,
                icon: const Icon(Icons.event_outlined),
                label: Text(l10n.inspectionReviewDate(date)),
              ),
            ),
          const SizedBox(height: 6),
          FilledButton.icon(
            key: const Key('inspection-review-approve'),
            onPressed: _busy ? null : _approve,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.verified),
            label: Text(l10n.inspectionReviewApprove),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 18, color: AppColors.muted),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
      );
}

class _Count extends StatelessWidget {
  const _Count({
    required this.visual,
    required this.count,
    required this.label,
  });

  final OptionVisual visual;
  final int count;
  final String label;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            OptionBadge(visual, size: 24),
            const SizedBox(width: 4),
            Text('$count', style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );
}

class _GroupLine extends StatelessWidget {
  const _GroupLine({required this.visual, required this.text, super.key});

  final OptionVisual visual;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            OptionBadge(visual, size: 28),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      );
}

/// One issue: photo, tree, type, severity, new or still there, the note,
/// and the engineer's controls: the type (tap it), severity, wrong.
class _IssueRow extends StatelessWidget {
  const _IssueRow({
    required this.issue,
    required this.decision,
    required this.editable,
    required this.takenTypes,
    required this.onDismiss,
    required this.onSeverity,
    required this.onType,
    this.links,
    super.key,
  });

  final InspectionReviewIssue issue;
  final InspectionIssueDecision? decision;
  final bool editable;
  final PhotoLinkProvider? links;

  /// Types another issue on this tree has; not offered.
  final Set<TreeIssueType> takenTypes;
  final ValueChanged<bool> onDismiss;
  final ValueChanged<IssueSeverity> onSeverity;
  final ValueChanged<TreeIssueType> onType;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final dismissed = decision?.dismiss ?? false;
    final severity = decision?.severity ?? issue.severity;
    final type = decision?.type ?? issue.type;
    final typeLabel = OptionLabel(
      type.visual,
      type.localizedLabel(l10n),
      size: 22,
    );
    // Retired types stay offered while reported, so a change can be undone.
    final types = <TreeIssueType>[
      ...TreeIssueType.reportable,
      if (!TreeIssueType.reportable.contains(issue.type)) issue.type,
    ];
    final isNew = issue.outcome == InspectionStationObservationOutcome.detected;
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        StoredPhoto(
          path: issue.photoPath,
          size: 64,
          links: links,
          semanticLabel: issue.tree.treeCode,
          fallback: SizedBox.square(
            dimension: 64,
            child: Center(child: OptionBadge(issue.type.visual, size: 40)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                issue.tree.treeCode,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  decoration: dismissed ? TextDecoration.lineThrough : null,
                ),
              ),
              const SizedBox(height: 2),
              if (editable)
                PopupMenuButton<TreeIssueType>(
                  key: Key('inspection-review-issue-type-${issue.issueId}'),
                  tooltip: l10n.inspectionReviewChangeType,
                  enabled: !dismissed,
                  initialValue: type,
                  onSelected: onType,
                  itemBuilder: (_) => <PopupMenuEntry<TreeIssueType>>[
                    for (final option in types)
                      PopupMenuItem<TreeIssueType>(
                        key: Key('inspection-review-issue-type-option-'
                            '${option.name}'),
                        value: option,
                        enabled: !takenTypes.contains(option),
                        child: OptionLabel(
                          option.visual,
                          option.localizedLabel(l10n),
                          size: 22,
                        ),
                      ),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Flexible(child: typeLabel),
                      const Icon(Icons.arrow_drop_down, color: AppColors.muted),
                    ],
                  ),
                )
              else
                typeLabel,
              if (type != issue.type)
                Text(
                  l10n.inspectionReviewWas(issue.type.localizedLabel(l10n)),
                  key: Key('inspection-review-issue-type-was-${issue.issueId}'),
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.muted),
                ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  OptionLabel(
                    severity.visual,
                    severity.localizedLabel(l10n),
                    size: 20,
                  ),
                  Text(
                    isNew
                        ? l10n.inspectionReviewNew
                        : l10n.inspectionReviewStill,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isNew ? AppColors.issue : AppColors.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              if (issue.notes case final notes?) ...<Widget>[
                const SizedBox(height: 4),
                Text('"$notes"', style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (editable)
          Column(
            children: <Widget>[
              PopupMenuButton<IssueSeverity>(
                key: Key('inspection-review-severity-${issue.issueId}'),
                tooltip: l10n.inspectionReviewChangeSeverity,
                enabled: !dismissed,
                icon: const Icon(Icons.tune),
                initialValue: severity,
                onSelected: onSeverity,
                itemBuilder: (_) => <PopupMenuEntry<IssueSeverity>>[
                  for (final option in IssueSeverity.values)
                    PopupMenuItem<IssueSeverity>(
                      key: Key('inspection-review-severity-option-'
                          '${option.name}'),
                      value: option,
                      child: OptionLabel(
                        option.visual,
                        option.localizedLabel(l10n),
                        size: 22,
                      ),
                    ),
                ],
              ),
              Tooltip(
                message: dismissed
                    ? l10n.inspectionReviewKeep
                    : l10n.inspectionReviewWrongHint,
                child: TextButton.icon(
                  key: Key('inspection-review-wrong-${issue.issueId}'),
                  onPressed: () => onDismiss(!dismissed),
                  style: TextButton.styleFrom(
                    foregroundColor:
                        dismissed ? AppColors.green : AppColors.issue,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: Icon(dismissed ? Icons.undo : Icons.close, size: 18),
                  label: Text(
                    dismissed
                        ? l10n.inspectionReviewKeep
                        : l10n.inspectionReviewWrong,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Opacity(opacity: dismissed ? 0.45 : 1, child: content),
    );
  }
}
