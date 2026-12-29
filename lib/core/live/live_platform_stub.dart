// Native builds and `flutter test`: no live voice. Each call answers the
// same JSON shapes as web/live_client.js does when live voice is missing.

String liveSupportJson() => '{"live":false}';

void livePrepare() {}

Future<String> liveStartJson(
        String configJson, void Function(String eventJson) onEvent) async =>
    '{"error":"unsupported"}';

void liveStop() {}

void liveNotify(String text) {}
