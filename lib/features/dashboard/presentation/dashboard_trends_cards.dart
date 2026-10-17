import 'dart:math' as math;

import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/l10n/domain_labels.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/owner_dashboard.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_today_cards.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/owner_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

/// "Getting better or worse?": found against fixed for the chosen period,
/// tasks on time, work returned, days to fix, and four weeks of open issues.
class TrendsCard extends StatefulWidget {
  const TrendsCard({required this.period, super.key});

  final DashboardPeriod period;

  @override
  State<TrendsCard> createState() => _TrendsCardState();
}

class _TrendsCardState extends State<TrendsCard> {
  bool _showWeeks = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final period = widget.period;
    final onTime = period.onTimeShare;
    final weeks = period.weeks;
    final locale = Localizations.localeOf(context).toString();
    return WahatCard(
      key: const Key('dashboard-trends'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DashboardCardHeader(
            eyebrow: l10n.dashboardTrendsEyebrow,
            title: period.days == 1
                ? l10n.dashboardTrendsToday
                : l10n.dashboardTrendsDays(period.days),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _Figure(
                  key: const Key('dashboard-found'),
                  value: '${period.found}',
                  label: l10n.dashboardFound,
                  change: _change(l10n, period.found, period.foundBefore),
                ),
              ),
              Expanded(
                child: _Figure(
                  key: const Key('dashboard-fixed'),
                  value: '${period.fixed}',
                  label: l10n.dashboardFixed,
                  change: _change(l10n, period.fixed, period.fixedBefore),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (period.found > period.fixed)
            _Note(
              icon: Icons.trending_up,
              color: OptionColors.problem,
              text: l10n.dashboardFallingBehind(period.found - period.fixed),
            )
          else if (period.fixed > 0)
            _Note(
              icon: Icons.trending_down,
              color: OptionColors.good,
              text: l10n.dashboardCatchingUp,
            ),
          const SizedBox(height: 10),
          _Line(
            onTime == null
                ? l10n.dashboardOnTimeNone
                : l10n.dashboardOnTime(
                    dashboardPercent(onTime),
                    period.tasksDoneOnTime,
                    period.tasksDoneWithDate,
                  ),
          ),
          _Line(
            period.tasksReviewed == 0
                ? l10n.dashboardReviewedNone
                : l10n.dashboardReturned(
                    period.tasksReturned, period.tasksReviewed),
          ),
          _Line(
            period.averageDaysToFix == null
                ? l10n.dashboardDaysToFixNone
                : l10n.dashboardDaysToFix(NumberFormat('0.#', locale)
                    .format(period.averageDaysToFix)),
          ),
          if (weeks.length >= 2) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              l10n.dashboardOpenIssuesWeeks(weeks.length),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Semantics(
              label: l10n.dashboardOpenIssuesWeeks(weeks.length),
              value: weeks.map((week) => '${week.open}').join(', '),
              child: InkWell(
                key: const Key('dashboard-sparkline'),
                onTap: () => setState(() => _showWeeks = !_showWeeks),
                child: SizedBox(
                  height: 56,
                  child: Directionality(
                    // Time runs left to right in both languages.
                    textDirection: TextDirection.ltr,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _SparklinePainter(
                        values: <int>[for (final week in weeks) week.open],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            TextButton(
              key: const Key('dashboard-weeks-toggle'),
              onPressed: () => setState(() => _showWeeks = !_showWeeks),
              child: Text(_showWeeks
                  ? l10n.dashboardHideWeeks
                  : l10n.dashboardShowWeeks),
            ),
            if (_showWeeks) _WeeksTable(weeks: weeks),
          ],
        ],
      ),
    );
  }

  String? _change(AppLocalizations l10n, int now, int before) {
    if (now == before) return l10n.dashboardSameAsBefore;
    return now > before
        ? l10n.dashboardMoreThanBefore(now - before)
        : l10n.dashboardFewerThanBefore(before - now);
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.value,
    required this.label,
    this.change,
    super.key,
  });

  final String value;
  final String label;
  final String? change;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(value, style: Theme.of(context).textTheme.displaySmall),
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          if (change != null)
            Text(change!, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        children: <Widget>[
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
}

class _Line extends StatelessWidget {
  const _Line(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.only(top: 7),
              child: Icon(Icons.circle, size: 5, color: AppColors.muted),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
      );
}

class _WeeksTable extends StatelessWidget {
  const _WeeksTable({required this.weeks});

  final List<WeekPoint> weeks;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final format =
        DateFormat('d MMM', Localizations.localeOf(context).toString());
    TableRow row(List<String> cells, {bool header = false}) => TableRow(
          children: <Widget>[
            for (final cell in cells)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  cell,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: header ? FontWeight.w800 : FontWeight.w500,
                    color: header ? AppColors.muted : AppColors.ink,
                  ),
                ),
              ),
          ],
        );
    return Table(
      key: const Key('dashboard-weeks-table'),
      children: <TableRow>[
        row(<String>[
          l10n.dashboardWeekEnding,
          l10n.dashboardOpen,
          l10n.dashboardFound,
          l10n.dashboardFixed,
        ], header: true),
        for (final week in weeks)
          row(<String>[
            week.endsOn == null ? '' : format.format(week.endsOn!),
            '${week.open}',
            '${week.found}',
            '${week.fixed}',
          ]),
      ],
    );
  }
}

/// One 2 px line of open issues, oldest to newest, with the latest week
/// marked. No grid: the table under it carries the numbers.
class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({required this.values});

  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    const inset = 6.0;
    final top = values.reduce(math.max).toDouble();
    final bottom = values.reduce(math.min).toDouble();
    final span = math.max(top - bottom, 1);
    Offset point(int i) => Offset(
          inset + (size.width - 2 * inset) * i / (values.length - 1),
          inset + (size.height - 2 * inset) * (1 - (values[i] - bottom) / span),
        );
    canvas.drawLine(
      Offset(inset, size.height - 1),
      Offset(size.width - inset, size.height - 1),
      Paint()
        ..color = AppColors.line
        ..strokeWidth = 1,
    );
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(point(i).dx, point(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final last = point(values.length - 1);
    canvas.drawCircle(last, 6, Paint()..color = AppColors.card);
    canvas.drawCircle(last, 4, Paint()..color = AppColors.ink);
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      oldDelegate.values != values;
}

/// "Coming up": scheduled runs for the next seven days, with a warning
/// where the stock won't cover the run.
class ComingCard extends StatelessWidget {
  const ComingCard({required this.runs, super.key});

  final List<ComingRun> runs;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toString();
    final dayFormat = DateFormat.MMMEd(locale);
    final byDay = <DateTime?, List<ComingRun>>{};
    for (final run in runs) {
      byDay.putIfAbsent(run.date, () => <ComingRun>[]).add(run);
    }
    return WahatCard(
      key: const Key('dashboard-coming'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DashboardCardHeader(
            eyebrow: l10n.dashboardComingEyebrow,
            title: l10n.dashboardComingTitle,
          ),
          if (runs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(l10n.dashboardComingNone),
            ),
          for (final entry in byDay.entries) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              entry.key == null ? '' : dayFormat.format(entry.key!),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final run in entry.value)
              ListTile(
                key: Key('dashboard-run-${run.planId}-${run.date}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: OptionBadge(
                  run.type!.visual,
                  size: 32,
                  semanticLabel: run.type!.localizedLabel(l10n),
                ),
                title: Text(run.title),
                subtitle: Text(<String>[
                  run.farmWide
                      ? l10n.dashboardWholeFarm
                      : l10n.dashboardPlaces(run.targets),
                  run.assigneeCount == 0
                      ? l10n.dashboardAllWorkers
                      : l10n.dashboardPeople(run.assigneeCount),
                ].join(' · ')),
                trailing: run.stockShort
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(Icons.warning_amber_rounded,
                              color: OptionColors.paused, size: 18),
                          const SizedBox(width: 4),
                          Text(
                            l10n.dashboardStockShort,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      )
                    : const Icon(Icons.chevron_right),
                onTap: () => context.go('/more/schedules/${run.planId}'),
              ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const Key('dashboard-all-schedules'),
              onPressed: () => context.go('/more/schedules'),
              icon: const Icon(Icons.event_repeat_outlined),
              label: Text(l10n.dashboardAllSchedules),
            ),
          ),
        ],
      ),
    );
  }
}
