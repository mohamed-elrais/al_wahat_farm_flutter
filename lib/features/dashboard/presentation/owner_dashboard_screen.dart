import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/paper_background.dart';
import 'package:al_wahat_farm_flutter/core/widgets/section_refresh.dart';
import 'package:al_wahat_farm_flutter/core/widgets/storage_status.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/dashboard_attention.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_controller.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_focus_card.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_health_card.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_offshoots_card.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_today_cards.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_trends_cards.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/farm/presentation/farm_hierarchy_gate.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/push_setup_card.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/offshoot_controller.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Home for the owner and the agricultural engineer: what needs a decision,
/// whether today's work is getting done, how the trees are, and what is
/// coming (FARM_INSIGHTS_PLAN.md). Every number opens the list behind it.
class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({
    this.controller,
    this.hierarchy,
    this.today,
    super.key,
  });

  /// Injected in tests; otherwise from [DashboardScope].
  final DashboardController? controller;
  final FarmHierarchy? hierarchy;
  final DateTime? today;

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen>
    with SectionReturnAware {
  DashboardController? get _controller =>
      widget.controller ?? DashboardScope.maybeOf(context);

  @override
  void onSectionReturn() {
    _controller?.load();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final hierarchy =
        widget.hierarchy ?? FarmHierarchyScope.maybeOf(context)?.hierarchy;
    return PaperBackground(
      child: controller == null
          ? Center(child: Text(context.l10n.dashboardUnavailable))
          : ListenableBuilder(
              listenable: controller,
              builder: (context, _) => _buildBody(
                context,
                controller,
                hierarchy,
              ),
            ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    DashboardController controller,
    FarmHierarchy? hierarchy,
  ) {
    final dashboard = controller.dashboard;
    // The owner's alone (OFFSHOOTS_DASHBOARD_PLAN.md).
    final offshoots = OffshootScope.maybeOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final tablet = constraints.maxWidth >= AppBreakpoints.tablet;
        final header = _Header(
          controller: controller,
          hierarchy: hierarchy,
          today: widget.today ?? DateTime.now(),
        );
        final Widget content;
        if (dashboard == null) {
          content = controller.status == DashboardStatus.failure
              ? _LoadFailed(onRetry: controller.load)
              : const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(child: CircularProgressIndicator()),
                );
        } else {
          final attention = AttentionCard(
            items: attentionItems(dashboard),
            now: dashboard.generatedAt,
          );
          final today = TodayCard(today: dashboard.today);
          final health = HealthCard(dashboard: dashboard);
          final focus = FocusCard(dashboard: dashboard, controller: controller);
          final trends = TrendsCard(period: dashboard.period);
          final coming = ComingCard(runs: dashboard.coming);
          final offshootsCard = offshoots == null || hierarchy == null
              ? null
              : OffshootsCard(
                  controller: offshoots,
                  hierarchy: hierarchy,
                  sectionId: dashboard.sectionId,
                  now: dashboard.generatedAt,
                );
          // Two columns: decisions and people on the left, the trees and
          // the trend on the right. One column: the plan's reading order.
          content = tablet
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                        child: _column(<Widget>[attention, today, coming])),
                    const SizedBox(width: 18),
                    Expanded(
                      child: _column(<Widget>[
                        health,
                        if (offshootsCard != null) offshootsCard,
                        focus,
                        trends,
                      ]),
                    ),
                  ],
                )
              : _column(<Widget>[
                  attention,
                  today,
                  health,
                  if (offshootsCard != null) offshootsCard,
                  focus,
                  trends,
                  coming,
                ]);
        }
        return RefreshIndicator(
          onRefresh: () => Future.wait(<Future<void>>[
            controller.load(),
            if (offshoots != null) offshoots.load(),
          ]),
          child: ListView(
            key: const Key('owner-dashboard'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              tablet ? 28 : 16,
              24,
              tablet ? 28 : 16,
              110,
            ),
            children: <Widget>[
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1380),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const StorageWarningBanner(),
                      const PushSetupCard(),
                      header,
                      const SizedBox(height: 18),
                      content,
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _column(List<Widget> cards) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < cards.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 18),
            cards[i],
          ],
        ],
      );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.controller,
    required this.hierarchy,
    required this.today,
  });

  final DashboardController controller;
  final FarmHierarchy? hierarchy;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dashboard = controller.dashboard;
    final needs = dashboard == null
        ? null
        : attentionItems(dashboard).where((item) => !item.isInfo).length;
    final locale = Localizations.localeOf(context).toString();
    final sections = _sectionsWithTrees(hierarchy);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Eyebrow(l10n.homeDateEyebrow(
          DateFormat.EEEE(locale).format(today),
          DateFormat('d MMMM', locale).format(today),
        )),
        const SizedBox(height: 7),
        Text(
          needs == null
              ? l10n.dashboardTitle
              : needs == 0
                  ? l10n.dashboardAllClear
                  : l10n.dashboardNeedsYou(needs),
          key: const Key('dashboard-title'),
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            if (sections.isNotEmpty)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  border: Border.all(color: AppColors.line),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String?>(
                      key: const Key('dashboard-section-filter'),
                      value: controller.sectionId,
                      icon: const Icon(Icons.expand_more),
                      items: <DropdownMenuItem<String?>>[
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(l10n.dashboardWholeFarm),
                        ),
                        for (final section in sections)
                          DropdownMenuItem<String?>(
                            value: section.id,
                            child: Text(l10n.dashboardSection(section.code)),
                          ),
                      ],
                      onChanged: controller.setSection,
                    ),
                  ),
                ),
              ),
            SegmentedButton<int>(
              key: const Key('dashboard-period'),
              showSelectedIcon: false,
              segments: <ButtonSegment<int>>[
                for (final days in dashboardPeriods)
                  ButtonSegment<int>(
                    value: days,
                    label: Text(dashboardPeriodLabel(context, days)),
                  ),
              ],
              selected: <int>{controller.periodDays},
              onSelectionChanged: (selection) =>
                  controller.setPeriod(selection.single),
            ),
            _Freshness(controller: controller),
          ],
        ),
      ],
    );
  }
}

