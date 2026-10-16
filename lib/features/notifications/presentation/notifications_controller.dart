import 'dart:async';
import 'dart:convert';

import 'package:al_wahat_farm_flutter/core/app_services.dart';
import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/core/platform/app_foreground.dart';
import 'package:al_wahat_farm_flutter/features/notifications/data/notification_repository.dart';
import 'package:al_wahat_farm_flutter/features/notifications/data/push_service.dart';
import 'package:al_wahat_farm_flutter/features/notifications/domain/app_notification.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/push_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum NotificationsStatus { idle, loading, ready, failure }

/// The person's inbox: the list, the unread count for the bell, and marking
/// read. The last list is cached, so the bell still works offline.
class NotificationsController extends ChangeNotifier {
  NotificationsController({
    required NotificationRepository repository,
    LocalCacheStore? cache,
    String cacheKey = '${privateCachePrefix}notifications',
    DateTime Function()? clock,
  })  : _repository = repository,
        _cache = cache,
        _cacheKey = cacheKey,
        _clock = clock ?? DateTime.now;

  final NotificationRepository _repository;
  final LocalCacheStore? _cache;
  final String _cacheKey;
  final DateTime Function() _clock;

  NotificationsStatus _status = NotificationsStatus.idle;
  List<AppNotification> _items = const <AppNotification>[];
  String? _language;
  bool _loading = false;
  bool _disposed = false;

  NotificationsStatus get status => _status;
  List<AppNotification> get items => _items;
  int get unreadCount => _items.where((item) => !item.isRead).length;

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    if (_status == NotificationsStatus.idle) {
      _status = NotificationsStatus.loading;
      _notify();
      await _readCache();
    }
    try {
      _items = await _repository.list();
      _status = NotificationsStatus.ready;
      unawaited(_writeCache());
    } catch (_) {
      // Keep what is shown (cached or last loaded); only an empty first
      // load is a failure.
      if (_items.isEmpty) _status = NotificationsStatus.failure;
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead) return;
    final now = _clock();
    _items = <AppNotification>[
      for (final item in _items)
        item.id == notification.id ? item.markedRead(now) : item,
    ];
    _notify();
    unawaited(_writeCache());
    try {
      await _repository.markRead(<String>[notification.id]);
    } catch (_) {
      // The next load shows it unread again; nothing else to do.
    }
  }

  Future<void> markAllRead() async {
    if (unreadCount == 0) return;
    final now = _clock();
    _items = <AppNotification>[
      for (final item in _items) item.markedRead(now),
    ];
    _notify();
    unawaited(_writeCache());
    try {
      await _repository.markRead();
    } catch (_) {
      // As above.
    }
  }

  /// Saves the app language once per change, so pushes match it.
  Future<void> syncLanguage(String languageCode) async {
    if (languageCode == _language) return;
    _language = languageCode;
    try {
      await _repository.setLanguage(languageCode);
    } catch (_) {
      _language = null; // try again next time
    }
  }

  Future<void> _readCache() async {
    final cache = _cache;
    if (cache == null) return;
    try {
      final raw = await cache.read(_cacheKey);
      if (raw == null) return;
      _items = (jsonDecode(raw) as List<Object?>)
          .map((row) =>
              AppNotification.fromJson(Map<String, Object?>.from(row! as Map)))
          .toList(growable: false);
      if (_items.isNotEmpty) _status = NotificationsStatus.ready;
    } catch (_) {
      // A corrupt cache is replaced by the next successful load.
    }
  }

  Future<void> _writeCache() async {
    final cache = _cache;
    if (cache == null) return;
    try {
      await cache.write(
        _cacheKey,
        jsonEncode(_items.map((item) => item.toJson()).toList()),
      );
    } catch (_) {
      // Caching is best effort.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class NotificationsScope extends InheritedNotifier<NotificationsController> {
  const NotificationsScope({
    required NotificationsController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static NotificationsController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<NotificationsScope>()
      ?.notifier;
}

/// Owns the signed-in person's [NotificationsController]: loads it, refreshes
/// it every few minutes and whenever the app comes back to the front, and
/// keeps the saved language in step with the app's.
class NotificationsProvider extends StatefulWidget {
  const NotificationsProvider({
    required this.child,
    this.controller,
    this.push,
    this.refreshEvery = const Duration(minutes: 2),
    this.foreground,
    super.key,
  });

  final Widget child;

  /// Injected in tests; otherwise a Supabase-backed one is created.
  final NotificationsController? controller;

  /// Injected in tests; otherwise created on the web (pushes need a
  /// browser).
  final PushController? push;
  final Duration? refreshEvery;
  final Stream<void>? foreground;

  @override
  State<NotificationsProvider> createState() => _NotificationsProviderState();
}

class _NotificationsProviderState extends State<NotificationsProvider> {
  NotificationsController? _controller;
  bool _owns = false;
  PushController? _push;
  bool _ownsPush = false;
  Timer? _timer;
  StreamSubscription<void>? _foreground;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller == null) {
      final injected = widget.controller;
      if (injected != null) {
        _controller = injected;
      } else {
        try {
          final client = Supabase.instance.client;
          final userId = client.auth.currentUser?.id ?? 'unknown';
          _controller = NotificationsController(
            repository: SupabaseNotificationRepository(client),
            cache: AppServicesScope.maybeOf(context)?.cacheStore,
            cacheKey: '${privateCachePrefix}notifications:$userId',
          );
          _owns = true;
        } catch (_) {
          _controller = null; // Supabase not initialized (tests)
        }
      }
      _push = widget.push;
      if (_push == null && kIsWeb) {
        try {
          _push = PushController(
            platform: const WebPushPlatform(),
            repository: SupabasePushRepository(Supabase.instance.client),
          );
          _ownsPush = true;
        } catch (_) {
          _push = null;
        }
      }
      final controller = _controller;
      if (controller != null) {
        controller.addListener(_showBadge);
        unawaited(controller.load());
        final every = widget.refreshEvery;
        if (every != null) {
          _timer = Timer.periodic(every, (_) => controller.load());
        }
        _foreground = (widget.foreground ?? appForegroundEvents())
            .listen((_) => controller.load());
      }
    }
    final languageCode = Localizations.maybeLocaleOf(context)?.languageCode;
    if (languageCode == 'en' || languageCode == 'ar') {
      unawaited(_controller?.syncLanguage(languageCode!));
      final push = _push;
      if (push != null) {
        if (!_pushStarted) {
          _pushStarted = true;
          unawaited(push.start(languageCode!));
        } else {
          push.setLanguage(languageCode!);
        }
      }
    }
  }

  bool _pushStarted = false;

  /// The unread count on the installed app's icon.
  void _showBadge() => _push?.setBadge(_controller?.unreadCount ?? 0);

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_foreground?.cancel());
    _controller?.removeListener(_showBadge);
    if (_owns) _controller?.dispose();
    if (_ownsPush) _push?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final push = _push;
    Widget child = widget.child;
    if (push != null) child = PushScope(controller: push, child: child);
    if (controller == null) return child;
    return NotificationsScope(controller: controller, child: child);
  }
}
