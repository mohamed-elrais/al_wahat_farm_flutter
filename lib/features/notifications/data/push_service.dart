import 'dart:convert';

import 'package:al_wahat_farm_flutter/core/web/web_platform.dart' as web;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// This device's browser push (web/push_client.js); a fake in tests.
abstract interface class PushPlatform {
  /// 'default', 'granted', 'denied' or 'unsupported'.
  String permission();
  bool get isIos;
  bool get isStandalone;

  /// Asks and subscribes; JSON `{"permission", "subscription"}` or null.
  Future<String?> subscribe(String publicKey);

  /// The existing subscription as JSON, or null.
  Future<String?> current();

  /// The number on the installed app's icon.
  void setBadge(int count);
}

class WebPushPlatform implements PushPlatform {
  const WebPushPlatform();

  @override
  String permission() => kIsWeb ? web.webPushPermission() : 'unsupported';

  @override
  bool get isIos => web.isIos();

  @override
  bool get isStandalone => web.isStandalone();

  @override
  Future<String?> subscribe(String publicKey) =>
      web.webPushSubscribe(publicKey);

  @override
  Future<String?> current() => web.webPushCurrentSubscription();

  @override
  void setBadge(int count) => web.setAppBadge(count);
}

/// A browser push subscription: where to send and the keys to encrypt with.
class PushSubscriptionKeys {
  const PushSubscriptionKeys({
    required this.endpoint,
    required this.p256dh,
    required this.auth,
  });

  final String endpoint;
  final String p256dh;
  final String auth;

  /// From `PushSubscription.toJSON()`; null when a field is missing.
  static PushSubscriptionKeys? fromJson(Object? json) {
    if (json is! Map) return null;
    final keys = json['keys'];
    final endpoint = json['endpoint'];
    if (keys is! Map || endpoint is! String) return null;
    final p256dh = keys['p256dh'];
    final auth = keys['auth'];
    if (p256dh is! String || auth is! String) return null;
    return PushSubscriptionKeys(endpoint: endpoint, p256dh: p256dh, auth: auth);
  }

  static PushSubscriptionKeys? fromJsonString(String? raw) {
    if (raw == null) return null;
    try {
      return fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }
}

/// Saves subscriptions in the database (`push_subscriptions`).
abstract interface class PushRepository {
  /// The VAPID public key browsers subscribe with.
  Future<String?> publicKey();

  Future<void> save(
    PushSubscriptionKeys subscription, {
    required String language,
    String? userAgent,
  });
}

class SupabasePushRepository implements PushRepository {
  SupabasePushRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<String?> publicKey() async =>
      await _client.rpc<Object?>('push_public_key') as String?;

  @override
  Future<void> save(
    PushSubscriptionKeys subscription, {
    required String language,
    String? userAgent,
  }) async {
    await _client.rpc<Object?>(
      'save_push_subscription',
      params: <String, Object?>{
        'p_endpoint': subscription.endpoint,
        'p_p256dh': subscription.p256dh,
        'p_auth': subscription.auth,
        'p_language': language,
        'p_user_agent': userAgent,
      },
    );
  }
}
