import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_controller.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/owner_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/dashboard_fakes.dart';

void main() {
  Future<(DashboardController, GoRouter)> pumpDashboard(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    FakeDashboardRepository? repository,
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
          builder: (_, __) => OwnerDashboardScreen(
            controller: controller,
            today: DateTime(2026, 10, 17),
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
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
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
    ));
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
    expect(find.text('at /tasks?focus=overdue'), findsOneWidget);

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
    final (controller, _) =
        await pumpDashboard(tester, repository: repository);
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
      Directionality.of(tester.element(find.byKey(const Key('dashboard-title')))),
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
}
