// Native builds and `flutter test`: no browser speech. Each call answers the
// same JSON shapes as web/speech_client.js does when speech is missing.

String speechSupportJson() => '{"recognition":false,"synthesis":false}';

Future<String> speechVoicesJson() async => '{"voices":[]}';

Future<String> speechListenJson(String lang, int maxAlternatives) async =>
    '{"error":"unsupported"}';

void speechStopListening() {}

Future<String> speechSpeakJson(String text, String lang, double rate) async =>
    '{"error":"unsupported"}';

void speechCancel() {}
