// Only compiled for the web via the conditional export in web_platform.dart.
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
// ignore: avoid_web_libraries_in_flutter
import 'dart:js_util' as js_util;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:al_wahat_farm_flutter/core/web/precache_keys.dart';
import 'package:al_wahat_farm_flutter/core/web/tab_lease.dart';
import 'package:al_wahat_farm_flutter/core/web/web_qr_reader.dart';
import 'package:al_wahat_farm_flutter/core/web/web_platform_types.dart';
import 'package:mobile_scanner/mobile_scanner_web_plugin.dart';

/// A `BroadcastChannel` shared by every tab of this origin, or null where the
/// browser lacks it (then each tab acts alone, as before).
TabChannel? openTabChannel(String name) {
  try {
    return _BroadcastTabChannel(html.BroadcastChannel(name));
  } catch (_) {
    return null;
  }
}

class _BroadcastTabChannel implements TabChannel {
  _BroadcastTabChannel(this._channel);

  final html.BroadcastChannel _channel;

  @override
  void post(String message) => _channel.postMessage(message);

  @override
  Stream<String> get messages => _channel.onMessage
      .map((event) => event.data)
      .where((data) => data is String)
      .cast<String>();

  @override
  void close() => _channel.close();
}

void reloadPage() => html.window.location.reload();

/// Browsers only grant camera access (and service workers) on HTTPS or
/// localhost; elsewhere the scanner would fail with a generic error.
bool isSecureContext() => html.window.isSecureContext ?? true;

final RegExp _resourceKey = RegExp(r'"([^"]+)":\s*"[0-9a-f]{32}"');
final RegExp _buildVersion = RegExp(r'serviceWorkerVersion = "(\d+)"');

/// Fetches every app-shell file listed by Flutter's service worker that is not
/// cached yet, so the app can cold-start offline. Each request passes through
/// the service worker, which caches it. Files already cached are skipped:
/// re-reading the ~24 MB shell every launch kept a phone busy for seconds.
/// Skips engine files this browser never loads ([offlinePrecacheKeys]). Returns how
/// many files were fetched (0 when all were cached), or null when no service
/// worker controls the page yet (the next launch retries).
Future<int?> precacheAppShell() async {
  if (html.window.navigator.serviceWorker?.controller == null) return null;
  final String worker;
  try {
    // Not a cached resource itself, so this needs the network: offline there
    // is nothing new to fetch anyway.
    worker = await html.HttpRequest.getString('flutter_service_worker.js');
  } catch (_) {
    return null;
  }
  final keys = offlinePrecacheKeys(
    _resourceKey.allMatches(worker).map((match) => match.group(1)!),
    chromiumCanvasKit: _browserUsesChromiumCanvasKit(),
  );
  final caches = html.window.caches;
  var fetched = 0;
  for (final key in keys) {
    final url = key == '/' ? './' : key;
    try {
      if (caches != null && await caches.match(url) != null) continue;
      // A blob is handed over without decoding megabytes of wasm as text.
      final request = await html.HttpRequest.request(url, responseType: 'blob');
      if (request.status == 200) fetched++;
    } catch (_) {
      // Offline or a transient failure: the next launch tries again.
    }
  }
  return fetched;
}

/// The engine's own test for the Chromium CanvasKit variant (see
/// [offlinePrecacheKeys]).
bool _browserUsesChromiumCanvasKit() {
  final intl = js_util.getProperty<Object?>(html.window, 'Intl');
  return intl != null &&
      js_util.getProperty<Object?>(intl, 'v8BreakIterator') != null &&
      js_util.getProperty<Object?>(intl, 'Segmenter') != null;
}

/// True when running as an installed app (home-screen / standalone window).
bool isStandalone() =>
    html.window.matchMedia('(display-mode: standalone)').matches ||
    js_util.getProperty<Object?>(html.window.navigator, 'standalone') == true;

/// iPhone, iPod, or iPad (iPadOS reports itself as a Mac with touch).
bool isIos() {
  final navigator = html.window.navigator;
  final agent = navigator.userAgent;
  if (RegExp('iPhone|iPad|iPod').hasMatch(agent)) return true;
  return (navigator.platform ?? '') == 'MacIntel' &&
      (navigator.maxTouchPoints ?? 0) > 1;
}

/// Whether Chromium offered to install the app (captured in index.html).
bool canPromptInstall() =>
    js_util.getProperty<Object?>(html.window, 'awfInstallPrompt') != null;

/// Fires when the browser makes the install prompt available.
Stream<void> installAvailableEvents() =>
    html.window.on['awf-install-available'].map((_) {});

/// Shows the browser's install dialog; true when the user accepted.
Future<bool> promptInstall() async {
  final prompt = js_util.getProperty<Object?>(html.window, 'awfInstallPrompt');
  if (prompt == null) return false;
  try {
    js_util.callMethod<Object?>(prompt, 'prompt', <Object?>[]);
    final choice = await js_util.promiseToFuture<Object?>(
      js_util.getProperty<Object>(prompt, 'userChoice'),
    );
    // A prompt event can only be used once.
    js_util.setProperty<Object?>(html.window, 'awfInstallPrompt', null);
    return choice != null &&
        js_util.getProperty<Object?>(choice, 'outcome') == 'accepted';
  } catch (_) {
    return false;
  }
}

/// The build id `flutter build` wrote into this page's index.html.
String? currentAppVersion() {
  final value = js_util.getProperty<Object?>(html.window, 'awfAppVersion');
  return value is String ? value : null;
}

