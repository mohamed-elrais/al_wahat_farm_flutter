import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Golden images in this repo are drawn on Linux (the cloud machines that run
/// the full suite). macOS draws the same text and icons with slightly
/// different edges, which alone fails every golden by 0.2% to 10%. So:
///
/// - On Linux, goldens are compared pixel for pixel, as before.
/// - On any other system, golden comparisons are skipped with a note, so the
///   rest of the suite still runs clean there.
/// - `--update-goldens` only writes images on Linux, so the reference set
///   never mixes systems again.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  if (!Platform.isLinux) {
    final comparator = goldenFileComparator;
    if (comparator is LocalFileComparator) {
      goldenFileComparator = _NonLinuxGoldenComparator(comparator);
    }
  }
  await testMain();
}

class _NonLinuxGoldenComparator extends GoldenFileComparator {
  _NonLinuxGoldenComparator(this._inner);

  final LocalFileComparator _inner;
  static bool _noted = false;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    if (!_noted) {
      _noted = true;
      // ignore: avoid_print
      print(
        'Golden images are checked on Linux only; skipping pixel comparison '
        'on ${Platform.operatingSystem}.',
      );
    }
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) {
    throw StateError(
      'Golden images are drawn on Linux. Refresh them on a Linux machine '
      '(the cloud), not on ${Platform.operatingSystem}: $golden',
    );
  }

  @override
  Uri getTestUri(Uri key, int? version) => _inner.getTestUri(key, version);
}
