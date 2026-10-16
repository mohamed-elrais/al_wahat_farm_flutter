import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/features/notifications/data/notification_repository.dart';
import 'package:al_wahat_farm_flutter/features/notifications/domain/app_notification.dart';

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository([List<AppNotification>? items])
      : items = items ?? <AppNotification>[];

  List<AppNotification> items;
  bool failList = false;
  final List<List<String>?> markReadCalls = <List<String>?>[];
  final List<String> languages = <String>[];

  @override
  Future<List<AppNotification>> list({int limit = 50}) async {
    if (failList) {
      throw const OperationFailure(
        OperationFailureKind.offline,
        'Notifications could not be loaded.',
      );
    }
    return List<AppNotification>.of(items);
  }

  @override
  Future<void> markRead([List<String>? ids]) async {
    markReadCalls.add(ids);
    final now = DateTime.utc(2026, 10, 16, 12);
    items = <AppNotification>[
      for (final item in items)
        ids == null || ids.contains(item.id) ? item.markedRead(now) : item,
    ];
  }

  @override
  Future<void> setLanguage(String languageCode) async =>
      languages.add(languageCode);
}

class MemoryCacheStore implements LocalCacheStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);

  @override
  Future<void> removeWithPrefix(String prefix) async =>
      values.removeWhere((key, _) => key.startsWith(prefix));
}

AppNotification notification(
  String id,
  NotificationKind kind, {
  Map<String, Object?> data = const <String, Object?>{},
  String? taskId,
  String? treeIssueId,
  String? inventoryItemId,
  bool read = false,
  bool urgent = false,
  int minute = 0,
}) =>
    AppNotification(
      id: id,
      kind: kind,
      data: data,
      taskId: taskId,
      treeIssueId: treeIssueId,
      inventoryItemId: inventoryItemId,
      urgent: urgent,
      createdAt: DateTime.utc(2026, 10, 16, 9, minute),
      readAt: read ? DateTime.utc(2026, 10, 16, 10) : null,
    );
