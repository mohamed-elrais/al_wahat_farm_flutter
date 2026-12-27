import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/features/tasks/data/caching_task_repository.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_detail_controller.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_detail_screen.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_removal.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/tasks_screen.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/task_fakes.dart';

const _farm = 'farm-id';

Future<String> _newTask(FakeTaskRepository repo, String title) => repo.create(
      TaskDraft(
        farmId: _farm,
        type: TaskType.general,
        title: title,
        assigneeProfileIds: const <String>['worker-id'],
      ),
    );

FakeTaskRepository _repo(
  InMemoryTaskStore store, {
  bool owner = true,
  bool manage = true,
  String viewer = 'manager-id',
}) =>
    FakeTaskRepository(store: store, viewerProfileId: viewer, canManage: manage)
      ..isOwner = owner;

Widget _app(Widget child) => MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

Future<void> _pumpDetail(
  WidgetTester tester,
  FakeTaskRepository repo,
  String taskId,
  FarmRole role,
  String userId,
) async {
  tester.view.physicalSize = const Size(430, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final workspace = TaskWorkspaceController(repository: repo, farmId: _farm);
  addTearDown(workspace.dispose);
  final controller = TaskDetailController(
    repository: repo,
    evidencePicker: FakeTaskEvidencePicker(),
    evidenceStorage: FakeTaskEvidenceStorage(),
    taskId: taskId,
    farmId: _farm,
    userId: userId,
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(_app(TaskDetailScreen(
    taskId: taskId,
    controller: controller,
    workspace: workspace,
    role: role,
    userId: userId,
    farmId: _farm,
    assignableMembers: const <TaskAssignee>[],
  )));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester, {String? reason}) async {
  expect(find.byKey(const Key('task-removal-sheet')), findsOneWidget);
  if (reason != null) {
    await tester.tap(find.byKey(Key('task-removal-reason-$reason')));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const Key('task-removal-confirm')));
  await tester.pumpAndSettle();
}

void main() {
  group('who may cancel, delete and restore', () {
    FarmTask task(
      TaskStatus status, {
      String? cancelledBy,
      DateTime? cancelledAt,
      DateTime? deletedAt,
    }) =>
        FarmTask(
          id: 't',
          farmId: _farm,
          type: TaskType.general,
          title: 'T',
          priority: TaskPriority.medium,
          status: status,
          instructions: const <String, Object?>{},
          requiresEngineerReview: false,
          createdByProfileId: 'manager-id',
          createdAt: DateTime(2026, 12, 27),
          updatedAt: DateTime(2026, 12, 27),
          cancelledByProfileId: cancelledBy,
          cancelledAt: cancelledAt,
          deletedAt: deletedAt,
        );

    test('the owner and engineer cancel open tasks only', () {
      for (final role in <FarmRole>[
        FarmRole.owner,
        FarmRole.agriculturalEngineer
      ]) {
        expect(canCancelTask(role, task(TaskStatus.assigned)), isTrue);
        expect(canCancelTask(role, task(TaskStatus.inProgress)), isTrue);
        expect(canCancelTask(role, task(TaskStatus.completed)), isFalse);
        expect(
            canCancelTask(role, task(TaskStatus.needsEngineerReview)), isFalse);
      }
      for (final role in <FarmRole>[
        FarmRole.worker,
        FarmRole.observerOwner,
        FarmRole.accountant,
      ]) {
        expect(canCancelTask(role, task(TaskStatus.assigned)), isFalse);
      }
    });

    test('only the owner deletes, also a cancelled task', () {
      expect(canDeleteTask(FarmRole.owner, task(TaskStatus.assigned)), isTrue);
      expect(canDeleteTask(FarmRole.owner, task(TaskStatus.cancelled)), isTrue);
      expect(canDeleteTask(FarmRole.owner, task(TaskStatus.approved)), isFalse);
      expect(
        canDeleteTask(FarmRole.owner,
            task(TaskStatus.cancelled, deletedAt: DateTime(2026))),
        isFalse,
      );
      expect(
        canDeleteTask(FarmRole.agriculturalEngineer, task(TaskStatus.assigned)),
        isFalse,
      );
    });

    test('the engineer restores only their own recent cancel', () {
      final now = DateTime(2026, 12, 27, 12);
      bool engineer(FarmTask task) => canRestoreTask(
            FarmRole.agriculturalEngineer,
            task,
            userId: 'eng',
            now: now,
          );
      expect(
        engineer(task(TaskStatus.cancelled,
            cancelledBy: 'eng',
            cancelledAt: now.subtract(const Duration(minutes: 2)))),
        isTrue,
      );
      expect(
        engineer(task(TaskStatus.cancelled,
            cancelledBy: 'eng',
            cancelledAt: now.subtract(const Duration(minutes: 11)))),
        isFalse,
      );
      expect(
        engineer(task(TaskStatus.cancelled,
            cancelledBy: 'owner',
            cancelledAt: now.subtract(const Duration(minutes: 1)))),
        isFalse,
      );
      expect(
        canRestoreTask(FarmRole.owner, task(TaskStatus.cancelled),
            userId: 'owner'),
        isTrue,
      );
    });
  });

  testWidgets('the owner cancels a task with a reason and can undo it',
      (tester) async {
    final store = InMemoryTaskStore();
    final repo = _repo(store);
    final id = await _newTask(repo, 'TEST duplicate tank');
    await _pumpDetail(tester, repo, id, FarmRole.owner, 'manager-id');

    await tester.tap(find.byKey(const Key('task-removal-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-cancel-item')), findsOneWidget);
    expect(find.byKey(const Key('task-delete-item')), findsOneWidget);
    await tester.tap(find.byKey(const Key('task-cancel-item')));
    await tester.pumpAndSettle();

    // No reason yet: the button waits.
    final confirm = tester.widget<FilledButton>(
      find.byKey(const Key('task-removal-confirm')),
    );
    expect(confirm.onPressed, isNull);
    await _confirm(tester, reason: 'duplicate');

    expect(store.tasks[id]!.status, TaskStatus.cancelled);
    expect(repo.lastReason, 'Duplicate');
    expect(find.text('Task cancelled'), findsWidgets);

    await tester.tap(find.byKey(const Key('task-removal-undo')));
    await tester.pumpAndSettle();
    expect(store.tasks[id]!.status, TaskStatus.assigned);
    expect(repo.restoreCalls, 1);
  });

  testWidgets('a note is needed when the reason is Other', (tester) async {
    final store = InMemoryTaskStore();
    final repo = _repo(store);
    final id = await _newTask(repo, 'TEST tank');
    await _pumpDetail(tester, repo, id, FarmRole.owner, 'manager-id');

    await tester.tap(find.byKey(const Key('task-removal-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-cancel-item')));
    await tester.pumpAndSettle();
    await _confirm(tester, reason: 'other');
    expect(find.text('Write a short reason'), findsOneWidget);
    expect(repo.cancelCalls, 0);

    await tester.enterText(
        find.byKey(const Key('task-removal-note')), 'Hassan did it already');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-removal-confirm')));
    await tester.pumpAndSettle();
    expect(repo.lastReason, 'Hassan did it already');
  });

  testWidgets('the owner deletes a task and sees it marked deleted',
      (tester) async {
    final store = InMemoryTaskStore();
    final repo = _repo(store);
    final id = await _newTask(repo, 'TEST made by mistake');
    await _pumpDetail(tester, repo, id, FarmRole.owner, 'manager-id');

    await tester.tap(find.byKey(const Key('task-removal-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-delete-item')));
    await tester.pumpAndSettle();
    // Delete starts on "Made by mistake".
    await _confirm(tester);

    expect(store.tasks[id]!.isDeleted, isTrue);
    expect(repo.lastReason, 'Made by mistake');
    expect(find.byKey(const Key('task-deleted-banner')), findsOneWidget);

    // Restore stays on the menu for the owner.
    await tester.tap(find.byKey(const Key('task-removal-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-restore-item')), findsOneWidget);
    expect(find.byKey(const Key('task-delete-item')), findsNothing);
    await tester.tap(find.byKey(const Key('task-restore-item')));
    await tester.pumpAndSettle();
    expect(store.tasks[id]!.isDeleted, isFalse);
    expect(store.tasks[id]!.status, TaskStatus.assigned);
  });

  testWidgets('the engineer can cancel but not delete', (tester) async {
    final store = InMemoryTaskStore();
    final repo = _repo(store, owner: false);
    final id = await _newTask(repo, 'TEST tank');
    await _pumpDetail(
        tester, repo, id, FarmRole.agriculturalEngineer, 'manager-id');

    await tester.tap(find.byKey(const Key('task-removal-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-cancel-item')), findsOneWidget);
    expect(find.byKey(const Key('task-delete-item')), findsNothing);
  });

  testWidgets('workers and the view-only owner get no menu', (tester) async {
    final store = InMemoryTaskStore();
    final owner = _repo(store);
    final id = await _newTask(owner, 'TEST tank');
    final worker =
        _repo(store, owner: false, manage: false, viewer: 'worker-id');
    await _pumpDetail(tester, worker, id, FarmRole.worker, 'worker-id');
    expect(find.byKey(const Key('task-removal-menu')), findsNothing);

    await _pumpDetail(tester, owner, id, FarmRole.observerOwner, 'other-id');
    expect(find.byKey(const Key('task-removal-menu')), findsNothing);
  });

  testWidgets('the owner selects two tasks on the list and cancels both',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = InMemoryTaskStore();
    final repo = _repo(store);
    final first = await _newTask(repo, 'TEST tank one');
    final second = await _newTask(repo, 'TEST tank two');
    final workspace = TaskWorkspaceController(repository: repo, farmId: _farm);
    addTearDown(workspace.dispose);
    await workspace.load();
    await tester.pumpWidget(_app(TasksScreen(
      controller: workspace,
      role: FarmRole.owner,
      myProfileId: 'manager-id',
      now: () => DateTime(2026, 12, 27),
    )));
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(Key('task-$first')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks-selection-bar')), findsOneWidget);
    await tester.tap(find.byKey(Key('task-$second')));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.byKey(const Key('tasks-selection-delete')), findsOneWidget);

    await tester.tap(find.byKey(const Key('tasks-selection-cancel')));
    await tester.pumpAndSettle();
    expect(find.text('Cancel 2 tasks?'), findsOneWidget);
    await _confirm(tester, reason: 'notNeeded');

    expect(store.tasks[first]!.status, TaskStatus.cancelled);
    expect(store.tasks[second]!.status, TaskStatus.cancelled);
    expect(repo.cancelCalls, 1);
    expect(find.byKey(const Key('tasks-selection-bar')), findsNothing);
    expect(find.text('2 tasks cancelled'), findsOneWidget);
  });

  testWidgets('the engineer gets no Delete on the selection bar',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = InMemoryTaskStore();
    final repo = _repo(store, owner: false);
    final id = await _newTask(repo, 'TEST tank');
    final workspace = TaskWorkspaceController(repository: repo, farmId: _farm);
    addTearDown(workspace.dispose);
    await workspace.load();
    await tester.pumpWidget(_app(TasksScreen(
      controller: workspace,
      role: FarmRole.agriculturalEngineer,
      myProfileId: 'manager-id',
      now: () => DateTime(2026, 12, 27),
    )));
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(Key('task-$id')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks-selection-cancel')), findsOneWidget);
    expect(find.byKey(const Key('tasks-selection-delete')), findsNothing);
  });

  testWidgets('a worker cannot start selecting', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = InMemoryTaskStore();
    final owner = _repo(store);
    final id = await _newTask(owner, 'TEST tank');
    final worker =
        _repo(store, owner: false, manage: false, viewer: 'worker-id');
    final workspace =
        TaskWorkspaceController(repository: worker, farmId: _farm);
    addTearDown(workspace.dispose);
    await workspace.load();
    await tester.pumpWidget(_app(TasksScreen(
      controller: workspace,
      role: FarmRole.worker,
      myProfileId: 'worker-id',
      onOpenTask: (_) {},
      now: () => DateTime(2026, 12, 27),
    )));
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(Key('task-$id')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tasks-selection-bar')), findsNothing);
  });

  test('a stored copy of a task that is gone is not shown again', () async {
    final store = InMemoryTaskStore();
    final owner = _repo(store);
    final id = await _newTask(owner, 'TEST tank');
    final engineer = _repo(store, owner: false);
    final caching =
        CachingTaskRepository(inner: engineer, store: InMemoryCacheStore());

    expect((await caching.loadDetails(id)).task.title, 'TEST tank');
    await owner.delete(<String>[id], reason: 'Made by mistake');

    await expectLater(
      caching.loadDetails(id),
      throwsA(isA<OperationFailure>().having(
          (error) => error.kind, 'kind', OperationFailureKind.notFound)),
    );
    // Offline later: the deleted task's copy is gone too.
    engineer.detailFailure =
        const OperationFailure(OperationFailureKind.offline, 'No connection.');
    await expectLater(
        caching.loadDetails(id), throwsA(isA<OperationFailure>()));
  });
}
