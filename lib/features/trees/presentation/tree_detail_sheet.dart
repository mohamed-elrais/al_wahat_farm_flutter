import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/l10n/domain_labels.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/issue_workspace.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/tree_identity.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/tree_photo.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_photos_screen.dart';
import 'package:flutter/material.dart';

class TreeDetailSheet extends StatefulWidget {
  const TreeDetailSheet({
    required this.tree,
    required this.onReportIssue,
    this.activeIssues = const <TreeIssueSummary>[],
    this.loadHistory,
    this.onOpenIssue,
    this.onAttachTask,
    this.loadPhotos,
    this.loadOffshoots,
    this.onEdit,
    super.key,
  });

  final TreeIdentity tree;
  final List<TreeIssueSummary> activeIssues;
  final Future<List<TreeIssueOccurrence>> Function()? loadHistory;
  final ValueChanged<String>? onOpenIssue;
  final VoidCallback? onAttachTask;
  final VoidCallback? onReportIssue;

  /// Every photo of the tree; null hides the Photos button.
  final Future<List<TreePhoto>> Function()? loadPhotos;

  /// The owner's last offshoot count; null hides offshoots, here and in the
  /// Edit form (owner only).
  final Future<TreeOffshootCount?> Function()? loadOffshoots;

  /// Saves the Edit form (owner and engineers); null hides the Edit button.
  final Future<void> Function(TreeEdit edit)? onEdit;

  @override
  State<TreeDetailSheet> createState() => _TreeDetailSheetState();
}

class _TreeDetailSheetState extends State<TreeDetailSheet> {
  Future<List<TreeIssueOccurrence>>? _history;
  late final Future<List<TreePhoto>>? _photos = widget.loadPhotos?.call();

  /// What the sheet shows, updated at once after an edit is saved.
  late TreeHealthStatus _health =
      TreeHealthStatus.fromJson(widget.tree.healthStatus);
  late TreeGrade? _grade = widget.tree.grade;
  late DateTime? _gradeSetAt = widget.tree.gradeSetAt;
  late Future<TreeOffshootCount?>? _offshoots = widget.loadOffshoots?.call();

