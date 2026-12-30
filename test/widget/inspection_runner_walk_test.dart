import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/app_services.dart';
import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/core/connectivity/connectivity_service.dart';
import 'package:al_wahat_farm_flutter/core/l10n/locale_controller.dart';
import 'package:al_wahat_farm_flutter/core/location/location_service.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/features/auth/domain/operational_context.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/farm/data/farm_hierarchy_repository.dart';
import 'package:al_wahat_farm_flutter/features/farm/presentation/farm_hierarchy_gate.dart';
import 'package:al_wahat_farm_flutter/features/inspections/data/inspection_repository.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_models.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_route.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_route_planner.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_walk.dart';
import 'package:al_wahat_farm_flutter/features/inspections/presentation/inspection_repository_scope.dart';
import 'package:al_wahat_farm_flutter/features/inspections/presentation/inspection_runner_screen.dart';
import 'package:al_wahat_farm_flutter/features/inspections/presentation/inspection_walk_map.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/farm_map_data.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/sync/data/outbox_store.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/offshoot_summary.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/offshoot_controller.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_detail_sheet.dart';
import 'package:al_wahat_farm_flutter/features/sync/data/pending_photo_store.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_evidence.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/mutation_executor.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/pending_mutation.dart';
import 'package:al_wahat_farm_flutter/features/sync/domain/sync_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/farm_hierarchy_fixture.dart';
import '../support/font_coverage.dart';

class _Repository implements InspectionRepository {
  _Repository(this.details);

  final InspectionDetails details;
  final saved = <int, List<InspectionTreeResult>>{};

  @override
  Future<InspectionDetails> loadByTask(String taskId) async => details;

