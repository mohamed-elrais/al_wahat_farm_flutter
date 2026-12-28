// Browser speech behind a conditional import, so Android/iOS and
// `flutter test` compile against a stub and never touch `dart:html`.
export 'speech_platform_stub.dart'
    if (dart.library.html) 'speech_platform_web.dart';
