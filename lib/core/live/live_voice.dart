import 'dart:convert';

import 'package:al_wahat_farm_flutter/core/live/live_platform.dart' as platform;

/// One event of a live session (web/live_client.js): `state` (listening,
/// speaking, thinking), `heard` and `said` (what the person and the
/// assistant said, [isFinal] once the turn is over), `offer` (a change for
/// the green button, in [data]) and `ended` (with [reason]: user, time,
/// connection_lost...).
class LiveEvent {
  const LiveEvent({
    required this.type,
    this.state,
    this.text,
    this.isFinal = false,
    this.reason,
    this.data = const <String, Object?>{},
  });

  final String type;
  final String? state;
  final String? text;
  final bool isFinal;
  final String? reason;
  final Map<String, Object?> data;

  static LiveEvent? fromJson(String json) {
    try {
      final map = jsonDecode(json);
      if (map is! Map<String, Object?>) return null;
      final type = map['type'];
      if (type is! String) return null;
      return LiveEvent(
        type: type,
        state: map['state'] as String?,
        text: map['text'] as String?,
        isFinal: map['final'] == true,
        reason: map['reason'] as String?,
        data: map,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Why a live session didn't open: [code] (not-allowed, connect,
/// unsupported, audio...) and, when known, what the browser or the AI said.
class LiveFailure {
  const LiveFailure(this.code, [this.detail]);

  final String code;
  final String? detail;
}

/// The live voice session's browser side, kept behind an interface so tests
/// use a fake.
abstract class LiveVoice {
  bool get supported;

  /// Call first thing in the tap, before anything is awaited.
  void prepare();

  /// Starts the session. Returns null when the session is open.
  Future<LiveFailure?> start(
      Map<String, Object?> config, void Function(LiveEvent event) onEvent);

  void stop();

  /// Tells the model what the app did (the green or red button).
  void notify(String text);
}

/// web/live_client.js. On native builds and in tests live voice is
/// unsupported.
class BrowserLiveVoice implements LiveVoice {
  const BrowserLiveVoice();

  @override
  bool get supported {
    try {
      final map = jsonDecode(platform.liveSupportJson());
      return map is Map && map['live'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  void prepare() => platform.livePrepare();

  @override
  Future<LiveFailure?> start(Map<String, Object?> config,
      void Function(LiveEvent event) onEvent) async {
    final result = await platform.liveStartJson(jsonEncode(config), (json) {
      final event = LiveEvent.fromJson(json);
      if (event != null) onEvent(event);
    });
    try {
      final map = jsonDecode(result);
      if (map is Map && map['ok'] == true) return null;
      if (map is! Map) return const LiveFailure('unknown');
      return LiveFailure(
          map['error'] as String? ?? 'unknown', map['detail'] as String?);
    } catch (_) {
      return const LiveFailure('unknown');
    }
  }

  @override
  void stop() => platform.liveStop();

  @override
  void notify(String text) => platform.liveNotify(text);
}
