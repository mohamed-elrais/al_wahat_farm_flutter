import 'dart:convert';

import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/dashboard_attention.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/owner_dashboard.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/presentation/dashboard_controller.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/schedules/domain/schedule_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/dashboard_fakes.dart';

void main() {
  group('OwnerDashboard.fromJson', () {
    final dashboard = OwnerDashboard.fromJson(dashboardJson());

    test('reads every card', () {
      expect(dashboard.attention.overdueTasks, 5);
      expect(dashboard.attention.lowStock.single.minimumStock, 12);
      expect(dashboard.today.people, hasLength(2));
      expect(dashboard.coverage.share, 0.25);
      expect(dashboard.coverage.issueRate, closeTo(0.1, 0.0001));
      expect(dashboard.issues.bySeverity[IssueSeverity.medium], 10);
      expect(dashboard.focus.single.lineProblem, isTrue);
      expect(dashboard.focus.single.mainType,
          TreeIssueType.insufficientIrrigation);
      expect(dashboard.period.onTimeShare, 0.75);
      expect(dashboard.period.weeks.last.open, 33);
      expect(dashboard.coming.last.type, OperationPlanType.fertilization);
      expect(dashboard.coming.last.stockShort, isTrue);
    });

    test('the retired dripper type counts with the current one', () {
      expect(dashboard.issues.byType.first.key, TreeIssueType.harmfulWeed);
      final dripper = dashboard.issues.byType
          .firstWhere((entry) => entry.key == TreeIssueType.dripperProblem);
      expect(dripper.value, 8);
    });

    test('a person with work today and nothing recorded has not started', () {
      expect(dashboard.today.people.first.notStartedToday, isFalse);
      expect(dashboard.today.people.last.notStartedToday, isTrue);
    });

    test('a section with nothing checked recently is "not checked"', () {
      expect(dashboard.coverage.sectionById('section-a')!.notChecked, isFalse);
      expect(dashboard.coverage.sectionById('section-b')!.notChecked, isTrue);
      expect(dashboard.coverage.sectionById('section-b')!.issueRate, isNull);
    });

    test('missing parts parse as empty', () {
      final empty = OwnerDashboard.fromJson(const <String, Object?>{});
      expect(empty.focus, isEmpty);
      expect(empty.today.total, 0);
      expect(empty.coverage.issueRate, isNull);
    });

    test('zone codes shorten to submain and valve', () {
      expect(shortZoneCode('IRR-ZCV-B-SM01-05'), 'SM01-05');
      expect(shortZoneCode('Zone X'), 'Zone X');
    });
  });

  group('attentionItems', () {
    test('worst first, each with the screen that settles it', () {
      final items = attentionItems(OwnerDashboard.fromJson(dashboardJson()));
      expect(items.map((item) => item.kind), <AttentionKind>[
        AttentionKind.urgentIssues,
        AttentionKind.tasksToReview,
        AttentionKind.overdueTasks,
        AttentionKind.notStarted,
        AttentionKind.unfinishedInspection,
        AttentionKind.issuesToConfirm,
        AttentionKind.issuesWithoutTask,
        AttentionKind.lowStock,
        AttentionKind.noMinimums,
      ]);
      expect(items.first.route, '/issues?severity=urgent');
      expect(items[3].route, '/tasks?person=worker-2');
      expect(items[3].name, 'Saghir Worker');
      expect(items[4].route, '/tasks/task-c');
      expect(items[4].detail, '1 / 185');
      expect(items[6].route, '/issues?status=open&assigned=no');
      expect(items[7].detail, '8 / 12');
      expect(items.last.isInfo, isTrue);
    });

    test('nobody is flagged before 10:00', () {
      final items = attentionItems(
          OwnerDashboard.fromJson(dashboardJson(afterCutoff: false)));
      expect(items.map((item) => item.kind),
          isNot(contains(AttentionKind.notStarted)));
    });

    test('issue links keep the section filter', () {
      final items = attentionItems(
          OwnerDashboard.fromJson(dashboardJson(sectionId: 'section-a')));
      expect(items.first.route, '/issues?severity=urgent&section=section-a');
    });

    test('nothing to do leaves out the line', () {
      final items =
          attentionItems(OwnerDashboard.fromJson(dashboardJson(urgent: 0)));
      expect(items.map((item) => item.kind),
          isNot(contains(AttentionKind.urgentIssues)));
    });
  });

  group('DashboardController', () {
    test('loads, caches, and reopens from the cache when offline', () async {
      final cache = InMemoryCacheStore();
      final repository = FakeDashboardRepository();
      final controller = DashboardController(
        repository: repository,
        farmId: 'farm',
        cache: cache,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.status, DashboardStatus.ready);
      expect(controller.isStale, isFalse);
      expect(await cache.read('${privateCachePrefix}dashboard:farm:all:7'),
          isNotNull);

      repository.failure = const OperationFailure(
          OperationFailureKind.offline, 'offline');
      final reopened = DashboardController(
        repository: repository,
        farmId: 'farm',
        cache: cache,
      );
      addTearDown(reopened.dispose);
      await reopened.load();
      expect(reopened.status, DashboardStatus.ready);
      expect(reopened.isStale, isTrue);
      expect(reopened.dashboard!.attention.overdueTasks, 5);
    });

    test('a first load that fails with no cache is a failure', () async {
      final repository = FakeDashboardRepository()
        ..failure = const OperationFailure(
            OperationFailureKind.offline, 'offline');
      final controller =
          DashboardController(repository: repository, farmId: 'farm');
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.status, DashboardStatus.failure);
    });

    test('the section and period filters reach the database', () async {
      final repository = FakeDashboardRepository();
      final controller =
          DashboardController(repository: repository, farmId: 'farm');
      addTearDown(controller.dispose);
      await controller.load();
      await controller.setSection('section-a');
      expect(repository.lastSectionId, 'section-a');
      expect(controller.dashboard!.sectionId, 'section-a');
      await controller.setPeriod(30);
      expect(repository.lastPeriod, 30);
      expect(controller.periodDays, 30);
    });

    test('a corrupt cache is ignored', () async {
      final cache = InMemoryCacheStore();
      await cache.write('${privateCachePrefix}dashboard:farm:all:7', 'nope');
      final controller = DashboardController(
        repository: FakeDashboardRepository(),
        farmId: 'farm',
        cache: cache,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.status, DashboardStatus.ready);
      expect(jsonDecode((await cache.read(
              '${privateCachePrefix}dashboard:farm:all:7'))!) is Map,
          isTrue);
    });
  });
}
