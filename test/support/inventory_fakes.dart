import 'dart:typed_data';

import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/media/photo_links.dart';
import 'package:al_wahat_farm_flutter/features/inventory/data/inventory_photo_service.dart';
import 'package:al_wahat_farm_flutter/features/inventory/data/inventory_repository.dart';
import 'package:al_wahat_farm_flutter/features/inventory/domain/inventory_models.dart';

class FakeInventoryRepository implements InventoryRepository {
  FakeInventoryRepository({this.canManage = true});

  final bool canManage;
  final List<InventoryCategory> categories = <InventoryCategory>[];
  final List<InventoryItem> items = <InventoryItem>[];
  final Map<String, List<InventoryTransaction>> transactions =
      <String, List<InventoryTransaction>>{};
  int _sequence = 0;
  Object? listFailure;

  String seedCategory(String code, {String? appliesTo}) {
    final id = 'cat-${++_sequence}';
    categories.add(InventoryCategory(
      id: id,
      farmId: 'farm-id',
      code: code,
      name: code,
      isConsumable: true,
      isActive: true,
      appliesToOperation: appliesTo,
    ));
    return id;
  }

  String seedItem(
    String name, {
    required String categoryId,
    double quantity = 0,
    double? minimumStock,
    InventoryUnit unit = InventoryUnit.gram,
    String? imagePath,
  }) {
    final id = 'item-${++_sequence}';
    items.add(InventoryItem(
      id: id,
      farmId: 'farm-id',
      categoryId: categoryId,
      name: name,
      unit: unit,
      quantity: quantity,
      minimumStock: minimumStock,
      attributes: const <String, Object?>{},
      imageBucketId: imagePath == null ? null : 'farm-evidence',
      imagePath: imagePath,
      isActive: true,
      createdAt: DateTime.utc(2026, 7, 20),
      updatedAt: DateTime.utc(2026, 7, 20),
    ));
    return id;
  }

  void _requireManager() {
    if (!canManage) {
      throw const OperationFailure(
        OperationFailureKind.authorization,
        'Your farm role is not authorized for this inventory action.',
      );
    }
  }

  @override
  Future<List<InventoryCategory>> listCategories(String farmId) async {
    if (listFailure != null) throw listFailure!;
    return List<InventoryCategory>.of(categories);
  }

  @override
  Future<List<InventoryItem>> listItems(String farmId) async {
    if (listFailure != null) throw listFailure!;
    return List<InventoryItem>.of(items);
  }

  @override
  Future<List<InventoryTransaction>> listTransactions(String itemId) async =>
      List<InventoryTransaction>.of(
        transactions[itemId] ?? const <InventoryTransaction>[],
      );

  @override
  Future<String> createItem(InventoryItemDraft draft) async {
    _requireManager();
    final validation = draft.validate();
    if (validation != null) {
      throw OperationFailure(OperationFailureKind.invalidInput, validation);
    }
    return seedItem(
      draft.name,
      categoryId: draft.categoryId,
      quantity: draft.initialQuantity,
      minimumStock: draft.minimumStock,
      unit: draft.unit,
      imagePath: draft.imagePath,
    );
  }

  @override
  Future<void> updateItem(
    String itemId, {
    String? name,
    String? categoryId,
    String? description,
    bool clearDescription = false,
    double? minimumStock,
    bool clearMinimumStock = false,
    Map<String, Object?>? attributes,
    String? imagePath,
    bool clearImage = false,
    bool? isActive,
  }) async {
    _requireManager();
    final index = items.indexWhere((item) => item.id == itemId);
    if (index < 0) {
      throw const OperationFailure(
        OperationFailureKind.notFound,
        'The inventory record could not be found.',
      );
    }
    final old = items[index];
    items[index] = InventoryItem(
      id: old.id,
      farmId: old.farmId,
      categoryId: categoryId ?? old.categoryId,
      name: name ?? old.name,
      unit: old.unit,
      quantity: old.quantity,
      minimumStock:
          clearMinimumStock ? null : (minimumStock ?? old.minimumStock),
      description: clearDescription ? null : (description ?? old.description),
      attributes: attributes ?? old.attributes,
      imageBucketId: clearImage
          ? null
          : (imagePath != null ? 'farm-evidence' : old.imageBucketId),
      imagePath: clearImage ? null : (imagePath ?? old.imagePath),
      isActive: isActive ?? old.isActive,
      createdAt: old.createdAt,
      updatedAt: DateTime.utc(2026, 7, 20, 1),
    );
  }