class _Freshness extends StatelessWidget {
  const _Freshness({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final dashboard = controller.dashboard;
    final l10n = context.l10n;
    final time = dashboard == null
        ? null
        : DateFormat.Hm(Localizations.localeOf(context).toString())
            .format(dashboard.generatedAt.toLocal());
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (time != null)
          Flexible(
            child: Text(
              controller.isStale
                  ? l10n.dashboardOfflineSince(time)
                  : l10n.dashboardUpdatedAt(time),
              key: const Key('dashboard-freshness'),
              style: TextStyle(
                color: controller.isStale ? AppColors.issue : AppColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (controller.isRefreshing)
          const Padding(
            padding: EdgeInsetsDirectional.only(start: 10),
            child: SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else
          IconButton(
            key: const Key('dashboard-refresh'),
            tooltip: l10n.dashboardRefresh,
            onPressed: controller.load,
            icon: const Icon(Icons.refresh),
          ),
      ],
    );
  }
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => WahatCard(
        child: Column(
          children: <Widget>[
            const Icon(Icons.sync_problem_outlined,
                size: 38, color: AppColors.green),
            const SizedBox(height: 12),
            Text(
              context.l10n.dashboardLoadFailedTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              context.l10n.dashboardLoadFailedMessage,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onRetry,
              child: Text(context.l10n.commonRetry),
            ),
          ],
        ),
      );
}

/// Sections that have trees, in farm order: the others have nothing to
/// show.
List<FarmSection> _sectionsWithTrees(FarmHierarchy? hierarchy) {
  if (hierarchy == null) return const <FarmSection>[];
  final withTrees = <String>{
    for (final tree in hierarchy.trees)
      if (tree.isActive) tree.sectionId,
  };
  return hierarchy.sections
      .where((section) => withTrees.contains(section.id))
      .toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
}

/// "3 days ago", "today", or a date for older moments, counted from [now]
/// (the time the dashboard's numbers were made).
String dashboardRelativeDay(
  BuildContext context,
  DateTime? when,
  DateTime now,
) {
  final l10n = context.l10n;
  if (when == null) return l10n.dashboardNever;
  now = now.toLocal();
  final day = DateTime(now.year, now.month, now.day);
  final local = when.toLocal();
  final then = DateTime(local.year, local.month, local.day);
  final days = day.difference(then).inDays;
  if (days <= 0) return l10n.dashboardToday;
  if (days == 1) return l10n.dashboardYesterday;
  if (days < 60) return l10n.dashboardDaysAgo(days);
  return DateFormat.yMMMd(Localizations.localeOf(context).toString())
      .format(local);
}

/// The ratio as a whole percentage.
String dashboardPercent(double share) => '${(share * 100).round()}%';

/// "Today" or "7 days", for the period filter and the trend card.
String dashboardPeriodLabel(BuildContext context, int days) => days == 1
    ? context.l10n.dashboardPeriodToday
    : context.l10n.dashboardPeriodDays(days);