/// Compares the running build with the deployed index.html. The query string
/// keeps the service worker from answering with its cached copy.
Future<bool> isNewerAppVersionAvailable() async {
  final current = currentAppVersion();
  if (current == null || !(html.window.navigator.onLine ?? true)) return false;
  try {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final page = await html.HttpRequest.getString('index.html?awf=$stamp');
    final deployed = _buildVersion.firstMatch(page)?.group(1);
    return deployed != null && deployed != current;
  } catch (_) {
    return false;
  }
}

/// Fires when the tab or installed app comes back to the foreground.
Stream<void> pageVisibleEvents() => html.document.onVisibilityChange
    .where((_) => html.document.visibilityState == 'visible')
    .map((_) {});

/// Asks the browser to keep IndexedDB data even under storage pressure.
/// Returns null when the Storage API is unavailable or the call fails.
Future<bool?> requestPersistentStorage() async {
  final storage = html.window.navigator.storage;
  if (storage == null) return null;
  try {
    if (await storage.persisted()) return true;
    return await storage.persist();
  } catch (_) {
    return null;
  }
}

Future<StorageStatus?> storageStatus() async {
  final storage = html.window.navigator.storage;
  if (storage == null) return null;
  try {
    final persisted = await storage.persisted();
    final estimate = await storage.estimate();
    return StorageStatus(
      persisted: persisted,
      usageBytes: (estimate?['usage'] as num?)?.toInt(),
      quotaBytes: (estimate?['quota'] as num?)?.toInt(),
    );
  } catch (_) {
    return null;
  }
}

/// Decodes a picked photo with the browser's own decoder (which applies the
/// EXIF orientation), scales it to fit [maxDimension] on its longest side and
/// re-encodes it as JPEG, dropping all metadata. Used instead of
/// flutter_image_compress_web 0.1.4+1, which resizes with pica 9.0.1: pica
/// reads pixels back with getImageData and refuses to run when the result
/// looks perturbed (ERR_GET_IMAGE_DATA), as Safari's fingerprinting protection
/// may make it; evidence photos failed on an iPhone 11 with the plugin.
Future<Uint8List> encodeJpegForUpload(
  Uint8List bytes, {
  required int maxDimension,
  required double quality,
}) async {
  final url = html.Url.createObjectUrlFromBlob(html.Blob(<Object>[bytes]));
  try {
    final image = html.ImageElement(src: url);
    await image.decode();
    final width = image.naturalWidth;
    final height = image.naturalHeight;
    if (width == 0 || height == 0) {
      throw StateError('The image has no pixels.');
    }
    final scale = math.min(1.0, maxDimension / math.max(width, height));
    final targetWidth = math.max(1, (width * scale).round());
    final targetHeight = math.max(1, (height * scale).round());
    final canvas = html.CanvasElement(width: targetWidth, height: targetHeight);
    canvas.context2D
      ..imageSmoothingEnabled = true
      ..imageSmoothingQuality = 'high'
      ..drawImageScaled(image, 0, 0, targetWidth, targetHeight);
    final blob = await canvas.toBlob('image/jpeg', quality);
    final buffer = await js_util.promiseToFuture<ByteBuffer>(
      js_util.callMethod<Object>(blob, 'arrayBuffer', const <Object>[]),
    );
    return buffer.asUint8List();
  } finally {
    html.Url.revokeObjectUrl(url);
  }
}

/// Replaces mobile_scanner's web QR decode loop with [SturdyQrReader]. Must
/// run before the first scanner starts; camera handling stays the plugin's.
void installQrReader() {
  SturdyQrReader.configureWasm();
  MobileScannerWebPlugin.barCodeReader =
      SturdyQrReader(videoContainer: MobileScannerWebPlugin.vidDiv);
}

/// What the web QR loop sees (camera size, attempts, last error), or null
/// before [installQrReader] ran.
String? qrReaderStatus() {
  final reader = MobileScannerWebPlugin.barCodeReader;
  return reader is SturdyQrReader ? reader.status() : null;
}

Object? get _push => js_util.getProperty<Object?>(html.window, 'awfPush');

/// The browser's notification permission: 'default', 'granted', 'denied',
/// or 'unsupported' (web/push_client.js).
String webPushPermission() {
  final push = _push;
  if (push == null) return 'unsupported';
  return js_util.callMethod<Object?>(push, 'permission', <Object?>[])
          as String? ??
      'unsupported';
}

/// Asks for permission and subscribes this device; call it straight from a
/// tap (iPhone only asks inside a user gesture). Returns the JSON
/// `{"permission": ..., "subscription": {...}}`, or null when unavailable.
Future<String?> webPushSubscribe(String publicKey) async {
  final push = _push;
  if (push == null) return null;
  return js_util.promiseToFuture<String?>(
    js_util.callMethod<Object>(push, 'subscribe', <Object?>[publicKey]),
  );
}

/// This device's current push subscription as JSON, or null.
Future<String?> webPushCurrentSubscription() async {
  final push = _push;
  if (push == null) return null;
  return js_util.promiseToFuture<String?>(
    js_util.callMethod<Object>(push, 'current', <Object?>[]),
  );
}

/// The number on the installed app's icon; 0 clears it.
void setAppBadge(int count) {
  final push = _push;
  if (push == null) return;
  js_util.callMethod<Object?>(push, 'setBadge', <Object?>[count]);
}

/// Opens the phone's dialer through a `tel:` link. Desktop browsers may
/// offer a calling app instead.
bool openPhoneDialer(String number) {
  final digits = number.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.isEmpty) return false;
  try {
    html.AnchorElement(href: 'tel:$digits').click();
    return true;
  } catch (_) {
    return false;
  }
}