  Future<void> _openEdit() async {
    final onEdit = widget.onEdit;
    if (onEdit == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.l10n;
    final saved = await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<TreeEdit>(
        fullscreenDialog: true,
        builder: (_) => TreeEditScreen(
          treeCode: widget.tree.code,
          health: _health,
          grade: _grade,
          lastOffshoots: _offshoots,
          // Like the database: open issues of a type that sets health.
          openHealthIssues: widget.activeIssues
              .where((issue) =>
                  issue.status == TreeIssueStatus.open &&
                  issue.type.setsTreeHealth)
              .length,
          onSave: onEdit,
        ),
      ),
    );
    if (saved == null || !mounted) return;
    final now = DateTime.now();
    setState(() {
      if (saved.health case final health?) _health = health;
      if (saved.grade case final grade?) {
        _grade = grade;
        _gradeSetAt = now;
      }
      if (saved.offshoots case final count?) {
        _offshoots = Future<TreeOffshootCount?>.value(
          TreeOffshootCount(count: count, countedAt: now),
        );
      }
    });
    messenger?.showSnackBar(SnackBar(content: Text(l10n.treeEditSaved)));
  }

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  void _openPhotos() {
    final load = widget.loadPhotos;
    if (load == null) return;
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => TreePhotosScreen(
          treeCode: widget.tree.code,
          load: load,
          initial: _photos,
        ),
      ),
    );
  }

  void _loadHistory() {
    _history = widget.loadHistory?.call();
  }

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
        initialChildSize: 0.64,
        minChildSize: 0.3,
        maxChildSize: 0.88,
        expand: false,
        builder: (_, controller) => DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
            children: <Widget>[
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              TreeDetailContent(tree: widget.tree, health: _health),
              const SizedBox(height: 16),
              _TreeRecordSection(
                grade: _grade,
                gradeSetAt: _gradeSetAt,
                offshoots: _offshoots,
                onEdit: widget.onEdit == null ? null : _openEdit,
              ),
              if (widget.activeIssues.isNotEmpty) ...<Widget>[
                const SizedBox(height: 18),
                _ActiveIssues(
                  issues: widget.activeIssues,
                  onOpenIssue: widget.onOpenIssue,
                ),
              ],
              if (_history != null) ...<Widget>[
                const SizedBox(height: 18),
                _TreeIssueHistory(
                  history: _history!,
                  onOpenIssue: widget.onOpenIssue,
                  onRetry: () => setState(_loadHistory),
                ),
              ],
              const SizedBox(height: 16),
              if (widget.onAttachTask != null)
                FilledButton.icon(
                  key: const Key('tree-attach-task'),
                  onPressed: widget.onAttachTask,
                  icon: const Icon(Icons.assignment_add),
                  label: Text(context.l10n.attachTask),
                ),
              if (widget.onReportIssue != null)
                OutlinedButton.icon(
                  key: const Key('tree-report-issue'),
                  onPressed: widget.onReportIssue,
                  icon: const Icon(Icons.report_outlined),
                  label: Text(context.l10n.reportAnIssue),
                )
              else
                const _UnavailableTreeMessage(),
              if (_photos != null) ...<Widget>[
                const SizedBox(height: 8),
                FutureBuilder<List<TreePhoto>>(
                  future: _photos,
                  builder: (context, snapshot) {
                    final loading =
                        snapshot.connectionState != ConnectionState.done;
                    final count = snapshot.data?.length;
                    // Offline the count is unknown; the gallery explains.
                    return OutlinedButton.icon(
                      key: const Key('tree-photos'),
                      onPressed: count == 0 ? null : _openPhotos,
                      icon: loading
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.photo_library_outlined),
                      label: Text(
                        count == null
                            ? context.l10n.treePhotos
                            : context.l10n.treePhotosButton(count),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      );
}

/// The tree's grade and, for the owner, its last offshoot count, with the
/// Edit button for the owner and engineers. Display only: changes go
/// through the Edit form (TREE_EDIT_PLAN.md).
class _TreeRecordSection extends StatelessWidget {
  const _TreeRecordSection({
    required this.grade,
    required this.gradeSetAt,
    required this.offshoots,
    required this.onEdit,
  });

  final TreeGrade? grade;
  final DateTime? gradeSetAt;
  final Future<TreeOffshootCount?>? offshoots;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final material = MaterialLocalizations.of(context);
    final grade = this.grade;
    final setAt = gradeSetAt;
    final offshoots = this.offshoots;
    return Column(
      key: const Key('tree-grade'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(l10n.treeGrade, style: theme.textTheme.titleMedium),
            const SizedBox(width: 10),
            Expanded(
              child: grade == null
                  ? Text(
                      l10n.treeGradeNone,
                      key: const Key('tree-grade-value'),
                      style: const TextStyle(color: AppColors.muted),
                    )
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OptionLabel(
                        grade.visual,
                        grade.localizedLabel(l10n),
                        key: const Key('tree-grade-value'),
                        size: 26,
                        maxLines: 1,
                      ),
                    ),
            ),
            if (onEdit != null)
              OutlinedButton.icon(
                key: const Key('tree-edit'),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(l10n.treeEdit),
              ),
          ],
        ),
        if (grade != null && setAt != null)
          Text(
            l10n.treeGradeSetOn(material.formatShortDate(setAt.toLocal())),
            style: theme.textTheme.bodySmall,
          ),
        if (offshoots != null) ...<Widget>[
          const SizedBox(height: 12),
          Row(
            key: const Key('tree-offshoots'),
            children: <Widget>[
              Text(l10n.treeOffshoots, style: theme.textTheme.titleMedium),
              const SizedBox(width: 6),
              const Icon(Icons.lock_outline, size: 16, color: AppColors.muted),
              const SizedBox(width: 10),
              Expanded(
                child: _OffshootsText(
                  offshoots,
                  key: const Key('tree-offshoots-last'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The owner's last offshoot count as a line of text.
class _OffshootsText extends StatelessWidget {
  const _OffshootsText(this.offshoots, {this.format, super.key});

  final Future<TreeOffshootCount?> offshoots;
  final String Function(String text)? format;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final material = MaterialLocalizations.of(context);
    return FutureBuilder<TreeOffshootCount?>(
      future: offshoots,
      builder: (context, snapshot) {
        final last = snapshot.data;
        final String text;
        if (last != null) {
          text = l10n.treeOffshootsLast(
            last.count,
            material.formatShortDate(last.countedAt.toLocal()),
          );
        } else if (snapshot.hasError) {
          text = l10n.treeOffshootsLoadFailed;
        } else if (snapshot.connectionState != ConnectionState.done) {
          text = '…';
        } else {
          text = l10n.treeOffshootsNone;
        }
        return Text(
          format?.call(text) ?? text,
          style: Theme.of(context).textTheme.bodyMedium,
        );
      },
    );
  }
}

/// The five grades as palm pictures with their names under them, very weak
/// to excellent, in one row (PALM_ICONS_PLAN.md); used on the Edit form and
/// in the inspection. Once one is picked the others fade.
class TreeGradePicker extends StatelessWidget {
  const TreeGradePicker({
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final TreeGrade? selected;
  final ValueChanged<TreeGrade>? onChanged;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final grade in TreeGrade.values)
            Expanded(
              child: TreeGradeOption(
                key: Key('tree-grade-${grade.name}'),
                grade: grade,
                selected: grade == selected,
                faded: selected != null && grade != selected,
                onTap: onChanged == null ? null : () => onChanged!(grade),
              ),
            ),
        ],
      );
}

/// One grade in [TreeGradePicker]: its palm, a ring and ✓ when chosen, and
/// its name.
class TreeGradeOption extends StatelessWidget {
  const TreeGradeOption({
    required this.grade,
    required this.selected,
    required this.onTap,
    this.faded = false,
    super.key,
  });

  static const badgeSize = 54.0;

  final TreeGrade grade;
  final bool selected;
  final bool faded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = grade.localizedLabel(context.l10n);
    final color = grade.visual.color;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              SizedBox.square(
                dimension: badgeSize + 10,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: <Widget>[
                    if (selected)
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: color, width: 3),
                        ),
                      ),
                    Opacity(
                      opacity: faded ? 0.4 : 1,
                      child: OptionBadge(grade.visual, size: badgeSize),
                    ),
                    if (selected)
                      PositionedDirectional(
                        top: 0,
                        end: 0,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(
                            Icons.check,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.15,
                  color: faded ? AppColors.muted : AppColors.ink,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// − / + for a count of new offshoots, 0 to [max]; null is "not counted",
/// shown as a dash, so skipping costs no tap. From null, − gives 0 and +
/// gives 1; the clear button goes back to null. Used in the inspection and
/// the tree's Edit form.
class OffshootStepper extends StatelessWidget {
  const OffshootStepper({
    required this.value,
    required this.onChanged,
    super.key,
  });

  static const max = 50;

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = this.value;
    return Row(
      children: <Widget>[
        IconButton.outlined(
          key: const Key('tree-offshoots-minus'),
          tooltip: l10n.treeOffshootsDecrease,
          iconSize: 26,
          constraints: const BoxConstraints.tightFor(width: 52, height: 52),
          onPressed: value == null || value > 0
              ? () => onChanged(value == null ? 0 : value - 1)
              : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 64,
          child: Text(
            value?.toString() ?? '—',
            key: const Key('tree-offshoots-count'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        IconButton.outlined(
          key: const Key('tree-offshoots-plus'),
          tooltip: l10n.treeOffshootsIncrease,
          iconSize: 26,
          constraints: const BoxConstraints.tightFor(width: 52, height: 52),
          onPressed: value == null || value < max
              ? () => onChanged(value == null ? 1 : value + 1)
              : null,
          icon: const Icon(Icons.add),
        ),
        if (value != null) ...<Widget>[
          const SizedBox(width: 6),
          IconButton(
            key: const Key('tree-offshoots-clear'),
            tooltip: l10n.treeOffshootsClear,
            onPressed: () => onChanged(null),
            icon: const Icon(Icons.close),
          ),
        ],
      ],
    );
  }
}

/// What the Edit form changed; null fields were left as they were.
class TreeEdit {
  const TreeEdit({this.health, this.grade, this.offshoots});

  final TreeHealthStatus? health;
  final TreeGrade? grade;

  /// A new offshoot count (owner only).
  final int? offshoots;
}

/// The tree's Edit form: health, grade and, for the owner, a new offshoot
/// count, saved together (TREE_EDIT_PLAN.md). Pops with the [TreeEdit] once
/// [onSave] has queued it.
class TreeEditScreen extends StatefulWidget {
  const TreeEditScreen({
    required this.treeCode,
    required this.health,
    required this.grade,
    required this.onSave,
    this.lastOffshoots,
    this.openHealthIssues = 0,
    super.key,
  });

  /// Every status, healthy first and inactive last.
  static const healthChoices = <TreeHealthStatus>[
    TreeHealthStatus.healthy,
    TreeHealthStatus.needsMonitoring,
    TreeHealthStatus.needsEngineerReview,
    TreeHealthStatus.weevilInfested,
    TreeHealthStatus.diseased,
    TreeHealthStatus.damaged,
    TreeHealthStatus.stunted,
    TreeHealthStatus.yellowing,
    TreeHealthStatus.inactive,
  ];

  final String treeCode;
  final TreeHealthStatus health;
  final TreeGrade? grade;
  final Future<void> Function(TreeEdit edit) onSave;

  /// The owner's last count; null hides offshoots (everyone but the owner).
  final Future<TreeOffshootCount?>? lastOffshoots;

  /// Open issues that set the tree's health: changing health then warns
  /// that the next change to them sets it again.
  final int openHealthIssues;

  @override
  State<TreeEditScreen> createState() => _TreeEditScreenState();
}

class _TreeEditScreenState extends State<TreeEditScreen> {
  late TreeHealthStatus _health = widget.health;
  late TreeGrade? _grade = widget.grade;
  int? _offshoots;
  bool _saving = false;

  TreeEdit get _edit => TreeEdit(
        health: _health == widget.health ? null : _health,
        grade: _grade == widget.grade ? null : _grade,
        offshoots: _offshoots,
      );

  bool get _changed {
    final edit = _edit;
    return edit.health != null || edit.grade != null || edit.offshoots != null;
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.l10n;
    final edit = _edit;
    setState(() => _saving = true);
    try {
      await widget.onSave(edit);
      if (mounted) navigator.pop(edit);
    } catch (error) {
      messenger?.showSnackBar(
        SnackBar(content: Text(l10n.treeEditFailed('$error'))),
      );
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final lastOffshoots = widget.lastOffshoots;
    return Scaffold(
      backgroundColor: AppColors.card,
      appBar: AppBar(title: Text(l10n.treeEditTitle(widget.treeCode))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: <Widget>[
          Text(l10n.treeDetailHealth, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l10n.treeEditHealthNote, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          OptionTileGrid(
            children: <Widget>[
              for (final health in TreeEditScreen.healthChoices)
                OptionTile(
                  key: Key('tree-edit-health-${health.name}'),
                  visual: health.visual,
                  label: health.localizedLabel(l10n),
                  selected: health == _health,
                  // The tree's status before this edit.
                  marker: health == widget.health ? Icons.history : null,
                  onTap: () => setState(() => _health = health),
                ),
            ],
          ),
          if (widget.openHealthIssues > 0 && _health != widget.health)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: DecoratedBox(
                key: const Key('tree-edit-health-warning'),
                decoration: BoxDecoration(
                  color: AppColors.issue.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.issue.withOpacity(0.4)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Icon(Icons.warning_amber_rounded,
                          color: AppColors.issue),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(l10n.treeEditHealthIssuesWarning(
                            widget.openHealthIssues)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 22),
          Text(l10n.treeGrade, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          TreeGradePicker(
            selected: _grade,
            onChanged: (grade) => setState(() => _grade = grade),
          ),
          if (lastOffshoots != null) ...<Widget>[
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                Text(l10n.treeOffshoots, style: theme.textTheme.titleMedium),
                const SizedBox(width: 6),
                const Icon(Icons.lock_outline, size: 16, color: AppColors.muted),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    l10n.treeOffshootsOwnerOnly,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            _OffshootsText(
              lastOffshoots,
              key: const Key('tree-edit-offshoots-last'),
              format: l10n.treeEditOffshootsLast,
            ),
            const SizedBox(height: 6),
            OffshootStepper(
              value: _offshoots,
              onChanged: (count) => setState(() => _offshoots = count),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            key: const Key('tree-edit-save'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: _changed && !_saving ? _save : null,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: Text(l10n.commonSave),
          ),
        ),
      ),
    );
  }
}

class _ActiveIssues extends StatelessWidget {
  const _ActiveIssues({required this.issues, required this.onOpenIssue});

  final List<TreeIssueSummary> issues;
  final ValueChanged<String>? onOpenIssue;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: context.l10n.treeActiveIssuesSemantics(issues.length),
        child: Column(
          key: const Key('tree-active-issues'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              context.l10n.treeActiveIssues(issues.length),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final issue in issues) ...<Widget>[
              _IssueOccurrence(
                type: issue.type,
                severity: issue.severity,
                status: issue.status,
                date: issue.reportedAt,
                onTap: issue.canViewDetails && onOpenIssue != null
                    ? () => onOpenIssue!(issue.id)
                    : null,
              ),
              const SizedBox(height: 7),
            ],
          ],
        ),
      );
}

class _TreeIssueHistory extends StatelessWidget {
  const _TreeIssueHistory({
    required this.history,
    required this.onOpenIssue,
    required this.onRetry,
  });

  final Future<List<TreeIssueOccurrence>> history;
  final ValueChanged<String>? onOpenIssue;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
        key: const Key('tree-issue-history'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            context.l10n.treeIssueHistory,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<TreeIssueOccurrence>>(
            future: history,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return OutlinedButton.icon(
                  key: const Key('tree-issue-history-retry'),
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: Text(context.l10n.treeIssueHistoryLoadFailed),
                );
              }
              final occurrences =
                  (snapshot.data ?? const <TreeIssueOccurrence>[])
                      .where((issue) =>
                          issue.status == TreeIssueStatus.resolved ||
                          issue.status == TreeIssueStatus.dismissed)
                      .toList(growable: false);
              if (occurrences.isEmpty) {
                return Text(context.l10n.treeIssueHistoryEmpty);
              }
              return Semantics(
                container: true,
                label:
                    context.l10n.treeIssueHistorySemantics(occurrences.length),
                child: Column(
                  children: <Widget>[
                    for (final issue in occurrences) ...<Widget>[
                      _IssueOccurrence(
                        type: issue.type,
                        severity: issue.severity,
                        status: issue.status,
                        date: issue.reportedAt,
                        closedAt: issue.closedAt,
                        onTap: onOpenIssue == null
                            ? null
                            : () => onOpenIssue!(issue.id),
                      ),
                      const SizedBox(height: 7),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      );
}

class _IssueOccurrence extends StatelessWidget {
  const _IssueOccurrence({
    required this.type,
    required this.severity,
    required this.status,
    required this.date,
    this.closedAt,
    required this.onTap,
  });

  final TreeIssueType type;
  final IssueSeverity severity;
  final TreeIssueStatus status;
  final DateTime date;
  final DateTime? closedAt;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dateLabel = MaterialLocalizations.of(context).formatShortDate(date);
    final closedDateLabel = closedAt == null
        ? null
        : MaterialLocalizations.of(context).formatShortDate(closedAt!);
    final datesLabel = closedDateLabel == null
        ? l10n.treeIssueReportedDate(dateLabel)
        : l10n.treeIssueOccurrenceDates(dateLabel, closedDateLabel);
    final semanticLabel = l10n.treeIssueOccurrenceSemantics(
      type.localizedLabel(l10n),
      severity.localizedLabel(l10n),
      status.localizedLabel(l10n),
      datesLabel,
    );
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: const Color(0xFFF1EADC),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: <Widget>[
                OptionBadge(type.visual, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        type.localizedLabel(l10n),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          BarsLabel(
                            severity.visual,
                            severity.localizedLabel(l10n),
                          ),
                          Text(
                            '· ${status.localizedLabel(l10n)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      Text(
                        datesLabel,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (onTap != null) const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TreeDetailContent extends StatelessWidget {
  const TreeDetailContent({required this.tree, this.health, super.key});

  final TreeIdentity tree;

  /// Health to show instead of the tree's, after an edit.
  final TreeHealthStatus? health;

  @override
  Widget build(BuildContext context) {
    final latitude = tree.latitude;
    final longitude = tree.longitude;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Eyebrow(context.l10n.selectedTree),
        Text(
          tree.code,
          key: const Key('tree-detail-code'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const Divider(height: 24),
        Wrap(
          spacing: 18,
          runSpacing: 12,
          children: <Widget>[
            _Detail(
                label: context.l10n.treeDetailSection, value: tree.sectionCode),
            _Detail(
              label: context.l10n.treeDetailRowTree,
              value: '${tree.rowNumber ?? '—'} / ${tree.treeNumber ?? '—'}',
            ),
            _Detail(
              label: context.l10n.treeDetailHealth,
              value: (health ?? TreeHealthStatus.fromJson(tree.healthStatus))
                  .localizedLabel(context.l10n),
            ),
            _Detail(label: context.l10n.detailType, value: tree.type),
            _Detail(
              label: context.l10n.treeDetailZone,
              value: tree.zoneLabel ?? context.l10n.treeZoneUnassigned,
            ),
          ],
        ),
        if (latitude != null && longitude != null) ...<Widget>[
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFF1EADC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                '${latitude.toStringAsFixed(7)}, ${longitude.toStringAsFixed(7)}',
                key: const Key('tree-detail-coordinates'),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _UnavailableTreeMessage extends StatelessWidget {
  const _UnavailableTreeMessage();

  @override
  Widget build(BuildContext context) => WahatCard(
        child: Text(
          context.l10n.treeUnavailableActions,
          textAlign: TextAlign.center,
        ),
      );
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 110,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label.toUpperCase(),
              style: const TextStyle(
                fontSize: 8,
                letterSpacing: 0.8,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );
}
