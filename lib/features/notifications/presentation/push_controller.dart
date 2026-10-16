import 'dart:async';
import 'dart:convert';

import 'package:al_wahat_farm_flutter/features/notifications/data/push_service.dart';
import 'package:flutter/widgets.dart';

enum PushState {
  /// This browser cannot receive pushes (or a native build).
  unsupported,

  /// iPhone in a Safari tab: pushes only work from the home-screen app.
  needsInstall,

  /// Can be turned on with a tap.
  off,

  /// Asking the person / saving the subscription.
  working,

  /// Turned off in the phone's settings; only the person can change it.
  denied,

  /// Pushes arrive on this device.
  on,

  /// The last attempt failed; the button stays to try again.
  failed,
}

/// Turns push on for this device and keeps its subscription saved
/// (NOTIFICATIONS_PLAN.md, layer 2).
class PushController extends ChangeNotifier {
  PushController({
    required PushPlatform platform,
    required PushRepository repository,
    String? userAgent,
  })  : _platform = platform,
        _repository = repository,
        _userAgent = userAgent;

  final PushPlatform _platform;
  final PushRepository _repository;
  final String? _userAgent;

  PushState _state = PushState.unsupported;
  String? _publicKey;
  String _language = 'ar';
  bool _disposed = false;

  PushState get state => _state;

  /// Reads the device's permission. When pushes are already on, saves the
  /// subscription again so the database has it (and the current language).
  Future<void> start(String language) async {
    _language = language;
    final permission = _platform.permission();
    if (permission == 'unsupported') {
      _set(_platform.isIos && !_platform.isStandalone
          ? PushState.needsInstall
          : PushState.unsupported);
      return;
    }
    if (permission == 'denied') {
      _set(PushState.denied);
      return;
    }
    if (permission == 'granted') {
      final keys =
          PushSubscriptionKeys.fromJsonString(await _platform.current());
      if (keys != null) {
        _set(PushState.on);
        unawaited(_save(keys));
        return;
      }
    }
    _set(PushState.off);
    // Fetched now so a tap can ask for permission straight away.
    try {
      _publicKey ??= await _repository.publicKey();
    } catch (_) {
      // Fetched again on the tap.
    }
  }

  /// Keeps the saved language in step with the app's.
  void setLanguage(String language) {
    if (language == _language) return;
    _language = language;
    if (_state == PushState.on) {
      unawaited(_platform.current().then((raw) async {
        final keys = PushSubscriptionKeys.fromJsonString(raw);
        if (keys != null) await _save(keys);
      }));
    }
  }

  /// Call straight from the button's tap: iPhone only shows the permission
  /// question inside a tap, so nothing is awaited before asking.
  Future<void> turnOn() async {
    final key = _publicKey;
    if (key == null) {
      _set(PushState.working);
      try {
        _publicKey = await _repository.publicKey();
      } catch (_) {
        _publicKey = null;
      }
      // The tap has passed; the person taps again once the key is here.
      _set(_publicKey == null ? PushState.failed : PushState.off);
      return;
    }
    final asking = _platform.subscribe(key);
    _set(PushState.working);
    try {
      final raw = await asking;
      final result = raw == null ? null : jsonDecode(raw);
      final permission = result is Map ? result['permission'] : null;
      if (permission == 'denied') {
        _set(PushState.denied);
        return;
      }
      final keys = result is Map
          ? PushSubscriptionKeys.fromJson(result['subscription'])
          : null;
      if (keys == null) {
        _set(PushState.failed);
        return;
      }
      await _save(keys);
      _set(PushState.on);
    } catch (_) {
      _set(PushState.failed);
    }
  }

  void setBadge(int count) => _platform.setBadge(count);

  Future<void> _save(PushSubscriptionKeys keys) async {
    try {
      await _repository.save(keys, language: _language, userAgent: _userAgent);
    } catch (_) {
      // Saved again on the next start.
    }
  }

  void _set(PushState state) {
    _state = state;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class PushScope extends InheritedNotifier<PushController> {
  const PushScope({
    required PushController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static PushController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PushScope>()?.notifier;
}
