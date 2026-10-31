import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/auth/domain/operational_context.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/issue_report_screen.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_detail_controller.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_detail_screen.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/tasks_screen.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/task_fakes.dart';

/// The view-only owner (OBSERVER_OWNER_PLAN.md) sees the managers' pages
/// with no add, edit or action buttons.
void main() {
  test('observer_owner reads like the owner and changes nothing', () {
    final role = FarmRole.fromJson('observer_owner');

    expect(role, FarmRole.observerOwner);
    expect(role.wireValue, 'observer_owner');
    expect(role.isReadOnly, isTrue);
    expect(role.isOperational, isTrue);
    expect(role.seesManagerPages, isTrue);
    expect(role.seesOwnerData, isTrue);
    expect(role.canManageTasks, isFalse);
    expect(role.canReview, isFalse);
    expect(role.canManageInventory, isFalse);
    expect(role.canManageSchedules, isFalse);
    expect(role.canReportIssues, isFalse);

    expect(FarmRole.owner.isReadOnly, isFalse);
    expect(FarmRole.agriculturalEngineer.seesOwnerData, isFalse);
    expect(FarmRole.worker.seesManagerPages, isFalse);
    expect(FarmRole.worker.canReportIssues, isTrue);
  });

  testWidgets('tasks: no create buttons, reviews still listed', (tester) async {
    final store = InMemoryTaskStore();
    final repository = _repository(store);
    await repository.create(
      TaskDraft(
        farmId: 'farm-id',
        type: TaskType.irrigation,
        title: 'Inspect irrigation line',
        scheduledFor: DateTime(2026, 7, 13),
      ),
    );
    final workspace = TaskWorkspaceController(
      repository: repository,
      farmId: 'farm-id',
    );
    addTearDown(workspace.dispose);
    await workspace.load();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: TasksScreen(
          controller: workspace,
          role: FarmRole.observerOwner,
          hierarchy: _hierarchy,
          now: () => DateTime(2026, 7, 13),
        ),
      ),
    );

    expect(find.text('Inspect irrigation line'), findsOneWidget);
    expect(find.byKey(const Key('create-task-button')), findsNothing);
    expect(find.byKey(const Key('create-inspection-button')), findsNothing);
    expect(find.byKey(const Key('open-review-queue-button')), findsOneWidget);
  });

  testWidgets('a task page has no start, finish, photo or assignment edit',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = InMemoryTaskStore();
    final repository = _repository(store);
    final taskId = await repository.create(
      const TaskDraft(
        farmId: 'farm-id',
        type: TaskType.irrigation,
        title: 'Open the valve',
        assigneeProfileIds: <String>['worker-id'],
      ),
    );
    final controller = TaskDetailController(
      repository: repository,
      evidencePicker: FakeTaskEvidencePicker(),
      evidenceStorage: FakeTaskEvidenceStorage(),
      taskId: taskId,
      farmId: 'farm-id',
      userId: 'observer-id',
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: TaskDetailScreen(
          taskId: taskId,
          controller: controller,
          hierarchy: _hierarchy,
          role: FarmRole.observerOwner,
          userId: 'observer-id',
          farmId: 'farm-id',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Open the valve'), findsWidgets);
    expect(find.byKey(const Key('task-start-button')), findsNothing);
    expect(find.byKey(const Key('task-complete-button')), findsNothing);
    expect(find.byKey(const Key('task-add-evidence-button')), findsNothing);
    expect(find.byKey(const Key('task-edit-assignments-button')), findsNothing);
  });

  testWidgets('the report page says view only', (tester) async {
    await tester.pumpWidget(
      OperationalContextScope(
        contextData: _observer,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: IssueReportScreen(treeId: 'tree-1')),
        ),
      ),
    );

    expect(
      find.text('Your account can look at the farm but not change it.'),
      findsOneWidget,
    );
  });
}

FakeTaskRepository _repository(InMemoryTaskStore store) => FakeTaskRepository(
      store: store,
      viewerProfileId: 'observer-id',
      canManage: true,
    );

final _hierarchy = FarmHierarchy(
  farmId: 'farm-id',
  sections: const <FarmSection>[],
  zones: const <IrrigationZone>[],
  trees: const <FarmTreeRecord>[],
);

final _observer = OperationalContext(
  profile: const UserProfile(
      id: 'observer-id', fullName: 'Observer', isActive: true),
  memberships: const <FarmMembership>[
    FarmMembership(
      id: 'membership',
      profileId: 'observer-id',
      role: FarmRole.observerOwner,
      isActive: true,
      farm: FarmSummary(
        id: 'farm-id',
        name: 'Al Wahat',
        code: 'AL-WAHAT',
        timezone: 'Africa/Cairo',
      ),
    ),
  ],
);