  @override
  Future<String> recordTransaction(
    String itemId, {
    required InventoryTransactionType type,
    required double quantity,
    String? note,
  }) async {
    _requireManager();
    final index = items.indexWhere((item) => item.id == itemId);
    if (index < 0) {
      throw const OperationFailure(
        OperationFailureKind.notFound,
        'The inventory record could not be found.',
      );
    }
    final old = items[index];
    final next = old.quantity + quantity;
    if (next < 0) {
      throw const OperationFailure(
        OperationFailureKind.invalidInput,
        'Adjustment would make stock negative',
      );
    }
    items[index] = InventoryItem(
      id: old.id,
      farmId: old.farmId,
      categoryId: old.categoryId,
      name: old.name,
      unit: old.unit,
      quantity: next,
      minimumStock: old.minimumStock,
      description: old.description,
      attributes: old.attributes,
      isActive: old.isActive,
      createdAt: old.createdAt,
      updatedAt: DateTime.utc(2026, 7, 20, 2),
    );
    final id = 'txn-${++_sequence}';
    (transactions[itemId] ??= <InventoryTransaction>[]).insert(
      0,
      InventoryTransaction(
        id: id,
        farmId: old.farmId,
        inventoryItemId: itemId,
        type: type,
        quantityDelta: quantity,
        resultingQuantity: next,
        actorProfileId: 'manager-id',
        note: note,
        createdAt: DateTime.utc(2026, 7, 20, 3),
      ),
    );
    return id;
  }

  @override
  Future<String> createCategory(
    String farmId, {
    required String code,
    required String name,
    String? appliesToOperation,
    bool isConsumable = true,
  }) async {
    _requireManager();
    return seedCategory(code, appliesTo: appliesToOperation);
  }
}

/// Records uploads and deletes; [failUpload] simulates a failed upload.
class FakeInventoryPhotoStorage implements InventoryPhotoStorage {
  final List<String> uploaded = <String>[];
  final List<String> deleted = <String>[];
  bool failUpload = false;
  int _sequence = 0;

  @override
  Future<String> upload({
    required String userId,
    required String farmId,
    required PreparedInventoryPhoto photo,
  }) async {
    if (failUpload) {
      throw const OperationFailure(
        OperationFailureKind.offline,
        'The photo service could not be reached.',
      );
    }
    final path = InventoryPhotoPath.build(
      userId: userId,
      farmId: farmId,
      filename: photo.filename,
      timestamp: ++_sequence,
    );
    uploaded.add(path);
    return path;
  }

  @override
  Future<void> delete(String path) async => deleted.add(path);
}

/// Returns a fixed photo without a camera.
class FakeInventoryPhotoPicker implements InventoryPhotoPicker {
  FakeInventoryPhotoPicker({this.fail = false});

  final bool fail;
  final List<InventoryPhotoSource> sources = <InventoryPhotoSource>[];

  @override
  Future<PreparedInventoryPhoto?> pick(InventoryPhotoSource source) async {
    sources.add(source);
    if (fail) {
      throw const OperationFailure(
        OperationFailureKind.invalidInput,
        'The selected image could not be prepared.',
      );
    }
    return PreparedInventoryPhoto(
      // A 1x1 PNG, so Image.memory can show it in widget tests.
      bytes: Uint8List.fromList(_onePixelPng),
      filename: 'item.jpg',
      contentType: 'image/jpeg',
    );
  }
}

/// Fixed links for item photos.
class FakePhotoLinks implements PhotoLinkProvider {
  final List<String> asked = <String>[];

  @override
  Future<String> urlForPath(String path, {bool refresh = false}) async {
    asked.add(path);
    return 'https://photos.test/$path';
  }
}

const List<int> _onePixelPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];
