import 'package:al_wahat_farm_flutter/features/issues/data/issue_workspace_repository.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/issue_workspace.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/issue_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/features/tasks/data/task_repository.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_filter.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_workspace_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('task links', () {
    final today = DateTime(2026, 10, 17);

    FarmTask task(
      String id,
      TaskStatus status, {
      DateTime? day,
      List<String> assignees = const <String>[],
    }) =>
        FarmTask.fromJson(<String, Object?>{
          'id': id,
          'farm_id': 'farm',
          'task_type': 'general',
          'title': id,
          'priority': 'medium',
          'status': status.wireValue,
          'scheduled_for': day?.toIso8601String(),
          'instructions': <String, Object?>{},
          'requires_engineer_review': false,
          'created_by_profile_id': 'owner',
          'created_at': '2026-10-01T08:00:00Z',
          'updated_at': '2026-10-01T08:00:00Z',
          'task_assignments': <Object?>[
            for (final person in assignees)
              <String, Object?>{
                'assignee_profile_id': person,
                'is_active': true,
              },
            <String, Object?>{
              'assignee_profile_id': 'removed',
              'is_active': false,
            },
          ],
        });

    late TaskWorkspaceController controller;

    setUp(() async {
      controller = TaskWorkspaceController(
        repository: _Tasks(<FarmTask>[
          task('late', TaskStatus.assigned,
              day: DateTime(2026, 10, 14), assignees: <String>['hassan']),
          task('late-done', TaskStatus.completed,
              day: DateTime(2026, 10, 14), assignees: <String>['hassan']),
          task('review', TaskStatus.needsEngineerReview,
              day: DateTime(2026, 10, 10), assignees: <String>['saghir']),
          task('nobody', TaskStatus.draft, day: DateTime(2026, 10, 20)),
          task('working', TaskStatus.inProgress,
              day: today, assignees: <String>['saghir']),
          task('done-today', TaskStatus.completed,
              day: today, assignees: <String>['hassan']),
        ]),
        farmId: 'farm',
      );
      await controller.load();
    });

    tearDown(() => controller.dispose());

    List<String> ids(String link) => controller
        .tasksFor(
          TaskFilter.fromQuery(Uri.parse(link).queryParameters),
          today: today,
        )
        .map((task) => task.id)
        .toList();

    test('the list carries active assignees only', () {
      expect(controller.taskById('late')!.assigneeIds, <String>['hassan']);
      final cached = FarmTask.fromJson(controller.taskById('late')!.toJson());
      expect(cached.assigneeIds, <String>['hassan']);
    });

    test('overdue: open and before today; waiting for review is not', () {
      expect(
          ids('/tasks?status=new,in_progress&date=overdue'), <String>['late']);
      expect(ids('/tasks?date=overdue'), <String>['late']);
    });

    test('review, unassigned and in progress', () {
      expect(ids('/tasks?status=review'), <String>['review']);
      expect(
          ids('/tasks?status=new,in_progress&person=none'), <String>['nobody']);
      expect(ids('/tasks?status=in_progress'), <String>['working']);
    });

    test('the older focus links still open the same lists', () {
      expect(ids('/tasks?focus=overdue'), <String>['late']);
      expect(ids('/tasks?focus=review'), <String>['review']);
      expect(ids('/tasks?focus=unassigned'), <String>['nobody']);
      expect(ids('/tasks?focus=in_progress'), <String>['working']);
    });

    test('a person: their open work, oldest date first', () {
      expect(ids('/tasks?person=hassan'), <String>['late']);
      expect(ids('/tasks?person=saghir'), <String>['review', 'working']);
      expect(ids('/tasks?person=saghir&date=overdue'), isEmpty);
      expect(ids('/tasks?person=hassan&status=done'),
          <String>['done-today', 'late-done']);
    });

    test('every dashboard task link opens a filtered list', () {
      for (final link in <String>[
        '/tasks?status=new,in_progress&date=overdue',
        '/tasks?status=new,in_progress&person=none',
        '/tasks?status=in_progress',
      ]) {
        final filter = TaskFilter.fromQuery(Uri.parse(link).queryParameters);
        expect(filter.isDefault, isFalse, reason: link);
        expect(filter.location, link);
      }
    });
  });

  group('issue links', () {
    test('reads the query, ignoring unknown values', () {
      expect(IssueLink.fromQuery(const <String, String>{}), isNull);
      expect(
        IssueLink.fromQuery(const <String, String>{
          'severity': 'urgent',
          'status': 'in_review',
          'zone': 'zone-1',
          'assigned': 'no',
        }),
        const IssueLink(
          severity: IssueSeverity.urgent,
          status: TreeIssueStatus.inReview,
          zoneId: 'zone-1',
          unassigned: true,
        ),
      );
      expect(
        IssueLink.fromQuery(const <String, String>{'severity': 'huge'}),
        isNull,
      );
    });

    test('a zone link shows only that zone, replacing other filters', () async {
      final controller = IssueWorkspaceController(
        farmId: 'farm',
        isManager: true,
        repository: _Issues(<TreeIssueSummary>[
          _issue('in-zone', 'tree-1', IssueSeverity.low),
          _issue('other-zone', 'tree-9', IssueSeverity.low),
          _issue('urgent-in-zone', 'tree-2', IssueSeverity.urgent),
        ]),
      );
      addTearDown(controller.dispose);
      await controller.load();
      await controller.setType(TreeIssueType.harmfulWeed);

      controller.applyLink(
        const IssueLink(zoneId: 'zone-1'),
        zoneTreeIds: const <String>{'tree-1', 'tree-2'},
      );
      expect(controller.typeFilter, isNull);
      expect(controller.issues.map((issue) => issue.id),
          <String>['in-zone', 'urgent-in-zone']);

      controller.applyLink(
        const IssueLink(zoneId: 'zone-1', severity: IssueSeverity.urgent),
        zoneTreeIds: const <String>{'tree-1', 'tree-2'},
      );
      expect(controller.issues.map((issue) => issue.id),
          <String>['urgent-in-zone']);

      controller.clearZone();
      expect(controller.zoneFilter, isNull);
      expect(controller.issues, hasLength(1));
    });
  });
}

TreeIssueSummary _issue(String id, String treeId, IssueSeverity severity) =>
    TreeIssueSummary(
      id: id,
      farmId: 'farm',
      treeId: treeId,
      treeCode: treeId,
      sectionId: 'section',
      sectionCode: 'A',
      type: TreeIssueType.dripperProblem,
      severity: severity,
      status: TreeIssueStatus.open,
      reportedAt: DateTime(2026, 10, 1),
      activeIssueCount: 1,
      isClaimed: false,
      claimedByCurrentUser: false,
      canViewDetails: true,
    );

class _Tasks implements TaskRepository {
  _Tasks(this.tasks);

  final List<FarmTask> tasks;

  @override
  Future<List<FarmTask>> listForFarm(String farmId) async => tasks;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Issues implements IssueWorkspaceRepository {
  _Issues(this.issues);

  final List<TreeIssueSummary> issues;

  @override
  Future<List<TreeIssueSummary>> listManagerIssues(String farmId) async =>
      issues;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
