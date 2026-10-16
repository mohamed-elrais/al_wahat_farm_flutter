import 'package:al_wahat_farm_flutter/features/notifications/domain/app_notification.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/notifications_controller.dart';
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
    expect(notification('e', NotificationKind.dailySummary).route, isNull);
    expect(
        NotificationKind.fromJson('something_new'), NotificationKind.unknown);
  });
}
