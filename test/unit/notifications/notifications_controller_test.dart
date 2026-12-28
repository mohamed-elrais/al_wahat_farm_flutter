import 'package:al_wahat_farm_flutter/features/notifications/domain/app_notification.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/notifications_controller.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/notifications_screen.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations_ar.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/notification_fakes.dart';

void main() {
  test('counts unread, marks one and all read', () async {
    final repo = FakeNotificationRepository(<AppNotification>[
      notification('a', NotificationKind.taskAssigned, taskId: 't1'),
      notification('b', NotificationKind.stockLow, inventoryItemId: 'i1'),
      notification('c', NotificationKind.dailyTasks, read: true),
    ]);
    final controller = NotificationsController(repository: repo);
    addTearDown(controller.dispose);

    await controller.load();
    expect(controller.status, NotificationsStatus.ready);
    expect(controller.unreadCount, 2);

    await controller.markRead(controller.items.first);
    expect(controller.unreadCount, 1);
    expect(repo.markReadCalls.single, <String>['a']);

    await controller.markAllRead();
    expect(controller.unreadCount, 0);
    expect(repo.markReadCalls.last, isNull);
  });

  test('offline it shows the cached list', () async {
    final cache = MemoryCacheStore();
    final repo = FakeNotificationRepository(<AppNotification>[
      notification('a', NotificationKind.taskReturned, taskId: 't1'),
    ]);
    final first = NotificationsController(repository: repo, cache: cache);
    await first.load();
    await Future<void>.delayed(Duration.zero); // cache write
    first.dispose();

    repo.failList = true;
    final second = NotificationsController(repository: repo, cache: cache);
    addTearDown(second.dispose);
    await second.load();

    expect(second.status, NotificationsStatus.ready);
    expect(second.items.single.id, 'a');
    expect(second.unreadCount, 1);
  });

  test('a first load that fails with nothing cached is a failure', () async {
    final controller = NotificationsController(
      repository: FakeNotificationRepository()..failList = true,
    );
    addTearDown(controller.dispose);
    await controller.load();
    expect(controller.status, NotificationsStatus.failure);
  });

  test('the language is saved once per change', () async {
    final repo = FakeNotificationRepository();
    final controller = NotificationsController(repository: repo);
    addTearDown(controller.dispose);

    await controller.syncLanguage('ar');
    await controller.syncLanguage('ar');
    await controller.syncLanguage('en');
    expect(repo.languages, <String>['ar', 'en']);
  });

  test('each kind opens the right place', () {
    expect(notification('a', NotificationKind.taskAssigned, taskId: 't').route,
        '/tasks/t');
    expect(
        notification('b', NotificationKind.issueReported, treeIssueId: 'i')
            .route,
        '/issues/i');
    expect(
        notification('c', NotificationKind.stockLow, inventoryItemId: 'p')
            .route,
        '/more/inventory/item/p');
    expect(notification('d', NotificationKind.dailyTasks).route, '/tasks');
    expect(notification('e', NotificationKind.dailySummary).route, '/home');
    expect(
        NotificationKind.fromJson('something_new'), NotificationKind.unknown);
  });

  test("managers' alerts open what settles them", () {
    for (final kind in <String>[
      'people_not_started',
      'issues_unhandled',
      'line_problem',
      'sections_not_checked',
    ]) {
      expect(NotificationKind.fromJson(kind).wireValue, kind);
    }
    expect(notification('a', NotificationKind.peopleNotStarted).route,
        '/home');
    expect(
      notification('b', NotificationKind.issuesUnhandled,
          data: const <String, Object?>{'count': 7, 'urgent': 5}).route,
      '/issues?severity=urgent',
    );
    expect(
      notification('c', NotificationKind.issuesUnhandled,
          data: const <String, Object?>{'count': 2, 'urgent': 0}).route,
      '/issues?severity=high',
    );
    expect(
      notification('d', NotificationKind.lineProblem,
          data: const <String, Object?>{'zone_id': 'z1'}).route,
      '/issues?zone=z1',
    );
    expect(notification('e', NotificationKind.sectionsNotChecked).route,
        '/tasks/create-inspection');
  });

  test('the alerts read in both languages', () {
    final en = AppLocalizationsEn();
    final ar = AppLocalizationsAr();
    final summary = notification('a', NotificationKind.dailySummary,
        data: const <String, Object?>{
          'completed': 3,
          'issues': 1,
          'review': 0,
          'overdue': 4,
        });
    expect(notificationLine(en, summary),
        'Today: 3 done · 1 new issues · 0 waiting for review · 4 overdue');
    final line = notification('b', NotificationKind.lineProblem,
        data: const <String, Object?>{
          'zone': 'B · SM01-05',
          'water_trees': 6,
          'trees': 20,
        });
    expect(notificationLine(en, line),
        'Irrigation line problem in B · SM01-05: 6 of 20 trees have water '
        'problems');
    expect(notificationLine(ar, line), contains('B · SM01-05'));
    expect(
      notificationLine(
          en,
          notification('c', NotificationKind.sectionsNotChecked,
              data: const <String, Object?>{'codes': 'C, D'})),
      'Not inspected in 14 days: Sections C, D',
    );
  });

  test('the voice summary reads in both languages and opens nothing', () {
    final summary = notification('v', NotificationKind.voiceSummary,
        data: const <String, Object?>{
          'changes': 1,
          'requests': 2,
          'people': 1,
          'details': 'TESTWorker: 2 طلب، 1 تغيير\n- سحب ٣ كوع TEST من المخزن.',
        });
    expect(NotificationKind.fromJson('voice_summary'),
        NotificationKind.voiceSummary);
    expect(NotificationKind.voiceSummary.wireValue, 'voice_summary');
    expect(notificationLine(AppLocalizationsEn(), summary),
        'Voice assistant today: 1 changes · 2 requests');
    expect(notificationLine(AppLocalizationsAr(), summary),
        'المساعد الصوتي النهارده: 1 تغيير · 2 طلب');
    expect(summary.route, isNull);
  });
}
