import 'dart:convert';
import 'dart:typed_data';

import 'package:al_wahat_farm_flutter/core/media/photo_api.dart';
import 'package:al_wahat_farm_flutter/core/media/photo_links.dart';
import 'package:al_wahat_farm_flutter/features/inventory/data/inventory_photo_service.dart';
import 'package:al_wahat_farm_flutter/features/inventory/domain/inventory_models.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_controller.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/inventory_fakes.dart';

final _en = AppLocalizationsEn();

final _photo = PreparedInventoryPhoto(
  bytes: Uint8List.fromList(<int>[0xff, 0xd8, 0xff]),
  filename: 'item.jpg',
  contentType: 'image/jpeg',
);

void main() {
  late FakeInventoryRepository repo;
  late FakeInventoryPhotoStorage photos;
  late InventoryController controller;
  late String category;

  setUp(() async {
    repo = FakeInventoryRepository();
    photos = FakeInventoryPhotoStorage();
    category = repo.seedCategory('fertilizer');
    controller = InventoryController(
      repository: repo,
      farmId: 'farm-id',
      photos: photos,
      userId: 'user-id',
    );
    await controller.load();
  });

  tearDown(() => controller.dispose());

  InventoryItemDraft draft() => InventoryItemDraft(
        farmId: 'farm-id',
        categoryId: category,
        name: 'Urea',
        unit: InventoryUnit.kilogram,
      );

  test('the photo path is the form the database accepts', () {
    expect(
      InventoryPhotoPath.build(
        userId: 'user',
        farmId: 'farm',
        filename: 'item.jpg',
        timestamp: 5,
      ),
      'user/farm/inventory/5_item.jpg',
    );
  });

  test('a new item with a photo uploads it first and saves its path', () async {
    final id = await controller.createItem(draft(), photo: _photo);

    expect(photos.uploaded, <String>['user-id/farm-id/inventory/1_item.jpg']);
    expect(controller.itemById(id!)!.imagePath, photos.uploaded.single);
  });

  test('a failed upload saves nothing and says why', () async {
    photos.failUpload = true;

    final id = await controller.createItem(draft(), photo: _photo);

    expect(id, isNull);
    expect(repo.items, isEmpty);
    expect(controller.message!(_en), _en.inventoryPhotoUploadFailed);
  });

  test('a refused save deletes the photo it just uploaded', () async {
    final id = await controller.createItem(
      InventoryItemDraft(
        farmId: 'farm-id',
        categoryId: category,
        name: '  ',
        unit: InventoryUnit.kilogram,
      ),
      photo: _photo,
    );

    expect(id, isNull);
    expect(photos.deleted, photos.uploaded);
  });

  test('replacing a photo deletes the old file', () async {
    final id = repo.seedItem('Urea',
        categoryId: category, imagePath: 'user-id/farm-id/inventory/0_old.jpg');
    await controller.load();

    await controller.updateItem(id, photo: _photo);

    expect(controller.itemById(id)!.imagePath, photos.uploaded.single);
    expect(photos.deleted, <String>['user-id/farm-id/inventory/0_old.jpg']);
  });

  test('removing a photo clears it and deletes the file', () async {
    final id = repo.seedItem('Urea',
        categoryId: category, imagePath: 'user-id/farm-id/inventory/0_old.jpg');
    await controller.load();

    await controller.updateItem(id, removePhoto: true);

    expect(controller.itemById(id)!.imagePath, isNull);
    expect(photos.uploaded, isEmpty);
    expect(photos.deleted, <String>['user-id/farm-id/inventory/0_old.jpg']);
  });

  test('editing other fields keeps the photo', () async {
    final id = repo.seedItem('Urea',
        categoryId: category, imagePath: 'user-id/farm-id/inventory/0_old.jpg');
    await controller.load();

    await controller.updateItem(id, name: 'Urea 46%');

    expect(controller.itemById(id)!.imagePath,
        'user-id/farm-id/inventory/0_old.jpg');
    expect(photos.deleted, isEmpty);
  });

  test('photo links are reused for 50 minutes, then asked for again', () async {
    var now = DateTime(2026, 10, 16, 9);
    var requests = 0;
    final links = R2PhotoLinks(
      PhotoApi(
        base: Uri.parse('https://farm.example/api/photos/'),
        accessToken: () async => 'token',
        client: MockClient((request) async {
          requests++;
          final paths = (jsonDecode(request.body) as Map)['paths'] as List;
          return http.Response(
            jsonEncode(<String, Object?>{
              'urls': <String, String>{
                for (final path in paths.cast<String>())
                  path: 'https://link/$path?n=$requests',
              },
            }),
            200,
          );
        }),
      ),
      clock: () => now,
    );

    const path = 'u/f/inventory/1_item.jpg';
    expect(await links.urlForPath(path), 'https://link/$path?n=1');
    now = now.add(const Duration(minutes: 49));
    expect(await links.urlForPath(path), 'https://link/$path?n=1');
    now = now.add(const Duration(minutes: 2));
    expect(await links.urlForPath(path), 'https://link/$path?n=2');
    expect(requests, 2);
  });
}
