// Only compiled for the web via the conditional export in
// speech_platform.dart. Calls window.awfSpeech (web/speech_client.js), which
// answers JSON strings.
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
// ignore: avoid_web_libraries_in_flutter
import 'dart:js_util' as js_util;

Object? get _speech => js_util.getProperty<Object?>(html.window, 'awfSpeech');

String speechSupportJson() {
  final speech = _speech;
  if (speech == null) return '{"recognition":false,"synthesis":false}';
  return js_util.callMethod<Object?>(speech, 'support', <Object?>[])
          as String? ??
      '{"recognition":false,"synthesis":false}';
}

Future<String> speechVoicesJson() async {
  final speech = _speech;
  if (speech == null) return '{"voices":[]}';
  return await js_util.promiseToFuture<String?>(
        js_util.callMethod<Object>(speech, 'voices', <Object?>[]),
      ) ??
      '{"voices":[]}';
}

/// Must run straight from a tap, so the browser lets it use the microphone.
Future<String> speechListenJson(String lang, int maxAlternatives) async {
  final speech = _speech;
  if (speech == null) return '{"error":"unsupported"}';
  return await js_util.promiseToFuture<String?>(
        js_util.callMethod<Object>(
            speech, 'listen', <Object?>[lang, maxAlternatives]),
      ) ??
      '{"error":"unknown"}';
}

void speechStopListening() {
  final speech = _speech;
  if (speech != null) js_util.callMethod<Object?>(speech, 'stop', <Object?>[]);
}

Future<String> speechSpeakJson(String text, String lang, double rate) async {
  final speech = _speech;
  if (speech == null) return '{"error":"unsupported"}';
  return await js_util.promiseToFuture<String?>(
        js_util
            .callMethod<Object>(speech, 'speak', <Object?>[text, lang, rate]),
      ) ??
      '{"error":"unknown"}';
}

void speechCancel() {
  final speech = _speech;
  if (speech != null) {
    js_util.callMethod<Object?>(speech, 'cancelSpeech', <Object?>[]);
  }
}