  @override
  Future<void> saveStation(
    String sessionId,
    int stationIndex,
    List<InspectionTreeResult> results, {
    String? opId,
    Map<String, PreparedTaskEvidence> photos = const {},
    String? userId,
    String? farmId,
    String? taskId,
  }) async {
    saved[stationIndex] = results;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Grades implements TreeRecordRepository {
  final grades = <String>[];

  @override
  Future<void> setGrade({
    required String treeId,
    required TreeGrade grade,
    String? sessionId,
    DateTime? observedAt,
    String? opId,
  }) async =>
      grades.add('$treeId ${grade.wireValue} $sessionId');

  final offshoots = <String>[];

  @override
  Future<void> setOffshoots({
    required String treeId,
    required int count,
    DateTime? countedAt,
    String? sessionId,
    String? opId,
  }) async {
    offshoots.add('$treeId $count');
    offshootSessions.add(sessionId);
  }

  final List<String?> offshootSessions = <String?>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _OfflineOffshoots implements TreeRecordRepository {
  @override
  Future<Map<String, TreeOffshootCount>> farmOffshoots(String farmId) async =>
      throw const SocketException('offline');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _Location implements LocationService {
  _Location(this.stream);

  final Stream<LocationFix> stream;

  @override
  Stream<LocationFix> watch() => stream;
}

late InspectionRoute _route;
late FarmHierarchySnapshot _snapshot;

InspectionDetails _detailsAt(int current, {Set<int> alsoSaved = const {}}) {
  final now = DateTime.utc(2026, 10, 14, 8);
  bool saved(int station) => station < current || alsoSaved.contains(station);
  final items = _route.items
      .map(
        (item) => InspectionSessionItem(
          id: 'item-${item.sequenceIndex}',
          sessionId: 'session',
          routeItem: item,
          status: saved(item.stationIndex)
              ? InspectionItemStatus.inspected
              : InspectionItemStatus.pending,
          noNewIssueFound: saved(item.stationIndex),
        ),
      )
      .toList(growable: false);
  return InspectionDetails(
    session: InspectionSession(
      id: 'session',
      farmId: 'farm',
      sectionId: _route.sectionId,
      taskId: 'task-id',
      inspectorProfileId: 'worker',
      createdByProfileId: 'manager',
      startingTreeId: _route.startingTreeId,
      status: InspectionSessionStatus.inProgress,
      routeVersion: 2,
      totalStations: _route.stationCount,
      totalTrees: _route.treeCount,
      inspectedTrees: items
          .where((item) => item.status == InspectionItemStatus.inspected)
          .length,
      requiresIssuePhoto: false,
      revision: 1,
      createdAt: now,
      updatedAt: now,
    ),
    items: items,
  );
}

Widget _app(
  InspectionRepository repository, {
  LocationService location = const DeviceLocationService(),
  LocalCacheStore? store,
  Widget Function(Widget runner)? wrap,
  FarmMapData? map,
  Locale? locale,
}) {
  final cache = store ?? InMemoryCacheStore();
  return AppServicesScope(
    services: AppServices(
      cacheStore: cache,
      outbox: InMemoryOutboxStore(),
      pendingPhotos: InMemoryPendingPhotoStore(),
      connectivity: ConnectivityController(PlatformConnectivityService()),
      locale: LocaleController(cache),
      persistentStorageAvailable: true,
    ),
    child: InspectionRepositoryScope(
      repository: repository,
      child: MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: (wrap ?? (runner) => runner)(
          InspectionRunnerScreen(
            taskId: 'task-id',
            location: location,
            loadMapData: map == null
                ? () => Completer<FarmMapData>().future
                : () async => map,
          ),
        ),
      ),
    ),
  );
}

void main() {
  late InspectionWalk walk;
  late int aisleThree;

  setUpAll(() async {
    final snapshot = _snapshot = await DefaultFarmHierarchyRepository(
      CanonicalFarmHierarchyDataSource.load(),
      MemoryFarmHierarchyCache(),
    ).load(CanonicalFarmHierarchyDataSource.farmId);
    _route = const InspectionRoutePlanner().plan(
      section: snapshot.hierarchy.sectionByCode('A')!,
      trees: snapshot.hierarchy.trees,
    );
    walk = InspectionWalk(_route.items);
    aisleThree = walk.stations.firstWhere((s) => walk.aisleOf(s) == 3);
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('shows where the station is and saves a healthy pair in one tap',
      (tester) async {
    phone(tester);
    final repository = _Repository(_detailsAt(aisleThree));
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();

    final step = walk.step(aisleThree);
    expect(find.byKey(const Key('inspection-walk-map')), findsOneWidget);
    expect(
      find.text('Aisle 3 of 8 · station 1 of ${step.stationsInAisle} '
          'in this aisle'),
      findsOneWidget,
    );
    expect(
      find.text('New aisle: turn around and walk the other way, between rows '
          '${step.rows[0]} and ${step.rows[1]}.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Next: ${step.next.map((item) => item.treeCode).join(' · ')}',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(find.text('Healthy'), findsNWidgets(2));
    // Raw coordinates are no longer shown to the inspector.
    expect(find.textContaining('28.29'), findsNothing);

    await tester.tap(find.text('All healthy · next'));
    await tester.pumpAndSettle();

    final saved = repository.saved[aisleThree]!;
    expect(saved, hasLength(2));
    expect(saved.every((result) => result.noNewIssueFound), isTrue);
  });

  testWidgets('physical left stays on the left in Arabic', (tester) async {
    phone(tester);
    final repository = _Repository(_detailsAt(aisleThree + 4));
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    final step = walk.step(aisleThree + 4);
    final left = step.items.first.treeCode;
    final right = step.items.last.treeCode;

    double x(String text) => tester.getCenter(find.text(text)).dx;
    expect(x(left), lessThan(x(right)));

    final arabic = _Repository(_detailsAt(aisleThree + 4));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: InspectionRepositoryScope(
          repository: arabic,
          child: const InspectionRunnerScreen(taskId: 'task-id'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(x(left), lessThan(x(right)));
  });

  testWidgets('reporting an issue opens a sheet and changes the save label',
      (tester) async {
    phone(tester);
    final station = aisleThree + 2;
    final repository = _Repository(_detailsAt(station));
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    final left = walk.step(station).items.first;

    await tester.tap(find.byKey(Key('inspection-report-${left.treeId}')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('inspection-editor-${left.treeId}')), findsOneWidget);
    // Palm weevil took tree damage's place (PALM_ICONS_PLAN.md).
    expect(find.widgetWithText(OptionTile, 'Tree damage'), findsNothing);

    final chip = find.widgetWithText(OptionTile, 'Palm weevil');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();

    expect(find.text('1 issue'), findsOneWidget);
    expect(find.text('All healthy · next'), findsNothing);
    final severity = find.byKey(
      Key('inspection-severity-${left.treeId}-palm_weevil'),
    );
    expect(
      find.descendant(of: severity, matching: find.text('High')),
      findsOneWidget,
    );

    // Change the severity in place.
    await tester.ensureVisible(severity);
    await tester.tap(severity);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Low').last);
    await tester.pumpAndSettle();

    // The sheet keeps the choices after closing.
    await tester.tap(find.byKey(const Key('inspection-issue-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('inspection-editor-${left.treeId}')), findsNothing);
    expect(find.text('Edit check'), findsOneWidget);

    await tester.tap(find.text('Save station and continue'));
    await tester.pumpAndSettle();
    final result = repository.saved[station]!
        .firstWhere((result) => result.treeId == left.treeId);
    expect(result.noNewIssueFound, isFalse);
    expect(result.selectedIssues.single.type, TreeIssueType.palmWeevil);
    expect(result.selectedIssues.single.severity, IssueSeverity.low);
  });

  testWidgets('location guidance turns on, is remembered, and explains denial',
      (tester) async {
    phone(tester);
    final station = aisleThree + 6;
    final center = walk.centerOf(station)!;
    final store = InMemoryCacheStore();
    final fixes = StreamController<LocationFix>.broadcast();
    addTearDown(fixes.close);
    final repository = _Repository(_detailsAt(station));
    await tester.pumpWidget(
      _app(repository, location: _Location(fixes.stream), store: store),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspection-location-text')), findsNothing);

    await tester.tap(find.byKey(const Key('inspection-location-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Finding your location…'), findsOneWidget);
    expect(
        await tester.runAsync(
          () => store.read(LocationPreference.storageKey),
        ),
        'true');

    fixes.add(LocationFix(
      latitude: center.latitude,
      longitude: center.longitude,
      accuracyMeters: 4,
    ));
    await tester.pumpAndSettle();
    expect(find.text('You are at this station (GPS ±4 m).'), findsOneWidget);

    fixes.addError(const LocationUnavailable(LocationUnavailableReason.denied));
    await tester.pumpAndSettle();
    expect(
      find.text('Location is blocked. Allow it for this app in the phone '
          'settings.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('inspection-location-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspection-location-text')), findsNothing);
    expect(
        await tester.runAsync(
          () => store.read(LocationPreference.storageKey),
        ),
        isNull);
  });

  /// Where the full map, at zoom 1 and turned by [rotation], draws a tree.
  Offset Function(InspectionRouteItem) projector(
    WidgetTester tester,
    double rotation,
  ) {
    final box =
        tester.getRect(find.byKey(const Key('inspection-walk-map-full')));
    final located = _route.items;
    final latitudes = located.map((item) => item.latitude!).toList();
    final longitudes = located.map((item) => item.longitude!).toList();
    // The page projects with one uniform scale; mirror it to find trees.
    return (InspectionRouteItem item) {
      double mean(List<double> values) =>
          values.reduce((a, b) => a + b) / values.length;
      final lat0 = mean(latitudes);
      final lng0 = mean(longitudes);
      final cosine = math.cos(lat0 * math.pi / 180);
      Offset turned(InspectionRouteItem i) {
        final x = (i.longitude! - lng0) * cosine * 111320;
        final y = (i.latitude! - lat0) * 111320;
        return Offset(
          x * math.cos(rotation) - y * math.sin(rotation),
          x * math.sin(rotation) + y * math.cos(rotation),
        );
      }

      final xs = located.map((i) => turned(i).dx).toList();
      final ys = located.map((i) => turned(i).dy).toList();
      final minX = xs.reduce((a, b) => a < b ? a : b);
      final maxX = xs.reduce((a, b) => a > b ? a : b);
      final minY = ys.reduce((a, b) => a < b ? a : b);
      final maxY = ys.reduce((a, b) => a > b ? a : b);
      final width = maxX - minX;
      final height = maxY - minY;
      final scale = math.min(
        (box.width - 24) / width,
        (box.height - 24) / height,
      );
      final ox = (box.width - width * scale) / 2 - minX * scale;
      final oy = (box.height + height * scale) / 2 + minY * scale;
      final at = turned(item);
      return box.topLeft + Offset(ox + at.dx * scale, oy - at.dy * scale);
    };
  }

  /// Opens the full map at [station] and resets its zoom, returning where a
  /// tree is. The map turns so the walk points up unless [northUp].
  Future<Offset Function(InspectionRouteItem)> openFullMap(
    WidgetTester tester, {
    required int station,
    bool northUp = false,
  }) async {
    await tester.tap(find.byKey(const Key('inspection-open-map')));
    await tester.pumpAndSettle();
    final viewer = tester.widget<InteractiveViewer>(
      find.byKey(const Key('inspection-walk-map-viewer')),
    );
    // Walking, it opens zoomed in on the station.
    expect(
      viewer.transformationController!.value.getMaxScaleOnAxis(),
      greaterThan(1),
    );
    viewer.transformationController!.value = Matrix4.identity();
    await tester.pump();
    return projector(
      tester,
      northUp ? 0.0 : walk.walkUpRotation(station)!,
    );
  }

  testWidgets('the full map reports trees and blocks trees further along',
      (tester) async {
    phone(tester);
    final station = aisleThree + 1;
    final repository = _Repository(_detailsAt(station));
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();

    final project = await openFullMap(tester, station: station);
    expect(find.text('Inspection map'), findsOneWidget);
    final panel = find.byKey(const Key('inspection-map-panel'));
    expect(
      find.descendant(
          of: panel, matching: find.text('Station $station of 153')),
      findsOneWidget,
    );

    // Further along the walk: blocked, the map stays.
    await tester.tapAt(project(walk.station(station + 20).first));
    await tester.pump();
    expect(
      find.text("You'll reach this tree at station ${station + 20}. "
          'Stations are saved in walking order.'),
      findsOneWidget,
    );
    await tester.pumpAndSettle(const Duration(seconds: 5));

    // The current station: its report sheet opens over the map.
    await tester.tapAt(project(walk.station(station).first));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspection-issue-done')), findsOneWidget);
    await tester.tap(find.byKey(const Key('inspection-issue-done')));
    await tester.pumpAndSettle();

    // A saved station: it opens, then its sheet; the map stays open.
    await tester.tapAt(project(walk.station(station - 3).first));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspection-issue-done')), findsOneWidget);
    await tester.tap(find.byKey(const Key('inspection-issue-done')));
    await tester.pumpAndSettle();
    expect(find.text('Inspection map'), findsOneWidget);
    expect(
      find.descendant(
        of: panel,
        matching: find.text('Station ${station - 3} of 153'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('zooming and GPS redraws reuse tree number labels',
      (tester) async {
    // On the iPhone, new labels on every paint ran Safari out of memory.
    phone(tester);
    final station = aisleThree + 1;
    final fixes = StreamController<LocationFix>();
    addTearDown(fixes.close);
    final store = InMemoryCacheStore();
    await store.write(LocationPreference.storageKey, 'true');
    await tester.pumpWidget(_app(
      _Repository(_detailsAt(station)),
      location: _Location(fixes.stream),
      store: store,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inspection-open-map')));
    await tester.pumpAndSettle();
    final viewer = tester.widget<InteractiveViewer>(
      find.byKey(const Key('inspection-walk-map-viewer')),
    );
    InspectionWalkMap.numberLabels.clear();
    for (final zoom in <double>[3, 4, 5, 6, 7, 8, 3]) {
      viewer.transformationController!.value = Matrix4.identity()..scale(zoom);
      await tester.pump();
    }
    final afterZoom = InspectionWalkMap.numberLabels.length;
    // A halo and a fill per distinct number and kind, never per paint.
    expect(afterZoom, greaterThan(0));
    expect(afterZoom, lessThanOrEqualTo(2 * (_route.treeCount + 2)));
    for (var index = 0; index < 5; index++) {
      fixes.add(LocationFix(
        latitude: walk.station(station).first.latitude!,
        longitude: walk.station(station).first.longitude! + index * 1e-6,
        accuracyMeters: 5,
      ));
      await tester.pump();
    }
    expect(InspectionWalkMap.numberLabels.length, afterZoom);
  });

  testWidgets('the full map walks: trees, next and back in the panel',
      (tester) async {
    phone(tester);
    final station = aisleThree + 1;
    final repository = _Repository(_detailsAt(station));
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    await openFullMap(tester, station: station);

    final trees = walk.station(station);
    for (final tree in trees) {
      expect(
        find.byKey(Key('inspection-map-tree-${tree.treeId}')),
        findsOneWidget,
      );
    }
    expect(find.text('Healthy'), findsNWidgets(trees.length));

    await tester.tap(find.byKey(const Key('inspection-map-next')));
    await tester.pumpAndSettle();
    expect(repository.saved[station], hasLength(trees.length));
    expect(
      repository.saved[station]!.every((result) => result.noNewIssueFound),
      isTrue,
    );

    await tester.tap(find.byKey(const Key('inspection-map-previous')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('inspection-map-panel')),
        matching: find.text('Station ${station - 1} of 153'),
      ),
      findsOneWidget,
    );
    // The main screen moved with it.
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspection-station')), findsOneWidget);
    expect(find.text('Station ${station - 1} of 153'), findsOneWidget);
  });

  testWidgets('the full map panel reads in Arabic', (tester) async {
    phone(tester);
    final station = aisleThree + 1;
    await tester.pumpWidget(_app(
      _Repository(_detailsAt(station)),
      locale: const Locale('ar'),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inspection-open-map')));
    await tester.pumpAndSettle();

    expect(find.text('المحطة $station من 153'), findsWidgets);
    expect(
      find.text(
          'اضغط على شجرة للإبلاغ عن مشكلة. الشجرة التي فحصتها تفتح محطتها.'),
      findsOneWidget,
    );
    expect(find.text('كلها سليمة · التالي'), findsWidgets);
  });

  testWidgets('the action bar stays above the floating navigation bar',
      (tester) async {
    phone(tester);
    final repository = _Repository(_detailsAt(aisleThree));
    await tester.pumpWidget(_app(
      repository,
      // Mirrors AppShell: tabs draw under a floating bar (extendBody).
      wrap: (runner) => Scaffold(
        extendBody: true,
        body: runner,
        bottomNavigationBar: const SizedBox(height: 96),
      ),
    ));
    await tester.pumpAndSettle();

    final save = tester.getRect(find.byKey(const Key('inspection-save-next')));
    expect(save.bottom, lessThanOrEqualTo(932 - 96));
  });

  testWidgets('Next and Back are 56 px tall for a thumb outdoors',
      (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(_Repository(_detailsAt(aisleThree + 2))));
    await tester.pumpAndSettle();
    for (final key in <String>['inspection-save-next', 'inspection-previous']) {
      expect(
        tester.getSize(find.byKey(Key(key))).height,
        greaterThanOrEqualTo(56),
      );
    }
    await openFullMap(tester, station: aisleThree + 2);
    for (final key in <String>[
      'inspection-map-next',
      'inspection-map-previous'
    ]) {
      expect(
        tester.getSize(find.byKey(Key(key))).height,
        greaterThanOrEqualTo(56),
      );
    }
  });

  testWidgets('the map turns with the walk; north up is remembered',
      (tester) async {
    phone(tester);
    final store = InMemoryCacheStore();
    final station = aisleThree + 1;
    await tester
        .pumpWidget(_app(_Repository(_detailsAt(station)), store: store));
    await tester.pumpAndSettle();
    // Walk up by default: the north arrow shows on the small map.
    expect(
      find.descendant(
        of: find.byKey(const Key('inspection-walk-card')),
        matching: find.byKey(const Key('inspection-map-north')),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('inspection-open-map')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inspection-map-orientation')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspection-map-north')), findsNothing);
    expect(
      await tester.runAsync(() => store.read('awf_inspection_walk_up')),
      'false',
    );

    // Taps still find trees, north up.
    final viewer = tester.widget<InteractiveViewer>(
      find.byKey(const Key('inspection-walk-map-viewer')),
    );
    viewer.transformationController!.value = Matrix4.identity();
    await tester.pump();
    final project = projector(tester, 0);
    await tester.tapAt(project(walk.station(station).first));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspection-issue-done')), findsOneWidget);
    await tester.tap(find.byKey(const Key('inspection-issue-done')));
    await tester.pumpAndSettle();

    // Opening again keeps north up.
    await tester.pumpWidget(const SizedBox());
    await tester
        .pumpWidget(_app(_Repository(_detailsAt(station)), store: store));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspection-map-north')), findsNothing);
  });

  for (final locale in <Locale>[const Locale('en'), const Locale('ar')]) {
    testWidgets(
        'every special character has a bundled font (${locale.languageCode})',
        (tester) async {
      phone(tester);
      final station = aisleThree + 2;
      await tester.pumpWidget(_app(
        _Repository(_detailsAt(station)),
        locale: locale,
        wrap: (runner) => TreeRecordScope(repository: _Grades(), child: runner),
      ));
      await tester.pumpAndSettle();
      expect(textsWithoutBundledFont(tester), isEmpty, reason: 'walk screen');

      final tree = walk.station(station).first;
      await tester.tap(find.byKey(Key('inspection-report-${tree.treeId}')));
      await tester.pumpAndSettle();
      expect(textsWithoutBundledFont(tester), isEmpty, reason: 'issue sheet');
      await tester.tap(find.byKey(const Key('inspection-issue-done')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('inspection-open-map')));
      await tester.pumpAndSettle();
      expect(textsWithoutBundledFont(tester), isEmpty, reason: 'full map');
    });
  }

  testWidgets('an optional grade picked in the walk is sent after the station',
      (tester) async {
    phone(tester);
    final station = aisleThree + 2;
    final repository = _Repository(_detailsAt(station));
    final records = _Grades();
    await tester.pumpWidget(_app(
      repository,
      wrap: (runner) => TreeRecordScope(repository: records, child: runner),
    ));
    await tester.pumpAndSettle();
    final tree = walk.station(station).first;
    await tester.tap(find.byKey(Key('inspection-report-${tree.treeId}')));
    await tester.pumpAndSettle();
    // Nothing is picked until the inspector chooses.
    final good = find.descendant(
      of: find.byKey(Key('inspection-grade-${tree.treeId}')),
      matching: find.byKey(const Key('tree-grade-good')),
    );
    expect(tester.widget<TreeGradeOption>(good).selected, isFalse);
    await tester.tap(good);
    await tester.pumpAndSettle();
    expect(tester.widget<TreeGradeOption>(good).selected, isTrue);
    await tester.tap(find.byKey(const Key('inspection-issue-done')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(Key('inspection-tile-grade-${tree.treeId}')),
      findsOneWidget,
    );
    expect(records.grades, isEmpty);

    await tester.tap(find.byKey(const Key('inspection-save-next')));
    await tester.pumpAndSettle();
    expect(repository.saved[station], isNotNull);
    expect(records.grades, <String>['${tree.treeId} good session']);
    // Healthy is still healthy: a grade is not an issue.
    expect(repository.saved[station]!.every((r) => r.noNewIssueFound), isTrue);
  });

  OperationalContext inspectorAs(FarmRole role) => OperationalContext(
        profile: const UserProfile(
            id: 'worker', fullName: 'Inspector', isActive: true),
        memberships: <FarmMembership>[
          FarmMembership(
            id: 'membership',
            profileId: 'worker',
            role: role,
            isActive: true,
            farm: const FarmSummary(
              id: 'farm',
              name: 'Al Wahat',
              code: 'AL-WAHAT',
              timezone: 'Africa/Cairo',
            ),
          ),
        ],
      );

  testWidgets(
      'an owner inspecting can count new offshoots, sent after the '
      'station', (tester) async {
    phone(tester);
    final station = aisleThree + 2;
    final repository = _Repository(_detailsAt(station));
    final records = _Grades();
    await tester.pumpWidget(OperationalContextScope(
      contextData: inspectorAs(FarmRole.owner),
      child: _app(
        repository,
        wrap: (runner) => TreeRecordScope(repository: records, child: runner),
      ),
    ));
    await tester.pumpAndSettle();
    final tree = walk.station(station).last;
    await tester.tap(find.byKey(Key('inspection-report-${tree.treeId}')));
    await tester.pumpAndSettle();
    expect(textsWithoutBundledFont(tester), isEmpty);

    final stepper = find.byKey(Key('inspection-offshoots-${tree.treeId}'));
    Finder inStepper(String key) =>
        find.descendant(of: stepper, matching: find.byKey(Key(key)));
    // Not counted until the owner taps.
    expect(tester.widget<Text>(inStepper('tree-offshoots-count')).data, '—');
    for (var tap = 0; tap < 3; tap++) {
      await tester.tap(inStepper('tree-offshoots-plus'));
      await tester.pump();
    }
    await tester.tap(inStepper('tree-offshoots-minus'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(inStepper('tree-offshoots-count')).data, '2');
    await tester.tap(find.byKey(const Key('inspection-issue-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('inspection-tile-offshoots-${tree.treeId}')),
        findsOneWidget);
    expect(find.text('2 new offshoots'), findsOneWidget);
    expect(find.text('Edit check'), findsOneWidget);
    expect(records.offshoots, isEmpty);

    await tester.tap(find.byKey(const Key('inspection-save-next')));
    await tester.pumpAndSettle();
    expect(records.offshoots, <String>['${tree.treeId} 2']);
    // The count names its inspection, like the grade does.
    expect(records.offshootSessions, <String?>['session']);
    expect(records.grades, isEmpty);
    expect(repository.saved[station]!.every((r) => r.noNewIssueFound), isTrue);
  });

  testWidgets('a cleared offshoot count is not sent', (tester) async {
    phone(tester);
    final station = aisleThree + 2;
    final repository = _Repository(_detailsAt(station));
    final records = _Grades();
    await tester.pumpWidget(OperationalContextScope(
      contextData: inspectorAs(FarmRole.owner),
      child: _app(
        repository,
        wrap: (runner) => TreeRecordScope(repository: records, child: runner),
      ),
    ));
    await tester.pumpAndSettle();
    final tree = walk.station(station).first;
    await tester.tap(find.byKey(Key('inspection-report-${tree.treeId}')));
    await tester.pumpAndSettle();
    final stepper = find.byKey(Key('inspection-offshoots-${tree.treeId}'));
    Finder inStepper(String key) =>
        find.descendant(of: stepper, matching: find.byKey(Key(key)));
    // From "not counted", minus records zero.
    await tester.tap(inStepper('tree-offshoots-minus'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(inStepper('tree-offshoots-count')).data, '0');
    await tester.tap(inStepper('tree-offshoots-clear'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(inStepper('tree-offshoots-count')).data, '—');
    await tester.tap(find.byKey(const Key('inspection-issue-done')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inspection-save-next')));
    await tester.pumpAndSettle();
    expect(repository.saved[station], isNotNull);
    expect(records.offshoots, isEmpty);
  });

  // Dec 30: offline in Section C the walk showed neither a tree's health
  // nor its offshoots. Both come from what the phone keeps.
  testWidgets(
      'offline, the walk shows each tree as it is now: health, '
      'grade and the owner\'s last offshoot count', (tester) async {
    phone(tester);
    final station = aisleThree + 2;
    final tree = walk.station(station).first;
    final countedAt = DateTime.utc(2026, 12, 20, 9);
    final hierarchy = _snapshot.hierarchy;
    final snapshot = FarmHierarchySnapshot(
      hierarchy: FarmHierarchy(
        farmId: hierarchy.farmId,
        sections: hierarchy.sections,
        zones: hierarchy.zones,
        trees: <FarmTreeRecord>[
          for (final record in hierarchy.trees)
            record.id == tree.treeId
                ? record
                    .withHealth(TreeHealthStatus.stunted)
                    .withGrade(TreeGrade.good, countedAt)
                : record,
        ],
        plantingPits: hierarchy.plantingPits,
      ),
      source: FarmHierarchySource.cache,
    );
    // The counts the phone kept from the last time it was online; the
    // server can't be reached now.
    final cache = InMemoryCacheStore();
    await cache.write(
      '${privateCachePrefix}offshoots:farm',
      jsonEncode(<String, Object?>{
        tree.treeId: <String, Object?>{
          'offshoot_count': 4,
          'counted_at': countedAt.toIso8601String(),
        },
      }),
    );
    final offshoots = OffshootController(
      repository: _OfflineOffshoots(),
      farmId: 'farm',
      cache: cache,
    );
    addTearDown(offshoots.dispose);
    await tester.runAsync(offshoots.load);
    expect(offshoots.error, isNotNull);

    await tester.pumpWidget(OperationalContextScope(
      contextData: inspectorAs(FarmRole.owner),
      child: _app(
        _Repository(_detailsAt(station)),
        wrap: (runner) => TreeRecordScope(
          repository: _Grades(),
          child: OffshootScope(
            controller: offshoots,
            child: FarmHierarchyScope(snapshot: snapshot, child: runner),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // On the tree's card at the station.
    expect(
      find.descendant(
        of: find.byKey(Key('inspection-tile-health-${tree.treeId}')),
        matching: find.text('Stunted'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(Key('inspection-tile-grade-now-${tree.treeId}')),
        findsOneWidget);
    expect(
      tester
          .widget<Text>(
              find.byKey(Key('inspection-tile-offshoots-now-${tree.treeId}')))
          .data,
      '4 offshoots',
    );

    // And in full when the tree is opened.
    await tester.tap(find.byKey(Key('inspection-report-${tree.treeId}')));
    await tester.pumpAndSettle();
    final now = find.byKey(Key('inspection-tree-now-${tree.treeId}'));
    expect(now, findsOneWidget);
    Finder inNow(String key, Finder matching) => find.descendant(
        of: find.descendant(of: now, matching: find.byKey(Key(key))),
        matching: matching);
    expect(inNow('inspection-tree-now-health', find.text('Stunted')),
        findsOneWidget);
    expect(inNow('inspection-tree-now-grade', find.textContaining('Good')),
        findsOneWidget);
    expect(inNow('inspection-tree-now-offshoots', find.textContaining('4 on ')),
        findsOneWidget);
    expect(find.byKey(const Key('inspection-tree-now-issues')), findsOneWidget);
  });

  testWidgets('the tree now card leaves offshoots out for other inspectors',
      (tester) async {
    phone(tester);
    final station = aisleThree + 2;
    await tester.pumpWidget(OperationalContextScope(
      contextData: inspectorAs(FarmRole.agriculturalEngineer),
      child: _app(
        _Repository(_detailsAt(station)),
        wrap: (runner) =>
            FarmHierarchyScope(snapshot: _snapshot, child: runner),
      ),
    ));
    await tester.pumpAndSettle();
    final tree = walk.station(station).first;
    expect(find.byKey(Key('inspection-tile-health-${tree.treeId}')),
        findsOneWidget);
    await tester.tap(find.byKey(Key('inspection-report-${tree.treeId}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inspection-tree-now-health')), findsOneWidget);
    expect(
        find.byKey(const Key('inspection-tree-now-offshoots')), findsNothing);
  });

  testWidgets('offshoots are hidden from inspectors who are not the owner',
      (tester) async {
    phone(tester);
    final station = aisleThree + 2;
    await tester.pumpWidget(OperationalContextScope(
      contextData: inspectorAs(FarmRole.agriculturalEngineer),
      child: _app(
        _Repository(_detailsAt(station)),
        wrap: (runner) => TreeRecordScope(repository: _Grades(), child: runner),
      ),
    ));
    await tester.pumpAndSettle();
    final tree = walk.station(station).first;
    await tester.tap(find.byKey(Key('inspection-report-${tree.treeId}')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('inspection-grade-${tree.treeId}')), findsOneWidget);
    expect(
        find.byKey(Key('inspection-offshoots-${tree.treeId}')), findsNothing);
  });

  testWidgets('a manager watching another inspector sees the walk map',
      (tester) async {
    phone(tester);
    final repository = _Repository(_detailsAt(aisleThree + 3));
    final operational = OperationalContext(
      profile:
          const UserProfile(id: 'manager', fullName: 'Manager', isActive: true),
      memberships: const <FarmMembership>[
        FarmMembership(
          id: 'membership',
          profileId: 'manager',
          role: FarmRole.owner,
          isActive: true,
          farm: FarmSummary(
            id: 'farm',
            name: 'Al Wahat',
            code: 'AL-WAHAT',
            timezone: 'Africa/Cairo',
          ),
        ),
      ],
    );
    await tester.pumpWidget(OperationalContextScope(
      contextData: operational,
      child: _app(repository),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inspection-takeover')), findsOneWidget);
    expect(find.byKey(const Key('inspection-walk-map')), findsOneWidget);
    expect(find.byKey(const Key('inspection-save-next')), findsNothing);
  });

  testWidgets('opens the lowest unsaved station whatever the item order',
      (tester) async {
    phone(tester);
    // Like a real session: 1-7 and 147-153 saved, items newest first
    // (postgrest 2.x sorts descending by default).
    final details = _detailsAt(8, alsoSaved: {147, 148, 149, 150, 151, 152});
    final reversed = InspectionDetails(
      session: details.session,
      items: details.items.reversed.toList(growable: false),
    );
    final repository = _Repository(reversed);
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();

    expect(find.text('Station 8 of 153'), findsOneWidget);
    expect(
      find.text('Aisle 1 of 8 · station 8 of 22 in this aisle'),
      findsOneWidget,
    );
  });

  testWidgets('the map shows the section irrigation network with a legend',
      (tester) async {
    phone(tester);
    final map = FarmMapData.fromJson(
      jsonDecode(File('assets/data/al_wahat_map_data.json').readAsStringSync())
          as Map<String, Object?>,
    );
    await tester.pumpWidget(_app(_Repository(_detailsAt(5)), map: map));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('inspection-open-map')));
    await tester.pumpAndSettle();
    expect(find.text('Irrigation line'), findsOneWidget);
    expect(find.text('Valve'), findsOneWidget);
    expect(find.text('Flush valve'), findsOneWidget);
  });

  testWidgets('without the map asset the legend leaves the network out',
      (tester) async {
    phone(tester);
    await tester.pumpWidget(_app(_Repository(_detailsAt(5))));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('inspection-open-map')));
    await tester.pumpAndSettle();
    expect(find.text('Irrigation line'), findsNothing);
    expect(find.text('Current station'), findsOneWidget);
  });

  testWidgets('walk screen golden: compact header, full-width map', (
    tester,
  ) async {
    for (final (family, asset) in <(String, String)>[
      ('Inter', 'assets/fonts/Inter-Variable.ttf'),
      ('LibreBaskerville', 'assets/fonts/LibreBaskerville-Variable.ttf'),
      ('NotoSansArabic', 'assets/fonts/NotoSansArabic-Variable.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ('AwfIcons', 'assets/fonts/AwfIcons.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(
      _Repository(_detailsAt(1)),
      locale: const Locale('ar'),
      wrap: (runner) => FarmHierarchyScope(snapshot: _snapshot, child: runner),
    ));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(InspectionRunnerScreen),
      matchesGoldenFile('../goldens/inspection_walk_ar_390x844.png'),
    );

    // The full map opens zoomed in on the station, with the walk panel.
    await tester.tap(find.byKey(const Key('inspection-open-map')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(InspectionWalkMapPage),
      matchesGoldenFile('../goldens/inspection_full_map_ar_390x844.png'),
    );
  });

  testWidgets('tree check golden: grade, owner offshoots and issues (ar)', (
    tester,
  ) async {
    for (final (family, asset) in <(String, String)>[
      ('Inter', 'assets/fonts/Inter-Variable.ttf'),
      ('LibreBaskerville', 'assets/fonts/LibreBaskerville-Variable.ttf'),
      ('NotoSansArabic', 'assets/fonts/NotoSansArabic-Variable.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ('AwfIcons', 'assets/fonts/AwfIcons.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(OperationalContextScope(
      contextData: inspectorAs(FarmRole.owner),
      child: _app(
        _Repository(_detailsAt(1)),
        locale: const Locale('ar'),
        wrap: (runner) => TreeRecordScope(
          repository: _Grades(),
          child: FarmHierarchyScope(snapshot: _snapshot, child: runner),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final tree = walk.station(1).first;
    await tester.tap(find.byKey(Key('inspection-report-${tree.treeId}')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byKey(Key('inspection-grade-${tree.treeId}')),
      matching: find.byKey(const Key('tree-grade-good')),
    ));
    await tester.pump();
    await tester.tap(find.descendant(
      of: find.byKey(Key('inspection-offshoots-${tree.treeId}')),
      matching: find.byKey(const Key('tree-offshoots-plus')),
    ));
    await tester.pumpAndSettle();
    expect(textsWithoutBundledFont(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../goldens/inspection_tree_check_ar_390x844.png'),
    );
  });

  // INSPECTION_SPEED_PLAN.md: Next never waits for the internet.
  testWidgets(
      'weak internet: Next moves on at once and the station waits '
      'on the phone', (tester) async {
    phone(tester);
    final station = aisleThree;
    final online = ConnectivityController(_Status(NetworkStatus.online));
    final offline = ConnectivityController(_Status(NetworkStatus.offline));
    await tester.runAsync(() async {
      await online.start();
      await offline.start();
    });
    addTearDown(online.dispose);
    addTearDown(offline.dispose);
    final outbox = InMemoryOutboxStore();
    final server = _HangingServer(_detailsAt(station));
    final repository = OfflineInspectionRepository(
      inner: server,
      cache: InMemoryCacheStore(),
      outbox: outbox,
      connectivity: online,
      syncEngine: SyncEngine(
        outbox: outbox,
        executor: _NoExecutor(),
        connectivity: offline,
      ),
      evidenceStorage: _NoUploads(),
      pendingPhotos: InMemoryPendingPhotoStore(),
      userId: 'worker',
    );

    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
    expect(find.text('Station $station of 153'), findsOneWidget);

    await tester.tap(find.text('All healthy · next'));
    // No waiting on the server: a few frames are enough.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Station ${station + 1} of 153'), findsOneWidget);
    expect(server.saves, 0);
    final pending = await tester.runAsync(outbox.pending);
    expect(pending!.single.kind, PendingMutationKind.saveInspectionStation);
    expect(pending.single.payload['stationIndex'], station);
  });
}

class _Status implements ConnectivityService {
  _Status(this.status);
  final NetworkStatus status;

  @override
  Future<NetworkStatus> current() async => status;

  @override
  Stream<NetworkStatus> get changes => const Stream<NetworkStatus>.empty();
}

class _NoExecutor implements MutationExecutor {
  @override
  Future<void> execute(PendingMutation mutation) async {}
}

class _NoUploads implements TaskEvidenceStorage {
  @override
  Future<String> upload({
    required String userId,
    required String farmId,
    required String taskId,
    required PreparedTaskEvidence evidence,
  }) =>
      Completer<String>().future;
}

/// Answers the first download, then never answers anything: a phone on a
/// connection that reaches nothing.
class _HangingServer implements InspectionRepository {
  _HangingServer(this.details);
  final InspectionDetails details;
  var _loads = 0;
  int saves = 0;

  @override
  Future<InspectionDetails> loadByTask(String taskId) {
    _loads++;
    return _loads == 1
        ? Future<InspectionDetails>.value(details)
        : Completer<InspectionDetails>().future;
  }

  @override
  Future<void> saveStation(
    String sessionId,
    int stationIndex,
    List<InspectionTreeResult> results, {
    String? opId,
    Map<String, PreparedTaskEvidence> photos = const {},
    String? userId,
    String? farmId,
    String? taskId,
  }) {
    saves++;
    return Completer<void>().future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Completer<void>().future;
}
