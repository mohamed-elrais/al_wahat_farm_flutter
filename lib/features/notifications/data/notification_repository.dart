import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/features/notifications/domain/app_notification.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class NotificationRepository {
  /// The person's newest notifications (row level security limits the
  /// rows to their own).
  Future<List<AppNotification>> list({int limit = 50});

  /// Marks [ids] read, or every unread one when [ids] is null.
  Future<void> markRead([List<String>? ids]);

  /// Saves the app language, so pushes are written in it.
  Future<void> setLanguage(String languageCode);
}

class SupabaseNotificationRepository implements NotificationRepository {
  SupabaseNotificationRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<AppNotification>> list({int limit = 50}) => _guard(() async {
        final rows = await _client
            .from('notifications')
            .select(AppNotification.columns)
            .order('created_at', ascending: false)
            .limit(limit);
        return rows.map(AppNotification.fromJson).toList(growable: false);
      });

  @override
  Future<void> markRead([List<String>? ids]) => _guard(() async {
        await _client.rpc<Object?>(
          'mark_notifications_read',
          params: <String, Object?>{'p_ids': ids},
        );
      });

  @override
  Future<void> setLanguage(String languageCode) => _guard(() async {
        await _client.rpc<Object?>(
          'set_preferred_language',
          params: <String, Object?>{'p_language': languageCode},
        );
      });
}

Future<T> _guard<T>(Future<T> Function() operation) async {
  try {
    return await operation();
  } on PostgrestException catch (error) {
    throw OperationFailure(
      error.code == '42501'
          ? OperationFailureKind.authorization
          : OperationFailureKind.unexpected,
      'Notifications could not be loaded.',
      cause: error,
    );
  }
}
