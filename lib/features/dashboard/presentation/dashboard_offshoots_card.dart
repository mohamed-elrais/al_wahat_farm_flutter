import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_today_cards.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/owner_dashboard_screen.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/offshoot_summary.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/offshoot_controller.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The owner's offshoots (OFFSHOOTS_DASHBOARD_PLAN.md): how many are
/// counted, on how many of the trees, and per section. Only the owner has
/// an [OffshootController], so only the owner sees this card.
class OffshootsCard extends StatelessWidget {
  const OffshootsCard({
    required this.controller,
    required this.hierarchy,
    required this.sectionId,
    required this.now,
    super.key,
  });

  final OffshootController controller;
  final FarmHierarchy hierarchy;

  /// The dashboard's chosen section; null for the whole farm.
  final String? sectionId;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final summary = OffshootSummary.of(
      controller.counts,
      hierarchy,
      sectionId: sectionId,
    );
    final average = summary.average;
    return WahatCard(
      key: const Key('dashboard-offshoots'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DashboardCardHeader(
            eyebrow: l10n.dashboardOffshootsEyebrow,
            title: l10n.dashboardOffshootsTitle,
          ),
          const SizedBox(height: 14),
          if (!controller.hasLoaded)
            const Center(child: CircularProgressIndicator())
          else if (summary.treesCounted == 0)
            Text(
              l10n.dashboardOffshootsNone,
              key: const Key('dashboard-offshoots-none'),
            )
          else ...<Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(
                  '${summary.offshoots}',
                  key: const Key('dashboard-offshoots-total'),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: AppColors.green,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    l10n.dashboardOffshootsUnit(summary.offshoots),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.dashboardOffshootsCounted(
                summary.treesCounted,
                summary.trees,
              ),
              key: const Key('dashboard-offshoots-counted'),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: summary.share,
                minHeight: 8,
                color: AppColors.green,
                backgroundColor: AppColors.line,
                semanticsLabel: l10n.dashboardOffshootsTitle,
                semanticsValue: dashboardPercent(summary.share),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.dashboardOffshootsAverage(
                average!.toStringAsFixed(1),
                dashboardRelativeDay(context, summary.lastCountedAt, now),
              ),
              key: const Key('dashboard-offshoots-average'),
              style: theme.textTheme.bodySmall,
            ),
          ],
          // One section chosen: the numbers above are that section.
          if (controller.hasLoaded &&
              sectionId == null &&
              summary.treesCounted > 0) ...<Widget>[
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
                    for (final section in summary.sections)
                      SizedBox(
                        width: width,
                        child: _SectionTile(section: section),
                      ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// A section's offshoots and how many of its trees were counted; opens the
/// section on the map coloured by offshoots.
class _SectionTile extends StatelessWidget {
  const _SectionTile({required this.section});

  final SectionOffshoots section;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final counted = section.treesCounted > 0;
    return Material(
      color: Color.lerp(AppColors.card, AppColors.softGreen, section.share),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        key: Key('dashboard-offshoots-section-${section.code}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.go(
          '/map?focus=section:${section.sectionId}&color=offshoots',
        ),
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
                  if (counted)
                    Text(
                      '${section.offshoots}',
                      style: const TextStyle(
                        color: AppColors.green,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                counted
                    ? l10n.dashboardOffshootsTileCounted(
                        section.treesCounted,
                        section.trees,
                      )
                    : l10n.dashboardOffshootsTileNone,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: counted ? AppColors.ink : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
