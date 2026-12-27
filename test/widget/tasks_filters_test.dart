import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/features/tasks/data/task_repository.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_filter.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/tasks_screen.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 12, 27);

FarmTask _task(
  String title,
  TaskStatus status, {
  DateTime? day,
  String priority = 'medium',
  List<String> assignees = const <String>['worker-1'],
}) =>
    FarmTask.fromJson(<String, Object?>{
      'id': title,
      'farm_id': 'farm',
      'task_type': 'general',
      'title': title,
      'priority': priority,
      'status': status.wireValue,
      'scheduled_for': day?.toIso8601String(),
      'instructions': <String, Object?>{},
      'requires_engineer_review': false,
      'created_by_profile_id': 'owner',
      'created_at': '2026-12-01T08:00:00Z',
      'updated_at': '2026-12-01T08:00:00Z',
      'task_assignments': <Object?>[
        for (final person in assignees)
          <String, Object?>{'assignee_profile_id': person, 'is_active': true},
      ],
    });

final _tasks = <FarmTask>[
  _task('Late new', TaskStatus.assigned, day: DateTime(2026, 12, 20)),
  _task('Upcoming new', TaskStatus.assigned,
      day: DateTime(2026, 12, 29), priority: 'urgent'),
  _task('Undated new', TaskStatus.draft, assignees: const <String>[]),
  _task('Working', TaskStatus.inProgress, day: _today),
  _task('To review', TaskStatus.needsEngineerReview, day: _today),
  _task('Finished', TaskStatus.completed, day: DateTime(2026, 12, 21)),
  _task('Approved', TaskStatus.approved, day: DateTime(2026, 12, 22)),
  _task('Mistake', TaskStatus.cancelled, day: DateTime(2026, 12, 23)),
];

class _Tasks implements TaskRepository {
  @override
  Future<List<FarmTask>> listForFarm(String farmId) async => _tasks;

  @override
  Future<List<TaskAssignee>> listAssignableMembers(String farmId) async =>
      const <TaskAssignee>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<TaskWorkspaceController> _pump(
  WidgetTester tester, {
  FarmRole role = FarmRole.owner,
  TaskFilter? filter,
}) async {
  final controller =
      TaskWorkspaceController(repository: _Tasks(), farmId: 'farm');
  addTearDown(controller.dispose);
  await controller.load();
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: TasksScreen(
          controller: controller,
          role: role,
          now: () => _today,
          myProfileId: 'worker-1',
          initialFilter: filter,
          onOpenTask: (_) {},
        ),
      ),
    ),
  );
  await tester.pump();
  return controller;
}

List<String> _shownTitles(WidgetTester tester) => <String>[
      for (final task in _tasks)
        if (find.text(task.title).evaluate().isNotEmpty) task.title,
    ];

void main() {
  testWidgets('opens on open work, overdue first, closed tasks hidden',
      (tester) async {
    await _pump(tester);
    expect(_shownTitles(tester), <String>[
      'Late new',
      'Upcoming new',
      'Undated new',
      'Working',
      'To review',
    ]);
    final late = tester.getTopLeft(find.text('Late new')).dy;
    final working = tester.getTopLeft(find.text('Working')).dy;
    final upcoming = tester.getTopLeft(find.text('Upcoming new')).dy;
    final undated = tester.getTopLeft(find.text('Undated new')).dy;
    expect(late < working && working < upcoming && upcoming < undated, isTrue);
    expect(find.byKey(const Key('task-overdue-badge')), findsOneWidget);
    expect(find.text('New 3'), findsOneWidget);
    expect(find.text('Done 2'), findsOneWidget);
    expect(find.text('Cancelled 1'), findsOneWidget);
  });

  testWidgets('status chips add and remove choices', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('tasks-status-in_progress')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('tasks-status-review')));
    await tester.pump();
    expect(_shownTitles(tester),
        <String>['Late new', 'Upcoming new', 'Undated new']);

    await tester.tap(find.byKey(const Key('tasks-status-done')));
    await tester.pump();
    expect(_shownTitles(tester), contains('Finished'));

    // The last choice stays on.
    await tester.tap(find.byKey(const Key('tasks-status-new')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('tasks-status-done')));
    await tester.pump();
    expect(
      tester
          .widget<FilterChip>(find.byKey(const Key('tasks-status-done')))
          .selected,
      isTrue,
    );
  });

  testWidgets('only the owner sees cancelled tasks', (tester) async {
    await _pump(tester,
        filter: const TaskFilter(
            statuses: <TaskStatusGroup>{TaskStatusGroup.cancelled}));
    expect(_shownTitles(tester), <String>['Mistake']);
  });

  testWidgets('the engineer gets no cancelled choice, even from a link',
      (tester) async {
    await _pump(tester,
        role: FarmRole.agriculturalEngineer,
        filter: const TaskFilter(
            statuses: <TaskStatusGroup>{TaskStatusGroup.cancelled}));
    expect(find.byKey(const Key('tasks-status-cancelled')), findsNothing);
    expect(_shownTitles(tester), isNot(contains('Mistake')));
    expect(_shownTitles(tester), contains('Late new'));
  });

  testWidgets('the filter sheet narrows the list and shows removable chips',
      (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('tasks-filters-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tasks-sheet-date-overdue')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('tasks-sheet-apply')));
    await tester.pumpAndSettle();

    expect(_shownTitles(tester), <String>['Late new']);
    expect(find.byKey(const Key('tasks-filter-date')), findsOneWidget);
    expect(find.text('Filters (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tasks-filters-clear')));
    await tester.pump();
    expect(_shownTitles(tester), hasLength(5));
    expect(find.byKey(const Key('tasks-filter-date')), findsNothing);
  });

  testWidgets('a link opens the page already filtered', (tester) async {
    await _pump(tester,
        filter: TaskFilter.fromQuery(const <String, String>{
          'status': 'new',
          'priority': 'urgent',
        }));
    expect(_shownTitles(tester), <String>['Upcoming new']);
    expect(find.byKey(const Key('tasks-filter-priority')), findsOneWidget);
  });

  testWidgets('person=me and nobody assigned', (tester) async {
    await _pump(tester, filter: const TaskFilter(person: TaskFilter.nobody));
    expect(_shownTitles(tester), <String>['Undated new']);
  });
}
