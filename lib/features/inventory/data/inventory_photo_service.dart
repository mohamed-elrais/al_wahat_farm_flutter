import 'dart:typed_data';

import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/media/photo_api.dart';
import 'package:al_wahat_farm_flutter/core/media/photo_compression.dart';
import 'package:image_picker/image_picker.dart';

enum InventoryPhotoSource { camera, gallery }

class PreparedInventoryPhoto {
  const PreparedInventoryPhoto({
    required this.bytes,
    required this.filename,
    required this.contentType,
  });

  final Uint8List bytes;
  final String filename;
  final String contentType;
}

abstract interface class InventoryPhotoPicker {
  Future<PreparedInventoryPhoto?> pick(InventoryPhotoSource source);
}

abstract interface class InventoryPhotoStorage {
  /// Uploads into the manager's own folder under the farm and returns the
  /// stored path.
  Future<String> upload({
    required String userId,
    required String farmId,
    required PreparedInventoryPhoto photo,
  });

  Future<void> delete(String path);
}

/// Item photos only need to be recognised (a bag or a bottle), so they are
/// kept smaller than evidence photos: about 1024 pixels on the long side.
class DeviceInventoryPhotoPicker implements InventoryPhotoPicker {
  DeviceInventoryPhotoPicker({ImagePicker? picker, PhotoCompressor? compressor})
      : _picker = picker ?? ImagePicker(),
        _compress = compressor ??
            ((bytes) => compressPhotoToSize(bytes, width: 1024, height: 1024));

  static const maxBytes = 10 * 1024 * 1024;

  final ImagePicker _picker;
  final PhotoCompressor _compress;

  @override
  Future<PreparedInventoryPhoto?> pick(InventoryPhotoSource source) async {
    final picked = await _picker.pickImage(
      source: source == InventoryPhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
    );
    if (picked == null) return null;

    final Uint8List compressed;
    try {
      compressed = await _compress(await picked.readAsBytes());
    } catch (error) {
      // e.g. a file the platform cannot decode as an image.
      throw OperationFailure(
        OperationFailureKind.invalidInput,
        'The selected image could not be prepared.',
        cause: error,
      );
    }
    if (compressed.isEmpty || compressed.length > maxBytes) {
      throw const OperationFailure(
        OperationFailureKind.invalidInput,
        'The selected image could not be prepared.',
      );
    }
    return PreparedInventoryPhoto(
      bytes: compressed,
      filename: 'item.jpg',
      contentType: 'image/jpeg',
    );
  }
}

/// Stores item photos in R2 through the app's photo service
/// (R2_PHOTOS_PLAN.md).
class R2InventoryPhotoStorage implements InventoryPhotoStorage {
  R2InventoryPhotoStorage(
    this._api, {
    int Function()? timestamp,
  }) : _timestamp =
            timestamp ?? (() => DateTime.now().toUtc().microsecondsSinceEpoch);

  final PhotoApi _api;
  final int Function() _timestamp;

  @override
  Future<String> upload({
    required String userId,
    required String farmId,
    required PreparedInventoryPhoto photo,
  }) async {
    final path = InventoryPhotoPath.build(
      userId: userId,
      farmId: farmId,
      filename: photo.filename,
      timestamp: _timestamp(),
    );
    await _api.upload(path, photo.bytes, photo.contentType);
    return path;
  }

  @override
  Future<void> delete(String path) => _api.delete(path);
}

/// `{user}/{farm}/inventory/{timestamp}_{file}`: the database accepts only
/// this form for item photos (private.is_valid_inventory_image_path), and
/// every member of the farm may view it.
class InventoryPhotoPath {
  const InventoryPhotoPath._();

  static String build({
    required String userId,
    required String farmId,
    required String filename,
    required int timestamp,
  }) =>
      '$userId/$farmId/inventory/${timestamp}_$filename';
}
