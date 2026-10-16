import 'package:al_wahat_farm_flutter/core/web/web_platform.dart' as web;
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Re-encodes a picked photo for upload. Injectable so tests can simulate a
/// failing encoder.
typedef PhotoCompressor = Future<Uint8List> Function(Uint8List bytes);

/// JPEG at quality 84 with EXIF stripped. On native the image is scaled to fit
/// 1920x1080. On the web the browser decodes it (applying EXIF orientation) and
/// the longest side is capped at 1920; flutter_image_compress_web 0.1.4+1 is
/// not used because its pica resize fails on iPhone Safari.
Future<Uint8List> compressPhotoForUpload(Uint8List bytes) =>
    compressPhotoToSize(bytes, width: 1920, height: 1080);

/// [compressPhotoForUpload] with a smaller size, for pictures that only need
/// to be recognised (an inventory bag or bottle).
Future<Uint8List> compressPhotoToSize(
  Uint8List bytes, {
  required int width,
  required int height,
}) =>
    kIsWeb
        ? web.encodeJpegForUpload(
            bytes,
            maxDimension: width > height ? width : height,
            quality: 0.84,
          )
        : FlutterImageCompress.compressWithList(
            bytes,
            minWidth: width,
            minHeight: height,
            quality: 84,
            format: CompressFormat.jpeg,
            keepExif: false,
          );
