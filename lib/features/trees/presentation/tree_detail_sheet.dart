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
    this.onSetGrade,
    this.loadOffshoots,
    this.onSaveOffshoots,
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

  /// Grades the tree (owner and engineers); null shows the grade only.
  final Future<void> Function(TreeGrade grade)? onSetGrade;

  /// The owner's offshoot count; both null hide it (owner only).
  final Future<TreeOffshootCount?> Function()? loadOffshoots;
  final Future<void> Function(int count)? onSaveOffshoots;

  @override
  State<TreeDetailSheet> createState() => _TreeDetailSheetState();
}

class _TreeDetailSheetState extends State<TreeDetailSheet> {
  Future<List<TreeIssueOccurrence>>? _history;
  late final Future<List<TreePhoto>>? _photos = widget.loadPhotos?.call();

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
              TreeDetailContent(tree: widget.tree),
              const SizedBox(height: 16),
              _GradeSection(tree: widget.tree, onSetGrade: widget.onSetGrade),
              if (widget.loadOffshoots != null &&
                  widget.onSaveOffshoots != null) ...<Widget>[
                const SizedBox(height: 16),
                _OffshootsSection(
                  load: widget.loadOffshoots!,
                  onSave: widget.onSaveOffshoots!,
                ),
              ],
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

/// The tree's grade, and for the owner and engineers five tiles to set it.
class _GradeSection extends StatefulWidget {
  const _GradeSection({required this.tree, required this.onSetGrade});

  final TreeIdentity tree;
  final Future<void> Function(TreeGrade grade)? onSetGrade;

  @override
  State<_GradeSection> createState() => _GradeSectionState();
}

class _GradeSectionState extends State<_GradeSection> {
  late TreeGrade? _grade = widget.tree.grade;
  late DateTime? _setAt = widget.tree.gradeSetAt;
  bool _saving = false;

  Future<void> _choose(TreeGrade grade) async {
    final onSetGrade = widget.onSetGrade;
    if (onSetGrade == null || _saving || grade == _grade) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.l10n;
    setState(() => _saving = true);
    try {
      await onSetGrade(grade);
      if (!mounted) return;
      setState(() {
        _grade = grade;
        _setAt = DateTime.now();
      });
      messenger?.showSnackBar(SnackBar(content: Text(l10n.treeGradeSaved)));
    } catch (error) {
      messenger?.showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final grade = _grade;
    final setAt = _setAt;
    return Column(
      key: const Key('tree-grade'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(l10n.treeGrade, style: theme.textTheme.titleMedium),
            const SizedBox(width: 10),
            Flexible(
              child: grade == null
                  ? Text(
                      l10n.treeGradeNone,
                      key: const Key('tree-grade-value'),
                      style: const TextStyle(color: AppColors.muted),
                    )
                  : OptionLabel(
                      grade.visual,
                      grade.localizedLabel(l10n),
                      key: const Key('tree-grade-value'),
                      size: 26,
                      maxLines: 1,
                    ),
            ),
          ],
        ),
        if (grade != null && setAt != null)
          Text(
            l10n.treeGradeSetOn(
              MaterialLocalizations.of(context)
                  .formatShortDate(setAt.toLocal()),
            ),
            style: theme.textTheme.bodySmall,
          ),
        if (widget.onSetGrade != null) ...<Widget>[
          const SizedBox(height: 8),
          TreeGradePicker(
            selected: grade,
            onChanged: _saving ? null : _choose,
          ),
        ],
      ],
    );
  }
}

/// Five grade chips, very weak to excellent; used on the tree sheet and in
/// the inspection.
class TreeGradePicker extends StatelessWidget {
  const TreeGradePicker({
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final TreeGrade? selected;
  final ValueChanged<TreeGrade>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        for (final grade in TreeGrade.values)
          ChoiceChip(
            key: Key('tree-grade-${grade.name}'),
            selected: grade == selected,
            showCheckmark: false,
            avatar: Icon(
              grade.visual.icon,
              size: 18,
              color: grade == selected ? Colors.white : grade.visual.color,
            ),
            selectedColor: grade.visual.color,
            labelStyle: TextStyle(
              color: grade == selected ? Colors.white : AppColors.ink,
              fontWeight: FontWeight.w600,
            ),
            label: Text(grade.localizedLabel(l10n)),
            onSelected: onChanged == null ? null : (_) => onChanged!(grade),
          ),
      ],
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

/// The owner's offshoot count: the last one, and − / + to record a new one.
class _OffshootsSection extends StatefulWidget {
  const _OffshootsSection({required this.load, required this.onSave});

  final Future<TreeOffshootCount?> Function() load;
  final Future<void> Function(int count) onSave;

  @override
  State<_OffshootsSection> createState() => _OffshootsSectionState();
}

class _OffshootsSectionState extends State<_OffshootsSection> {
  static const _max = 50;
  late final Future<TreeOffshootCount?> _last = widget.load().then((last) {
    if (mounted && last != null && !_edited) {
      setState(() => _count.text = '${last.count}');
    }
    return last;
  });
  final _count = TextEditingController(text: '0');
  bool _edited = false;
  bool _saving = false;
  TreeOffshootCount? _saved;

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  int get _value => (int.tryParse(_count.text.trim()) ?? 0).clamp(0, _max);

  void _step(int delta) => setState(() {
        _edited = true;
        _count.text = '${(_value + delta).clamp(0, _max)}';
      });

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.l10n;
    final value = _value;
    setState(() => _saving = true);
    try {
      await widget.onSave(value);
      if (!mounted) return;
      setState(() {
        _saved = TreeOffshootCount(count: value, countedAt: DateTime.now());
        _edited = false;
      });
      messenger?.showSnackBar(
        SnackBar(content: Text(l10n.treeOffshootsSaved)),
      );
    } catch (error) {
      messenger?.showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final material = MaterialLocalizations.of(context);
    return Column(
      key: const Key('tree-offshoots'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(l10n.treeOffshoots, style: theme.textTheme.titleMedium),
            const SizedBox(width: 8),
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
        FutureBuilder<TreeOffshootCount?>(
          future: _last,
          builder: (context, snapshot) {
            final last = _saved ?? snapshot.data;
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
              text,
              key: const Key('tree-offshoots-last'),
              style: theme.textTheme.bodySmall,
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            IconButton.outlined(
              key: const Key('tree-offshoots-minus'),
              tooltip: l10n.treeOffshootsDecrease,
              onPressed: _value > 0 ? () => _step(-1) : null,
              icon: const Icon(Icons.remove),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 64,
              child: TextField(
                key: const Key('tree-offshoots-count'),
                controller: _count,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() => _edited = true),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.outlined(
              key: const Key('tree-offshoots-plus'),
              tooltip: l10n.treeOffshootsIncrease,
              onPressed: _value < _max ? () => _step(1) : null,
              icon: const Icon(Icons.add),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonal(
                key: const Key('tree-offshoots-save'),
                onPressed: _saving ? null : _save,
                child: Text(
                  l10n.treeOffshootsSave,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ],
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
  const TreeDetailContent({required this.tree, super.key});

  final TreeIdentity tree;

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
              value: TreeHealthStatus.fromJson(tree.healthStatus)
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
