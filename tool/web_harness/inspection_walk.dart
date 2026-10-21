// A login-free page showing the real inspection walk screen for section A
// (trees from the bundled farm map), with in-memory storage and a fake
// repository, so its frames and memory can be measured in a browser:
//
//   flutter build web --profile --web-renderer canvaskit \
//     -t tool/web_harness/inspection_walk.dart \
//     --no-web-resources-cdn -o /tmp/walk_harness
//
// Copy test/fixtures/full_farm_hierarchy.json to fixture.json next to it,
// serve it over http://localhost and open it in Chrome. Nothing is sent
// anywhere.
import 'dart:async';
import 'dart:convert';

import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/app_services.dart';
import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/core/connectivity/connectivity_service.dart';
import 'package:al_wahat_farm_flutter/core/l10n/locale_controller.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/inspections/data/inspection_repository.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_models.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_route_planner.dart';
import 'package:al_wahat_farm_flutter/features/inspections/presentation/inspection_repository_scope.dart';
import 'package:al_wahat_farm_flutter/features/inspections/domain/inspection_walk.dart';
import 'package:al_wahat_farm_flutter/features/inspections/presentation/inspection_runner_screen.dart';
import 'package:al_wahat_farm_flutter/features/inspections/presentation/inspection_walk_map.dart';
import 'package:al_wahat_farm_flutter/features/map/data/map_asset_repository.dart';
import 'package:al_wahat_farm_flutter/features/sync/data/outbox_store.dart';
import 'package:al_wahat_farm_flutter/features/sync/data/pending_photo_store.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_evidence.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:http/http.dart' as http;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final map = await const MapAssetRepository().load();
  final now = DateTime.utc(2026, 10, 21);
  final section = FarmSection(
    id: 'section-a',
    farmId: 'farm',
    code: 'A',
    name: 'Section A',
    sortOrder: 1,
    isActive: true,
    createdAt: now,
    updatedAt: now,
  );
  // The bundled map has no trees (the live app takes them from the
  // database), so section A comes from the test fixture, served next to
  // the page as fixture.json.
  final fixture = jsonDecode(
    (await http.get(Uri.base.resolve('fixture.json'))).body,
  )! as Map<String, Object?>;
  final trees = <FarmTreeRecord>[
    for (final row in (fixture['trees']! as List<Object?>)
        .cast<Map<String, Object?>>())
      if (row['section'] == 'A')
        FarmTreeRecord(
          id: row['id']! as String,
          farmId: 'farm',
          sectionId: section.id,
          treeCode: row['code']! as String,
          healthStatus: TreeHealthStatus.healthy,
          type: 'date_palm',
          isActive: true,
          createdAt: now,
          updatedAt: now,
          rowNumber: (row['row']! as num).toInt(),
          treeNumber: (row['number']! as num).toInt(),
          latitude: (row['lat']! as num).toDouble(),
          longitude: (row['lng']! as num).toDouble(),
        ),
  ];
  // The walk map's irrigation network still comes from the bundled map.
  assert(map.valves.isNotEmpty);
  final route =
      const InspectionRoutePlanner().plan(section: section, trees: trees);
  const current = 6;
  final items = route.items
      .map((item) => InspectionSessionItem(
            id: 'item-${item.sequenceIndex}',
            sessionId: 'session',
            routeItem: item,
            status: item.stationIndex < current
                ? InspectionItemStatus.inspected
                : InspectionItemStatus.pending,
            noNewIssueFound: item.stationIndex < current,
          ))
      .toList(growable: false);
  final details = InspectionDetails(
    session: InspectionSession(
      id: 'session',
      farmId: 'farm',
      sectionId: section.id,
      taskId: 'task-id',
      inspectorProfileId: 'worker',
      createdByProfileId: 'manager',
      startingTreeId: route.startingTreeId,
      status: InspectionSessionStatus.inProgress,
      routeVersion: 2,
      totalStations: route.stationCount,
      totalTrees: route.treeCount,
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
  // ?only=map: the walk map alone, to find what keeps redrawing.
  final only = Uri.base.queryParameters['only'];
  if (only != null) {
    final walk = InspectionWalk(route.items);
    final rotation = walk.walkUpRotation(current) ?? 0;
    runApp(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 360,
            height: 260,
            child: InspectionWalkMap(
              walk: walk,
              marks: const {},
              currentStation: current,
              semanticsLabel: 'map',
              rotation: only == 'north' ? 0 : rotation,
              followStation: true,
            ),
          ),
        ),
      ),
    ));
    return;
  }
  Timer(const Duration(seconds: 6), _reportSymbols);
  final cache = InMemoryCacheStore();
  final connectivity = ConnectivityController(PlatformConnectivityService());
  unawaited(connectivity.start());
  runApp(
    AppServicesScope(
      services: AppServices(
        cacheStore: cache,
        outbox: InMemoryOutboxStore(),
        pendingPhotos: InMemoryPendingPhotoStore(),
        connectivity: connectivity,
        locale: LocaleController(cache),
        persistentStorageAvailable: true,
      ),
      child: InspectionRepositoryScope(
        repository: _Repository(details),
        child: MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const InspectionRunnerScreen(taskId: 'task-id'),
        ),
      ),
    ),
  );
}

/// Prints every text on screen with a character from U+00A0 up, and its
/// fonts: the web engine downloads a fallback font for those.
void _reportSymbols() {
  void visit(RenderObject object) {
    if (object is RenderParagraph) {
      final text = object.text.toPlainText();
      final odd = text.runes.where((rune) => rune >= 160).toSet();
      if (odd.isNotEmpty) {
        final style = object.text.style;
        // ignore: avoid_print
        print('[symbols] ${odd.map((r) => 'U+${r.toRadixString(16)}').join(',')} '
            'family=${style?.fontFamily} fallback=${style?.fontFamilyFallback} '
            'text="${text.replaceAll('\n', ' ')}"');
      }
    }
    object.visitChildren(visit);
  }

  visit(RendererBinding.instance.renderView);
}

class _Repository implements InspectionRepository {
  _Repository(this.details);

  final InspectionDetails details;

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
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
