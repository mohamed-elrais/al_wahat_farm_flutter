import 'dart:async';

import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/media/photo_api.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A viewable link for a stored photo path.
abstract interface class PhotoLinkProvider {
  /// A URL that can be fetched right now. [refresh] discards any cached link
  /// first (used when a cached one has expired).
  Future<String> urlForPath(String path, {bool refresh = false});
}

/// Short-lived links from the app's photo service (R2_PHOTOS_PLAN.md).
/// Photos still in the Supabase bucket get a Supabase signed link from the
/// same service.
class R2PhotoLinks implements PhotoLinkProvider {
  R2PhotoLinks(this._api, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  /// One instance for the signed-in app, so every screen shares its links;
  /// null when Supabase is not initialized (widget tests).
  static R2PhotoLinks? shared() {
    try {
      return _shared ??= R2PhotoLinks(
        PhotoApi.forSupabase(Supabase.instance.client),
      );
    } catch (_) {
      return null;
    }
  }

  static R2PhotoLinks? _shared;

  /// The service signs at most this many paths per request.
  static const _maxBatch = 100;

  /// Links work for at least an hour; reuse them for a bit less than that.
  static const _reuseFor = Duration(minutes: 50);

  final PhotoApi _api;
  final DateTime Function() _clock;

  /// One in-flight/settled future per path so a list thumbnail and a larger
  /// view share a URL (and therefore the image cache).
  final Map<String, (DateTime, Future<String>)> _cache =
      <String, (DateTime, Future<String>)>{};

  /// Paths asked for in the same frame (a list of thumbnails) go out together.
  final Map<String, Completer<String>> _waiting = <String, Completer<String>>{};
  Timer? _flush;

  @override
  Future<String> urlForPath(String path, {bool refresh = false}) {
    final cached = _cache[path];
    if (!refresh &&
        cached != null &&
        _clock().difference(cached.$1) < _reuseFor) {
      return cached.$2;
    }
    final completer = _waiting.putIfAbsent(path, Completer<String>.new);
    _flush ??= Timer(Duration.zero, _send);
    late final Future<String> future;
    future = completer.future.catchError((Object error) {
      // Never cache a failure: the next attempt should retry.
      if (identical(_cache[path]?.$2, future)) _cache.remove(path);
      throw error; // ignore: only_throw_errors
    });
    _cache[path] = (_clock(), future);
    return future;
  }

  Future<void> _send() async {
    _flush = null;
    final batch = Map<String, Completer<String>>.of(_waiting);
    _waiting.clear();
    final paths = batch.keys.toList(growable: false);
    for (var start = 0; start < paths.length; start += _maxBatch) {
      final chunk = paths.sublist(
        start,
        start + _maxBatch > paths.length ? paths.length : start + _maxBatch,
      );
      try {
        final urls = await _api.sign(chunk);
        for (final path in chunk) {
          final url = urls[path];
          if (url == null) {
            batch[path]!.completeError(const OperationFailure(
              OperationFailureKind.notFound,
              'The photo is not available.',
            ));
          } else {
            batch[path]!.complete(url);
          }
        }
      } catch (error) {
        for (final path in chunk) {
          batch[path]!.completeError(error);
        }
      }
    }
  }
}
