import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/sync/data/pending_photo_store.dart';
import 'package:al_wahat_farm_flutter/features/sync/data/outbox_store.dart';
import 'package:al_wahat_farm_flutter/core/l10n/locale_controller.dart';
import 'package:al_wahat_farm_flutter/core/connectivity/connectivity_service.dart';
import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/core/app_services.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/projected_map.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_screen.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/projected_farm_map_fixture.dart';

Future<ProjectedFarmMap> _loadMap(WidgetTester tester) async =>
    (await tester.runAsync(loadComposedFarmMap))!;

Widget _app(
  ProjectedFarmMap map, {
  String? focus,
  bool visible = true,
  Locale? locale,
}) =>
    MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        // Mirrors the shell's IndexedStack: hidden branches keep their
        // state but have tickers disabled.
        body: TickerMode(
          enabled: visible,
          child: FarmMapScreen(
            mapFuture: Future<ProjectedFarmMap>.value(map),
            focus: focus,
          ),
        ),
      ),
    );

FarmMapPainter _painter(WidgetTester tester) {
  final canvasFinder = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is FarmMapPainter,
  );
  return tester.widget<CustomPaint>(canvasFinder.last).painter!
      as FarmMapPainter;
}

void main() {
  testWidgets('leaving the map clears selection, highlight and filter',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final map = await _loadMap(tester);
    final target = map.valves.firstWhere(
      (projected) =>
          projected.valve.isZoneControl && projected.valve.zoneUuid != null,
    );

    await tester.pumpWidget(_app(map, focus: 'zone:${target.valve.zoneUuid}'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('zone-sheet')), findsOneWidget);
    expect(_painter(tester).selectedValveId, target.valve.assetId);

    // Dismiss the sheet, then leave the tab (tickers off) and come back.
    await tester.tapAt(const Offset(215, 60));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app(map, visible: false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app(map));
    await tester.pumpAndSettle();

    expect(_painter(tester).selectedValveId, isNull);
    expect(_painter(tester).selectedSection, isNull);
    expect(_painter(tester).selectedTreeId, isNull);
    expect(find.byKey(const Key('zone-sheet')), findsNothing);
  });

  testWidgets(
      'full screen keeps camera and selection and exits with the button',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final map = await _loadMap(tester);
    final target = map.valves.firstWhere(
      (projected) =>
          projected.valve.isZoneControl && projected.valve.zoneUuid != null,
    );

    await tester.pumpWidget(_app(map, focus: 'zone:${target.valve.zoneUuid}'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(215, 60)); // dismiss the sheet
    await tester.pumpAndSettle();

    final controller = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    final initialScale = controller.value.getMaxScaleOnAxis();
    expect(find.byKey(const Key('map-zoom-in')), findsOneWidget);
    expect(find.byKey(const Key('map-zoom-out')), findsOneWidget);
    await tester.tap(find.byKey(const Key('map-zoom-in')));
    await tester.pump();
    expect(controller.value.getMaxScaleOnAxis(), greaterThan(initialScale));
    final cameraBefore = controller.value.clone();

    await tester.tap(find.byIcon(Icons.fullscreen));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('map-exit-full-screen')), findsOneWidget);
    expect(find.byKey(const Key('map-zoom-in')), findsOneWidget);
    expect(find.byKey(const Key('map-zoom-out')), findsOneWidget);
    // Same controller, same camera, selection still highlighted.
    final fullScreenViewer = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer).last)
        .transformationController;
    expect(identical(fullScreenViewer, controller), isTrue);
    expect(controller.value, cameraBefore);
    expect(_painter(tester).selectedValveId, target.valve.assetId);

    await tester.tap(find.byKey(const Key('map-zoom-out')));
    await tester.pump();
    expect(
      controller.value.getMaxScaleOnAxis(),
      lessThan(cameraBefore.getMaxScaleOnAxis()),
    );
    final cameraAfterFullScreenZoom = controller.value.clone();

    await tester.tap(find.byKey(const Key('map-exit-full-screen')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map-exit-full-screen')), findsNothing);
    expect(_painter(tester).selectedValveId, target.valve.assetId);
    expect(controller.value, cameraAfterFullScreenZoom);
  });

  // MAP_CLARITY_PLAN.md M5: full screen gets the section, reset and layers.
  Future<ProjectedFarmMap> openFullScreen(
    WidgetTester tester, {
    Locale? locale,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final map = await _loadMap(tester);
    await tester.pumpWidget(_app(map, locale: locale));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.fullscreen));
    await tester.pumpAndSettle();
    return map;
  }

  testWidgets('full screen: a tapped tree and its section clear with ✕',
      (tester) async {
    final map = await openFullScreen(tester);
    // Zoom to section B (from the chip's list) so a tap lands on a tree.
    await tester.tap(find.byKey(const Key('fullscreen-map-section')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fullscreen-section-B')));
    await tester.pumpAndSettle();
    final canvas = tester.renderObject<RenderBox>(
      find
          .byWidgetPredicate(
            (widget) =>
                widget is CustomPaint && widget.painter is FarmMapPainter,
          )
          .last,
    );
    // A section B tree in open view, clear of the control bar.
    const open = Rect.fromLTRB(30, 160, 360, 700);
    final tree = map.trees.firstWhere(
      (tree) =>
          tree.tree.section == 'B' &&
          open.contains(canvas.localToGlobal(tree.point)),
    );
    await tester.tapAt(canvas.localToGlobal(tree.point));
    await tester.pumpAndSettle();
    // Close whatever the tree opened, staying in full screen.
    if (find.byType(BottomSheet).evaluate().isNotEmpty) {
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await tester.pumpAndSettle();
    }
    expect(_painter(tester).selectedSection, 'B');
    expect(_painter(tester).selectedTreeId, tree.tree.id);
    final chip = find.byKey(const Key('fullscreen-map-section'));
    expect(
      find.descendant(of: chip, matching: find.text('Section B')),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Show the whole farm'));
    await tester.pumpAndSettle();
    expect(_painter(tester).selectedSection, isNull);
    expect(_painter(tester).selectedTreeId, isNull);
    expect(
      find.descendant(of: chip, matching: find.text('All 12 sections')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('map-exit-full-screen')), findsOneWidget);
  });

  testWidgets('full screen: switch section from the list, then clear it',
      (tester) async {
    await openFullScreen(tester);
    await tester.tap(find.byKey(const Key('fullscreen-map-section')));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const Key('fullscreen-map-section-list')), findsOneWidget);
    await tester.tap(find.byKey(const Key('fullscreen-section-C')));
    await tester.pumpAndSettle();
    expect(_painter(tester).selectedSection, 'C');

    await tester.tap(find.byTooltip('Show the whole farm'));
    await tester.pumpAndSettle();
    expect(_painter(tester).selectedSection, isNull);
  });

  testWidgets('full screen: layers change and stay after leaving',
      (tester) async {
    await openFullScreen(tester);
    expect(_painter(tester).showIrrigation, isTrue);
    await tester.tap(find.byKey(const Key('fullscreen-map-layers')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<String>, 'Irrigation network'),
    );
    await tester.pumpAndSettle();
    expect(_painter(tester).showIrrigation, isFalse);

    await tester.tap(find.byKey(const Key('map-exit-full-screen')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map-exit-full-screen')), findsNothing);
    expect(_painter(tester).showIrrigation, isFalse);
  });

  testWidgets('full screen controls read in Arabic', (tester) async {
    await openFullScreen(tester, locale: const Locale('ar'));
    expect(find.text('جميع الأقسام الـ 12'), findsWidgets);
    await tester.tap(find.byKey(const Key('fullscreen-map-section')));
    await tester.pumpAndSettle();
    expect(find.text('اختر قسمًا'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fullscreen-section-B')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('عرض المزرعة كلها'), findsOneWidget);
  });

  // COLOR_BY_AND_REVIEW_PLAN.md C3: the palette button replaces recenter.
  testWidgets('colour by: the header menu recolours, shows a key, remembers',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final map = await _loadMap(tester);
    final store = InMemoryCacheStore();
    Widget app() => AppServicesScope(
          services: AppServices(
            cacheStore: store,
            outbox: InMemoryOutboxStore(),
            pendingPhotos: InMemoryPendingPhotoStore(),
            connectivity: ConnectivityController(PlatformConnectivityService()),
            locale: LocaleController(store),
            persistentStorageAvailable: true,
          ),
          child: _app(map),
        );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byTooltip('Reset map'), findsNothing);
    expect(_painter(tester).colorBy, MapColorBy.zone);
    expect(find.byKey(const Key('map-color-legend')), findsNothing);

    await tester.tap(find.byKey(const Key('map-color-by')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map-color-by-isolationValve')));
    await tester.pumpAndSettle();
    expect(_painter(tester).colorBy, MapColorBy.isolationValve);
    expect(find.byKey(const Key('map-color-legend')), findsOneWidget);
    expect(find.text('ML-01'), findsOneWidget);
    expect(find.text('ML-10'), findsOneWidget);
    expect(await store.read('awf_map_color_by'), 'isolationValve');

    // Opening the map again starts with the remembered choice.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(_painter(tester).colorBy, MapColorBy.isolationValve);

    // Full screen has the same menu.
    await tester.tap(find.byIcon(Icons.fullscreen));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fullscreen-map-color-by')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map-color-by-health')).last);
    await tester.pumpAndSettle();
    expect(_painter(tester).colorBy, MapColorBy.health);
    expect(find.text('Not checked in 14 days'), findsOneWidget);
  });
}
