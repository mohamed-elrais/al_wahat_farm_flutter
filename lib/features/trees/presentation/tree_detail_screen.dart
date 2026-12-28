import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/paper_background.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/farm/presentation/farm_hierarchy_gate.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/issue_workspace.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/issue_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/tree_identity.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_detail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class TreeDetailScreen extends StatelessWidget {
  const TreeDetailScreen({required this.treeId, super.key});

  final String treeId;

  @override
  Widget build(BuildContext context) {
    final snapshot = FarmHierarchyScope.maybeOf(context);
    final hierarchy = snapshot?.hierarchy;
    final tree = hierarchy == null
        ? null
        : TreeIdentity.fromHierarchy(hierarchy, treeId);
    if (tree == null) return const _TreeUnavailableScreen();

    final role =
        OperationalContextScope.maybeOf(context)?.selectedMembership.role;
    final canManageTasks = role?.canManageTasks ?? false;
    final canReport = role?.canReportIssues ?? true;
    return PaperBackground(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: WahatBackButton(
              key: const Key('tree-detail-back'),
              tooltip: context.l10n.commonBack,
              onPressed: context.pop,
            ),
          ),
          WahatCard(child: TreeDetailContent(tree: tree)),
          if (IssueWorkspaceScope.maybeOf(context)
              case final issues?) ...<Widget>[
            const SizedBox(height: 12),
            WahatCard(
              child: _PastIssues(
                load: () => issues.listTreeHistory(tree.id),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (canManageTasks)
            FilledButton.icon(
              key: const Key('tree-detail-attach-task'),
              onPressed: () => context.go('/tasks/create?treeId=${tree.id}'),
              icon: const Icon(Icons.assignment_add),
              label: Text(context.l10n.attachTask),
            ),
          if (canReport)
            OutlinedButton.icon(
              key: const Key('tree-detail-report-issue'),
              onPressed: () => context.push(
                '/map/tree/${tree.id}/report-issue',
              ),
              icon: const Icon(Icons.report_outlined),
              label: Text(context.l10n.reportAnIssue),
            ),
        ],
      ),
    );
  }
}

/// The tree's resolved and dismissed issues, like the map's tree sheet
/// shows, so a scanned tree shows its past problems too.
class _PastIssues extends StatefulWidget {
  const _PastIssues({required this.load});

  final Future<List<TreeIssueOccurrence>> Function() load;

  @override
  State<_PastIssues> createState() => _PastIssuesState();
}

class _PastIssuesState extends State<_PastIssues> {
  late Future<List<TreeIssueOccurrence>> _history = widget.load();

  @override
  Widget build(BuildContext context) => TreeIssueHistory(
        key: const Key('tree-detail-issue-history'),
        history: _history,
        onOpenIssue: (issueId) => context.go('/issues/$issueId'),
        onRetry: () => setState(() => _history = widget.load()),
      );
}

class _TreeUnavailableScreen extends StatelessWidget {
  const _TreeUnavailableScreen();

  @override
  Widget build(BuildContext context) => PaperBackground(
        child: Center(
          child: WahatCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.qr_code_2, size: 42),
                const SizedBox(height: 12),
                Text(
                  context.l10n.treeUnavailableTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.treeUnavailableMessage,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: context.pop,
                  child: Text(context.l10n.goBack),
                ),
              ],
            ),
          ),
        ),
      );
}
