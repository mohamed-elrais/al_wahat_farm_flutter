// Only compiled for the web via the conditional export in
// live_platform.dart. Calls window.awfLive (web/live_client.js), which
// answers JSON strings and sends its events as JSON strings.
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
// ignore: avoid_web_libraries_in_flutter
import 'dart:js_util' as js_util;

Object? get _live => js_util.getProperty<Object?>(html.window, 'awfLive');

String liveSupportJson() {
  final live = _live;
  if (live == null) return '{"live":false}';
  return js_util.callMethod<Object?>(live, 'support', <Object?>[]) as String? ??
      '{"live":false}';
}

/// Makes the sound ready straight from the tap, before anything is awaited
/// (iPhone Safari keeps sound made later silent).
void livePrepare() {
  final live = _live;
  if (live != null) js_util.callMethod<Object?>(live, 'prepare', <Object?>[]);
}

/// Must run straight from a tap, so the browser lets it use the microphone
/// and play sound.
Future<String> liveStartJson(
    String configJson, void Function(String eventJson) onEvent) async {
  final live = _live;
  if (live == null) return '{"error":"unsupported"}';
  return await js_util.promiseToFuture<String?>(
        js_util.callMethod<Object>(live, 'start', <Object?>[
          configJson,
          js_util.allowInterop((Object? event) {
            if (event is String) onEvent(event);
          }),
        ]),
      ) ??
      '{"error":"unknown"}';
}

void liveStop() {
  final live = _live;
  if (live != null) js_util.callMethod<Object?>(live, 'stop', <Object?>[]);
}

void liveNotify(String text) {
  final live = _live;
  if (live != null) {
    js_util.callMethod<Object?>(live, 'notify', <Object?>[text]);
  }
}
