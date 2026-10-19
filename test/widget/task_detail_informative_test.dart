import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/inventory/domain/inventory_models.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_controller.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_detail_controller.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_detail_screen.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/inventory_fakes.dart';
import '../support/task_fakes.dart';

const _planId = '62b2c92d-89f5-44e3-ae72-f4c9e6411a84';

final _hierarchy = FarmHierarchy(
  farmId: 'farm-id',
  sections: const <FarmSection>[],
  zones: const <IrrigationZone>[],
  trees: const <FarmTreeRecord>[],
);

/// A schedule-made fertilization task that uses 3 tablets of a product
/// with 2 left in stock.
class _Harness {
  _Harness() {
    final category =
        inventoryRepo.seedCategory('fertilizer', appliesTo: 'fertilization');
    itemId = inventoryRepo.seedItem(
      'Uni-Gip tablets',
      categoryId: category,
      quantity: 2,
      unit: InventoryUnit.piece,
    );
    inventory =
        InventoryController(repository: inventoryRepo, farmId: 'farm-id');
  }

  final store = InMemoryTaskStore();
  final inventoryRepo = FakeInventoryRepository();
  late final String itemId;
  late final InventoryController inventory;
  late final FakeTaskRepository manager = FakeTaskRepository(
    store: store,
    viewerProfileId: 'manager-id',
    canManage: true,
  );
  late final FakeTaskRepository worker = FakeTaskRepository(
    store: store,
    viewerProfileId: 'worker-id',
    canManage: false,
  );

  Future<String> createTask() => manager.create(
        TaskDraft(
          farmId: 'farm-id',
          type: TaskType.fertilization,
          title: 'test images',
          assigneeProfileIds: const <String>['worker-id'],
          instructions: <String, Object?>{
            'operation_plan_id': _planId,
            'inventory_item_id': itemId,
            'required_quantity': 3,
            'required_unit': 'piece',
            'application_method': 'fertigation',
          },
        ),
      );

  /// Starts and completes the task as the worker; the completion records
  /// that 2 tablets were used and 1 was missing, as the database does.
  Future<void> complete(String taskId) async {
    // The database logs an "assigned" entry with the assignees.
    await manager.setAssignments(taskId, const <String>['worker-id']);
    await worker.start(taskId);
    await worker.complete(taskId);
    final log = store.activity[taskId]!;
    final index =
        log.indexWhere((item) => item.action == TaskActivityAction.completed);
    final done = log[index];
    log[index] = TaskActivity(
      id: done.id,
      taskId: done.taskId,
      actorProfileId: 'worker-id',
      action: TaskActivityAction.completed,
      oldStatus: done.oldStatus,
      newStatus: done.newStatus,
      note: null,
      metadata: <String, Object?>{
        'inventory': <String, Object?>{
          'consumed': 2,
          'inventory_item_id': itemId,
          'required_quantity': 3,
          'shortfall': 1,
        },
      },
      createdAt: done.createdAt,
    );
  }

  Widget app(
    String taskId, {
    required FarmRole role,
    required String viewer,
    Locale? locale,
    Future<WeedChainInfo?> Function(String)? weedChain,
    Future<void> Function(String)? stopWeedChain,
  }) {
    final repository = viewer == 'manager-id' ? manager : worker;
    final controller = TaskDetailController(
      repository: repository,
      evidencePicker: FakeTaskEvidencePicker(),
      evidenceStorage: FakeTaskEvidenceStorage(),
      taskId: taskId,
      farmId: 'farm-id',
      userId: viewer,
    );
    addTearDown(controller.dispose);
    return MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: TaskDetailScreen(
        taskId: taskId,
        controller: controller,
        hierarchy: _hierarchy,
        role: role,
        userId: viewer,
        farmId: 'farm-id',
        assignableMembers: store.members,
        inventoryController: inventory,
        planTitle: (id) async => id == _planId ? 'Weekly feed' : null,
        weedChain: weedChain ?? (_) async => null,
        stopWeedChain: stopWeedChain,
      ),
    );
  }
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

String _text(WidgetTester tester, String key) => tester
    .widget<Text>(find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(Text),
      matchRoot: true,
    ))
    .data!;

