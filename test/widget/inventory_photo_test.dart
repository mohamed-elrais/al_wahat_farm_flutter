import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/auth/domain/operational_context.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_controller.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_item_form_screen.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_item_screen.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_screen.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/inventory_fakes.dart';

const _oldPath = 'manager-id/farm-id/inventory/0_old.jpg';

class _Harness {
  _Harness({String? imagePath, bool pickerFails = false})
      : picker = FakeInventoryPhotoPicker(fail: pickerFails) {
    final category = repo.seedCategory('fertilizer');
    itemId = repo.seedItem('Urea',
        categoryId: category, quantity: 10, imagePath: imagePath);
    plainId = repo.seedItem('Shovel', categoryId: category, quantity: 2);
    controller = InventoryController(
      repository: repo,
      farmId: 'farm-id',
      photos: photos,
      userId: 'manager-id',
    );
  }

  final repo = FakeInventoryRepository();
  final photos = FakeInventoryPhotoStorage();
  final links = FakePhotoLinks();
  final FakeInventoryPhotoPicker picker;
  late final String itemId;
  late final String plainId;
  late final InventoryController controller;

  Widget app(String initial) => OperationalContextScope(
        contextData: OperationalContext(
          profile: const UserProfile(
            id: 'manager-id',
            fullName: 'Manager',
            isActive: true,
          ),
          memberships: <FarmMembership>[
            const FarmMembership(
              id: 'membership',
              profileId: 'manager-id',
              role: FarmRole.owner,
              isActive: true,
              farm: FarmSummary(
                id: 'farm-id',
                name: 'Al Wahat',
                code: 'AL-WAHAT',
                timezone: 'Africa/Cairo',
              ),
            ),
          ],
        ),
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: GoRouter(
            initialLocation: initial,
            routes: <RouteBase>[
              GoRoute(
                path: '/more/inventory',
                builder: (_, __) => Scaffold(
                  body: InventoryScreen(
                      controller: controller, photoLinks: links),
                ),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'item/:itemId',
                    builder: (_, state) => Scaffold(
                      body: InventoryItemScreen(
                        itemId: state.pathParameters['itemId']!,
                        controller: controller,
                        photoLinks: links,
                      ),
                    ),
                    routes: <RouteBase>[
                      GoRoute(
                        path: 'edit',
                        builder: (_, state) => Scaffold(
                          body: InventoryItemFormScreen(
                            itemId: state.pathParameters['itemId'],
                            controller: controller,
                            photoPicker: picker,
                            photoLinks: links,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _save(WidgetTester tester) async {
  tester
      .widget<FilledButton>(find.byKey(const Key('inventory-save-button')))
      .onPressed!();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the list shows photos where items have them', (tester) async {
    _tall(tester);
    final h = _Harness(imagePath: _oldPath);
    addTearDown(h.controller.dispose);

    await tester.pumpWidget(h.app('/more/inventory'));
    await tester.pumpAndSettle();

    expect(find.byKey(Key('inventory-photo-${h.itemId}')), findsOneWidget);
    expect(find.byKey(Key('inventory-photo-${h.plainId}')), findsNothing);
    expect(h.links.asked, <String>[_oldPath]);
  });

  testWidgets('adding a photo on edit uploads it and saves its path',
      (tester) async {
    _tall(tester);
    final h = _Harness();
    addTearDown(h.controller.dispose);

    await tester.pumpWidget(h.app('/more/inventory/item/${h.plainId}/edit'));
    await tester.pumpAndSettle();
    expect(
        find.text('A photo of the bag or bottle helps everyone recognise it.'),
        findsOneWidget);
    expect(find.byKey(const Key('inventory-photo-remove')), findsNothing);

    await tester.tap(find.byKey(const Key('inventory-photo-camera')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inventory-photo-new')), findsOneWidget);

    await _save(tester);

    expect(
        h.photos.uploaded, <String>['manager-id/farm-id/inventory/1_item.jpg']);
    expect(
        h.controller.itemById(h.plainId)!.imagePath, h.photos.uploaded.single);
    // Back on the item page, which shows the photo large.
    expect(find.byKey(const Key('inventory-item-photo')), findsOneWidget);
  });

  testWidgets('removing a photo clears it on save', (tester) async {
    _tall(tester);
    final h = _Harness(imagePath: _oldPath);
    addTearDown(h.controller.dispose);

    await tester.pumpWidget(h.app('/more/inventory/item/${h.itemId}/edit'));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('inventory-photo-${h.itemId}')), findsOneWidget);

    await tester.tap(find.byKey(const Key('inventory-photo-remove')));
    await tester.pumpAndSettle();
    expect(
        find.text('The photo will be removed when you save.'), findsOneWidget);

    await _save(tester);

    expect(h.controller.itemById(h.itemId)!.imagePath, isNull);
    expect(h.photos.deleted, <String>[_oldPath]);
    expect(find.byKey(const Key('inventory-item-photo')), findsNothing);
  });

  testWidgets('a photo that cannot be prepared says so', (tester) async {
    _tall(tester);
    final h = _Harness(pickerFails: true);
    addTearDown(h.controller.dispose);

    await tester.pumpWidget(h.app('/more/inventory/item/${h.plainId}/edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inventory-photo-gallery')));
    await tester.pumpAndSettle();

    expect(find.text('That photo could not be prepared. Try another one.'),
        findsOneWidget);
    expect(find.byKey(const Key('inventory-photo-new')), findsNothing);
  });

  testWidgets('an adjustment removes or adds without typing a minus sign',
      (tester) async {
    _tall(tester);
    final h = _Harness();
    addTearDown(h.controller.dispose);
    await tester.pumpWidget(h.app('/more/inventory/item/${h.itemId}'));
    await tester.pumpAndSettle();

    Future<void> adjust(String amount, {bool add = false}) async {
      await tester.tap(find.byKey(const Key('inventory-adjust')));
      await tester.pumpAndSettle();
      if (add) {
        await tester.tap(find.byKey(const Key('inventory-adjust-add')));
        await tester.pump();
      }
      await tester.enterText(
          find.byKey(const Key('inventory-quantity-field')), amount);
      await tester.pump();
    }

    // Remove is the default; the sheet shows what the stock becomes. The
    // newest transaction is first.
    await adjust('3');
    expect(find.text('Stock becomes 7 Grams'), findsOneWidget);
    await tester.tap(find.byKey(const Key('inventory-record-button')));
    await tester.pumpAndSettle();
    expect(h.repo.transactions[h.itemId]!.first.quantityDelta, -3);

    await adjust('2', add: true);
    expect(find.text('Stock becomes 9 Grams'), findsOneWidget);
    await tester.tap(find.byKey(const Key('inventory-record-button')));
    await tester.pumpAndSettle();
    expect(h.repo.transactions[h.itemId]!.first.quantityDelta, 2);
    expect(h.repo.items.singleWhere((item) => item.id == h.itemId).quantity, 9);
  });
}
