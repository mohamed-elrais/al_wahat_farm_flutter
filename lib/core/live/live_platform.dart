// The live voice assistant's browser side behind a conditional import, so
// Android/iOS and `flutter test` compile against a stub and never touch
// `dart:html`.
export 'live_platform_stub.dart'
    if (dart.library.html) 'live_platform_web.dart';