void main() {
  testWidgets('an open task leads with what to use, by name and amount',
      (tester) async {
    _tall(tester);
    final h = _Harness();
    addTearDown(h.inventory.dispose);
    final taskId = await h.createTask();

    await tester
        .pumpWidget(h.app(taskId, role: FarmRole.worker, viewer: 'worker-id'));
    await tester.pumpAndSettle();

    expect(_text(tester, 'task-product-name'), 'Uni-Gip tablets');
    expect(_text(tester, 'task-product-amount'), '3 Pieces');
    expect(find.text('Fertigation'), findsOneWidget);
    // Everyone sees the stock (owner decision 2026-10-16).
    expect(_text(tester, 'task-product-stock'), 'In stock: 2 Pieces');
    expect(find.byKey(const Key('task-product-short')), findsOneWidget);
    // Workers do not see the schedule link.
    expect(find.byKey(const Key('task-from-schedule')), findsNothing);
    expect(find.byKey(const Key('task-result-card')), findsNothing);
    expect(find.byKey(const Key('task-start-button')), findsOneWidget);
  });

  testWidgets('a completed task shows who, when and what was used',
      (tester) async {
    _tall(tester);
    final h = _Harness();
    addTearDown(h.inventory.dispose);
    final taskId = await h.createTask();
    await h.complete(taskId);

    await tester
        .pumpWidget(h.app(taskId, role: FarmRole.owner, viewer: 'manager-id'));
    await tester.pumpAndSettle();

    expect(_text(tester, 'task-result-done'),
        startsWith('Done by Field Worker · '));
    expect(_text(tester, 'task-result-used'), 'Used 2 Pieces');
    expect(_text(tester, 'task-result-short'), 'Short by 1 Pieces');
    expect(find.byKey(const Key('task-result-no-photos')), findsOneWidget);
    // Nothing left to do: no empty Actions card and no empty Evidence card.
    expect(find.text('Actions'), findsNothing);
    expect(find.textContaining('Evidence ('), findsNothing);
    // Managers see the schedule it came from.
    expect(find.byKey(const Key('task-from-schedule')), findsOneWidget);
    expect(find.text('Weekly feed'), findsOneWidget);
    // Activity says who did each step.
    expect(find.textContaining('To: Field Worker'), findsOneWidget);
    expect(find.textContaining('Field Worker · '), findsWidgets);
  });

  testWidgets('the result reads in Arabic', (tester) async {
    _tall(tester);
    final h = _Harness();
    addTearDown(h.inventory.dispose);
    final taskId = await h.createTask();
    await h.complete(taskId);

    await tester.pumpWidget(h.app(
      taskId,
      role: FarmRole.owner,
      viewer: 'manager-id',
      locale: const Locale('ar'),
    ));
    await tester.pumpAndSettle();

    expect(find.text('ما الذي تستخدمه'), findsOneWidget);
    expect(_text(tester, 'task-result-done'),
        startsWith('أنجزها Field Worker · '));
    expect(_text(tester, 'task-result-used'), startsWith('تم استخدام 2 '));
    expect(find.text('من الجدول'), findsOneWidget);
  });

  // COLOR_BY_AND_REVIEW_PLAN.md B5: weed tasks show their follow-ups.
  testWidgets('a weed task shows its follow-ups; managers can stop them',
      (tester) async {
    _tall(tester);
    final h = _Harness();
    addTearDown(h.inventory.dispose);
    final taskId = await h.manager.create(
      const TaskDraft(
        farmId: 'farm-id',
        type: TaskType.harmfulWeedControl,
        title: 'Harmful weeds · Section G (2)',
        assigneeProfileIds: <String>['worker-id'],
      ),
    );
    final stopped = <String>[];
    var chain = const WeedChainInfo(round: 2);

    await tester.pumpWidget(h.app(
      taskId,
      role: FarmRole.agriculturalEngineer,
      viewer: 'manager-id',
      weedChain: (_) async => chain,
      stopWeedChain: (id) async {
        stopped.add(id);
        chain = const WeedChainInfo(round: 2, stoppedReason: 'stopped');
      },
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-weed-follow-ups')), findsOneWidget);
    expect(find.textContaining('Round 2.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('task-weed-stop')));
    await tester.pumpAndSettle();
    expect(stopped, <String>[taskId]);
    expect(find.text('Follow-ups stopped.'), findsOneWidget);
    expect(find.byKey(const Key('task-weed-stop')), findsNothing);

    // Workers see the follow-ups but cannot stop them.
    chain = const WeedChainInfo(round: 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(h.app(
      taskId,
      role: FarmRole.worker,
      viewer: 'worker-id',
      weedChain: (_) async => chain,
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Round 1.'), findsOneWidget);
    expect(find.byKey(const Key('task-weed-stop')), findsNothing);
  });
}
