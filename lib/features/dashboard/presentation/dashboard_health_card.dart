import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/l10n/domain_labels.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/owner_dashboard.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_today_cards.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/owner_dashboard_screen.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Share of checked trees with a problem from which a section is shown
/// red instead of amber.
const double _highIssueRate = 0.10;

/// "Coverage and health": how much of the farm was looked at recently, and
/// what was found. Coverage comes first so "no issues" is never read as
/// "healthy" for a section nobody checked.
class HealthCard extends StatelessWidget {
  const HealthCard({required this.dashboard, super.key});

  final OwnerDashboard dashboard;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final coverage = dashboard.coverage;
    final issues = dashboard.issues;
    final next = coverage.sectionById(coverage.nextSectionId);
    final rate = coverage.issueRate;
    final section = dashboard.sectionId;
    String issuesRoute(String query) =>
        '/issues?$query${section == null ? '' : '&section=$section'}';
    return WahatCard(
      key: const Key('dashboard-health'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DashboardCardHeader(
            eyebrow: l10n.dashboardHealthEyebrow,
            title: l10n.dashboardHealthTitle,
          ),
          const SizedBox(height: 14),
          Text(
            l10n.dashboardCheckedRecently(
              coverage.checkedRecently,
              coverage.totalTrees,
              coverage.checkDays,
            ),
            key: const Key('dashboard-coverage'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: coverage.share,
              minHeight: 8,
              color: AppColors.green,
              backgroundColor: AppColors.line,
              semanticsLabel: l10n.dashboardHealthTitle,
              semanticsValue: dashboardPercent(coverage.share),
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 520 ? 6 : 3;
              final width =
                  (constraints.maxWidth - 8 * (columns - 1)) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final item in coverage.sections)
                    SizedBox(
                      width: width,
                      child: _SectionTile(
                        section: item,
                        now: dashboard.generatedAt,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            rate == null
                ? l10n.dashboardNothingChecked
                : l10n.dashboardProblemsAmongChecked(
                    dashboardPercent(rate),
                    coverage.treesWithIssues,
                    coverage.everChecked,
                  ),
            key: const Key('dashboard-issue-rate'),
          ),
          if (issues.openTotal > 0) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              l10n.dashboardOpenIssues(issues.openTotal),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final severity in IssueSeverity.values.reversed)
                  if ((issues.bySeverity[severity] ?? 0) > 0)
                    _CountChip(
                      key: Key('dashboard-severity-${severity.name}'),
                      leading: SeverityBars(severity.visual, height: 15),
                      label: severity.localizedLabel(l10n),
                      count: issues.bySeverity[severity]!,
                      onTap: () => context
                          .go(issuesRoute('severity=${severity.name}')),
                    ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final entry in issues.byType)
                  _CountChip(
                    key: Key('dashboard-type-${entry.key.name}'),
                    leading: OptionBadge(entry.key.visual, size: 22),
                    label: entry.key.localizedLabel(l10n),
                    count: entry.value,
                    onTap: () =>
                        context.go(issuesRoute('type=${entry.key.wireValue}')),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const Key('dashboard-plan-inspection'),
              onPressed: () => context.go(next == null
                  ? '/tasks/create-inspection'
                  : '/tasks/create-inspection?sectionId=${next.sectionId}'),
              icon: const Icon(Icons.route_outlined),
              label: Text(next == null
                  ? l10n.inspectionCreateTitle
                  : l10n.dashboardPlanInspection(next.code)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTile extends StatelessWidget {
  const _SectionTile({required this.section, required this.now});

  final SectionCoverage section;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rate = section.issueRate;
    final Color border;
    if (section.notChecked) {
      border = AppColors.muted;
    } else if (rate == null || rate == 0) {
      border = AppColors.line;
    } else if (rate >= _highIssueRate) {
      border = OptionColors.problem;
    } else {
      border = OptionColors.paused;
    }
    return Material(
      color: Color.lerp(AppColors.card, AppColors.softGreen, section.share),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: border,
          width: section.notChecked || (rate ?? 0) > 0 ? 2 : 1,
        ),
      ),
      child: InkWell(
        key: Key('dashboard-section-${section.code}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.go('/map?focus=section:${section.sectionId}'),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    section.code,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  if (section.treesWithIssues > 0)
                    Text(
                      '${section.treesWithIssues}',
                      style: TextStyle(
                        color: border,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                section.notChecked
                    ? l10n.dashboardNotChecked
                    : dashboardPercent(section.share),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: section.notChecked ? AppColors.issue : AppColors.ink,
                ),
              ),
              Text(
                section.lastCheckedAt == null
                    ? l10n.dashboardNeverChecked
                    : dashboardRelativeDay(
                        context, section.lastCheckedAt, now),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.leading,
    required this.label,
    required this.count,
    required this.onTap,
    super.key,
  });

  final Widget leading;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(99),
          side: const BorderSide(color: AppColors.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                leading,
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      );
}
