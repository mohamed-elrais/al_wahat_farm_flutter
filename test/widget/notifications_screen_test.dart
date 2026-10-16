import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/features/notifications/domain/app_notification.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/notifications_controller.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/notifications_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/notification_fakes.dart';

List<AppNotification> _items() => <AppNotification>[
      notification(
        'n1',
        NotificationKind.taskAssigned,
        taskId: 'task-1',
        data: <String, Object?>{
          'title': 'Water row 4',
          'task_type': 'irrigation'
        },
        minute: 30,
      ),
      notification(
        'n2',
        NotificationKind.issueReported,
        treeIssueId: 'issue-1',
        urgent: true,
        data: <String, Object?>{
          'issue_type': 'excess_irrigation',
          'severity': 'urgent',
          'tree_code': 'A-12',
        },
        minute: 20,
      ),
      notification(
        'n3',
        NotificationKind.stockLow,
        inventoryItemId: 'item-1',
        read: true,
        data: <String, Object?>{
          'item_name': 'Urea',
          'quantity': '4.5',
          'unit': 'kilogram',
        },
        minute: 10,
      ),
    ];

Widget _app(NotificationsController controller, {Locale? locale}) =>
    MaterialApp.router(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: GoRouter(
        initialLocation: '/more/notifications',
        routes: <RouteBase>[
          GoRoute(
            path: '/more/notifications',
            builder: (_, __) =>
                Scaffold(body: NotificationsScreen(controller: controller)),
          ),
          GoRoute(
            path: '/tasks/:id',
            builder: (_, state) =>
                Scaffold(body: Text('task:${state.pathParameters['id']}')),
          ),
          GoRoute(
            path: '/home',
            builder: (_, __) => const Scaffold(body: Text('home')),
          ),
        ],
      ),
    );

void main() {
  testWidgets('lists notifications as readable lines and opens them',
      (tester) async {
    final repo = FakeNotificationRepository(_items());
    final controller = NotificationsController(repository: repo);
    addTearDown(controller.dispose);
    await controller.load();

    await tester.pumpWidget(_app(controller));
    await tester.pumpAndSettle();

    expect(find.text('New task: Water row 4'), findsOneWidget);
    expect(find.text('New issue: Too much water · tree A-12'), findsOneWidget);
    expect(find.text('Low stock: Urea · 4.5 Kilograms left'), findsOneWidget);
    expect(find.byKey(const Key('notification-unread-n1')), findsOneWidget);
    expect(find.byKey(const Key('notification-unread-n3')), findsNothing);

    await tester.tap(find.byKey(const Key('notification-n1')));
    await tester.pumpAndSettle();
    expect(find.text('task:task-1'), findsOneWidget);
    expect(repo.markReadCalls.single, <String>['n1']);
    expect(controller.unreadCount, 1);
  });

  testWidgets('mark all as read clears the dots', (tester) async {
    final repo = FakeNotificationRepository(_items());
    final controller = NotificationsController(repository: repo);
    addTearDown(controller.dispose);
    await controller.load();

    await tester.pumpWidget(_app(controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notifications-mark-all')));
    await tester.pumpAndSettle();

    expect(controller.unreadCount, 0);
    expect(find.byKey(const Key('notifications-mark-all')), findsNothing);
  });

  testWidgets('reads in Arabic, and says when there is nothing new',
      (tester) async {
    final controller = NotificationsController(
        repository: FakeNotificationRepository(_items()));
    addTearDown(controller.dispose);
    await controller.load();
    await tester.pumpWidget(_app(controller, locale: const Locale('ar')));
    await tester.pumpAndSettle();
    expect(find.text('مهمة جديدة: Water row 4'), findsOneWidget);

    final empty =
        NotificationsController(repository: FakeNotificationRepository());
    addTearDown(empty.dispose);
    await empty.load();
    await tester.pumpWidget(_app(empty));
    await tester.pumpAndSettle();
    expect(find.text('Nothing new.'), findsOneWidget);
  });
}
