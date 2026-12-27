import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_controller.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_focus_card.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/owner_dashboard_screen.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/offshoot_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/dashboard_fakes.dart';

class _Offshoots implements TreeRecordRepository {
  _Offshoots(this.counts);

  final Map<String, TreeOffshootCount> counts;

  @override
  Future<Map<String, TreeOffshootCount>> farmOffshoots(String farmId) async =>
      counts;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  Future<(DashboardController, GoRouter)> pumpDashboard(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    FakeDashboardRepository? repository,
    OffshootController? offshoots,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = DashboardController(
      repository: repository ?? FakeDashboardRepository(),
      farmId: 'farm',
    );
    addTearDown(controller.dispose);
    await controller.load();
    final router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, __) => Material(
            child: OwnerDashboardScreen(
              controller: controller,
              hierarchy: offshoots == null ? null : dashboardHierarchy(),
              today: DateTime(2026, 10, 17),
            ),
          ),
        ),
        for (final path in <String>['/tasks', '/issues', '/map'])
          GoRoute(
            path: path,
            builder: (_, state) => Text('at ${state.uri}'),
            routes: <RouteBase>[
              GoRoute(
                path: ':rest',
                builder: (_, state) => Text('at ${state.uri}'),
              ),
            ],
          ),
        GoRoute(
          path: '/more/:a/:b/:c',
          builder: (_, state) => Text('at ${state.uri}'),
        ),
        GoRoute(
          path: '/more/:a/:b',
          builder: (_, state) => Text('at ${state.uri}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    final app = MaterialApp.router(
      theme: AppTheme.light,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<Object?>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
    await tester.pumpWidget(offshoots == null
        ? app
        : OffshootScope(controller: offshoots, child: app));
    await tester.pumpAndSettle();
    return (controller, router);
  }

  testWidgets('the title counts what needs a decision', (tester) async {
    await pumpDashboard(tester);
    // Every line except the "no minimum stock" note.
    expect(find.text('8 things need you today'), findsOneWidget);
    expect(find.text('2 urgent issues'), findsOneWidget);
    expect(find.text('5 overdue tasks'), findsOneWidget);
    expect(find.text('Saghir Worker has not started today'), findsOneWidget);
    expect(find.text('Unfinished inspection · Section C'), findsOneWidget);
    expect(find.text('Low stock: Potassium'), findsOneWidget);
    expect(find.text('6 products have no minimum stock'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("today's work shows each person and who has not started",
      (tester) async {
    await pumpDashboard(tester);
    await tester.scrollUntilVisible(
      find.byKey(const Key('dashboard-today')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('1 of 4 done'), findsOneWidget);
    expect(find.text('Hassan Worker'), findsOneWidget);
    expect(find.text('1 / 2 today · 3 open · 1 overdue'), findsOneWidget);
    expect(find.text('Not started today'), findsOneWidget);
    expect(find.byKey(const Key('dashboard-call-worker-1')), findsOneWidget);
    expect(find.byKey(const Key('dashboard-call-worker-2')), findsNothing);
  });

  testWidgets('a line opens the list behind it', (tester) async {
    final (_, router) = await pumpDashboard(tester);
    await tester.tap(find.text('5 overdue tasks'));
    await tester.pumpAndSettle();
    expect(find.text('at /tasks?status=new,in_progress&date=overdue'),
        findsOneWidget);

    router.go('/');
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 urgent issues'));
    await tester.pumpAndSettle();
    expect(find.text('at /issues?severity=urgent'), findsOneWidget);
  });

  testWidgets("a person's row opens their tasks", (tester) async {
    await pumpDashboard(tester);
    final row = find.byKey(const Key('dashboard-person-worker-1'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hassan Worker'));
    await tester.pumpAndSettle();
    expect(find.text('at /tasks?person=worker-1'), findsOneWidget);
  });

  testWidgets('the period filter reloads the dashboard', (tester) async {
    final repository = FakeDashboardRepository();
    await pumpDashboard(tester, repository: repository);
    await tester.tap(find.text('30 days'));
    await tester.pumpAndSettle();
    expect(repository.lastPeriod, 30);
  });

  testWidgets('offline, the last numbers stay with a note', (tester) async {
    final repository = FakeDashboardRepository();
    final (controller, _) = await pumpDashboard(tester, repository: repository);
    repository.failure = Exception('offline');
    await controller.load();
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline · numbers from'), findsOneWidget);
    expect(find.text('2 urgent issues'), findsOneWidget);
  });

  testWidgets('Arabic, right to left, without overflow', (tester) async {
    await pumpDashboard(tester, locale: const Locale('ar'));
    expect(find.text('8 أمور تنتظرك اليوم'), findsOneWidget);
    expect(
      Directionality.of(
          tester.element(find.byKey(const Key('dashboard-title')))),
      TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a small phone has no overflow', (tester) async {
    await pumpDashboard(tester, size: const Size(320, 640));
    expect(tester.takeException(), isNull);
  });

  testWidgets('coverage comes before health; unchecked is never healthy',
      (tester) async {
    await pumpDashboard(tester);
    final card = find.byKey(const Key('dashboard-health'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(find.text('100 of 400 trees checked in the last 14 days'),
        findsOneWidget);
    expect(find.text('Problems among checked trees: 10% (30 of 300)'),
        findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard-section-B')),
        matching: find.text('Not checked'),
      ),
      findsOneWidget,
    );
    expect(find.text('Plan next inspection: Section B'), findsOneWidget);
  });

  testWidgets('the owner sees offshoots; a section opens the map in them',
      (tester) async {
    final offshoots = OffshootController(
      repository: _Offshoots(<String, TreeOffshootCount>{
        'tree-a': TreeOffshootCount(
          count: 3,
          countedAt: DateTime(2026, 10, 15, 9),
        ),
      }),
      farmId: 'farm',
    );
    addTearDown(offshoots.dispose);
    await offshoots.load();
    await pumpDashboard(tester, offshoots: offshoots);
    final card = find.byKey(const Key('dashboard-offshoots'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(find.text('ONLY YOU SEE THIS'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('dashboard-offshoots-total')))
          .data,
      '3',
    );
    expect(find.text('Counted on 1 of 2 trees'), findsOneWidget);
    expect(find.text('3.0 per counted tree · last count 2 days ago'),
        findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard-offshoots-section-B')),
        matching: find.text('Not counted'),
      ),
      findsOneWidget,
    );
    final tile = find.byKey(const Key('dashboard-offshoots-section-A'));
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('at /map?focus=section:section-a&color=offshoots'),
        findsOneWidget);
  });

  testWidgets('the engineer sees no offshoots', (tester) async {
    await pumpDashboard(tester);
    expect(find.byKey(const Key('dashboard-offshoots'), skipOffstage: false),
        findsNothing);
  });

  testWidgets('severity, type and section open their lists', (tester) async {
    final (_, router) = await pumpDashboard(tester);
    Future<void> tapAndExpect(Finder target, String location) async {
      router.go('/');
      await tester.pumpAndSettle();
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.text('at $location'), findsOneWidget);
    }

    await tapAndExpect(find.byKey(const Key('dashboard-severity-medium')),
        '/issues?severity=medium');
    await tapAndExpect(find.byKey(const Key('dashboard-type-dripperProblem')),
        '/issues?type=clogged_dripper');
    await tapAndExpect(find.byKey(const Key('dashboard-section-A')),
        '/map?focus=section:section-a');
    await tapAndExpect(find.byKey(const Key('dashboard-plan-inspection')),
        '/tasks/create-inspection?sectionId=section-b');
  });

  testWidgets('a line problem zone leads with the valve and line',
      (tester) async {
    final (_, router) = await pumpDashboard(tester);
    final zone = find.byKey(const Key('dashboard-zone-zone-1'));
    await tester.ensureVisible(zone);
    await tester.pumpAndSettle();
    expect(find.text('A · SM01-05'), findsOneWidget);
    expect(find.text('Line problem'), findsOneWidget);
    expect(find.text('6 issues on 6 of 20 trees'), findsOneWidget);
    expect(
      find.text('6 trees have water problems: check the valve and line first'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('dashboard-zone-issues-zone-1')));
    await tester.pumpAndSettle();
    expect(find.text('at /issues?zone=zone-1'), findsOneWidget);
    router.go('/');
    await tester.pumpAndSettle();
    final map = find.byKey(const Key('dashboard-zone-map-zone-1'));
    await tester.ensureVisible(map);
    await tester.pumpAndSettle();
    await tester.tap(map);
    await tester.pumpAndSettle();
    expect(find.text('at /map?focus=zone:zone-1&issues=1'), findsOneWidget);
  });

  testWidgets('the fix sheet makes one task for the zone and opens it',
      (tester) async {
    final repository = FakeDashboardRepository();
    final controller = DashboardController(
      repository: repository,
      farmId: 'farm',
    );
    addTearDown(controller.dispose);
    await controller.load();
    String? opened;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: FixTaskSheet(
          controller: controller,
          zone: controller.dashboard!.focus.single,
          members: const <TaskAssignee>[
            TaskAssignee(profileId: 'owner', fullName: 'Owner', role: 'owner'),
            TaskAssignee(
                profileId: 'worker-1', fullName: 'Hassan', role: 'worker'),
          ],
          onCreated: (id) => opened = id,
        ),
      ),
    ));
    expect(find.text('Check valve and line · A · SM01-05'), findsOneWidget);
    final create = find.byKey(const Key('fix-task-create'));
    expect(tester.widget<FilledButton>(create).onPressed, isNull,
        reason: 'nobody chosen yet');
    await tester.tap(find.byKey(const Key('fix-task-person-worker-1')));
    await tester.tap(find.text('Tomorrow'));
    await tester.pump();
    await tester.tap(create);
    await tester.pumpAndSettle();
    final made = repository.fixTasks.single;
    expect(made['issueIds'], <String>['issue-1', 'issue-2']);
    expect(made['assignee'], 'worker-1');
    expect(made['title'], 'Check valve and line · A · SM01-05');
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    expect((made['scheduledFor']! as DateTime).day, tomorrow.day);
    expect(made['opId'], isNotNull);
    expect(opened, 'fix-task-1');
  });

  testWidgets('offline, the fix sheet explains and waits', (tester) async {
    final controller = DashboardController(
      repository: FakeDashboardRepository(),
      farmId: 'farm',
    );
    addTearDown(controller.dispose);
    await controller.load();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: FixTaskSheet(
          controller: controller,
          zone: controller.dashboard!.focus.single,
          offline: true,
          members: const <TaskAssignee>[
            TaskAssignee(
                profileId: 'worker-1', fullName: 'Hassan', role: 'worker'),
          ],
          onCreated: (_) {},
        ),
      ),
    ));
    await tester.tap(find.byKey(const Key('fix-task-person-worker-1')));
    await tester.pump();
    expect(find.text('Connect to the internet to create this task.'),
        findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('fix-task-create')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('the trend says whether we are keeping up, with a table',
      (tester) async {
    await pumpDashboard(tester);
    final card = find.byKey(const Key('dashboard-trends'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(find.text('The last 7 days'), findsOneWidget);
    expect(find.text('7 more than the period before'), findsOneWidget);
    expect(
        find.text('Falling behind: 9 more found than fixed'), findsOneWidget);
    expect(
      find.text('75% of finished tasks were done on their day (3 of 4)'),
      findsOneWidget,
    );
    expect(find.text('1 of 2 reviewed tasks were sent back to redo'),
        findsOneWidget);
    expect(find.text('3.5 days on average from report to fix'), findsOneWidget);
    expect(find.byKey(const Key('dashboard-weeks-table')), findsNothing);
    await tester.tap(find.byKey(const Key('dashboard-weeks-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dashboard-weeks-table')), findsOneWidget);
    expect(find.text('33'), findsWidgets);
  });

  testWidgets('coming up warns where stock is short and opens the schedule',
      (tester) async {
    await pumpDashboard(tester);
    final card = find.byKey(const Key('dashboard-coming'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(find.text('Morning irrigation'), findsOneWidget);
    expect(find.text('Whole farm · all workers'), findsOneWidget);
    expect(find.text('2 places · 2 people'), findsOneWidget);
    expect(find.text('Not enough stock'), findsOneWidget);
    await tester.tap(find.text('Urea round'));
    await tester.pumpAndSettle();
    expect(find.text('at /more/schedules/plan-2'), findsOneWidget);
  });
}
