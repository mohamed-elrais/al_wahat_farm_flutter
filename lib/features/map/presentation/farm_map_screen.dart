import 'dart:async';
import 'dart:math' as math;

import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/app_services.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/l10n/domain_labels.dart';
import 'package:al_wahat_farm_flutter/core/location/location_service.dart';
import 'package:al_wahat_farm_flutter/core/logging/safe_log.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/paper_background.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/farm/presentation/farm_hierarchy_gate.dart';
import 'package:al_wahat_farm_flutter/features/map/data/map_asset_repository.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/farm_map_data.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/map_projection.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/projected_map.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/tree_reconciliation.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/tiled_map_layer.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/issue_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/issue_workspace.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/planting_pits/data/planting_pit_repository.dart';
import 'package:al_wahat_farm_flutter/features/planting_pits/domain/planting_pit.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/tree_identity.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_detail_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_photo_repository.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FarmMapScreen extends StatefulWidget {
  const FarmMapScreen({
    this.mapFuture,
    this.focus,
    this.showIssues = false,
    this.plantingPitRepository,
    this.location = const DeviceLocationService(),
    this.treePhotos,
    super.key,
  });

  final Future<ProjectedFarmMap>? mapFuture;

  /// Defaults to Supabase; null in tests without it hides the Photos button.
  final TreePhotoRepository? treePhotos;
  final LocationService location;
  final PlantingPitRepository? plantingPitRepository;

  /// Deep-link focus request: `tree:<id>`, `zone:<uuid>` or
  /// `section:<id|uuid>`. Applied once after the map loads; unknown ids are
  /// a graceful no-op.
  final String? focus;

  /// Opens with the active-issue layer on (`/map?issues=1`, from the
  /// dashboard).
  final bool showIssues;

  @override
  State<FarmMapScreen> createState() => _FarmMapScreenState();
}

class _FarmMapScreenState extends State<FarmMapScreen> {
  late final Future<ProjectedFarmMap> _map;
  final _transformation = TransformationController();
  String? _section;
  FarmTree? _selectedTree;
  PlantingPit? _selectedPlantingPit;
  NetworkValve? _selectedValve;
  bool _trees = true;
  bool _plantingPits = true;
  bool _irrigation = true;
  bool _utilities = true;
  bool _valves = true;
  bool _flushValves = false;
  bool _waterSupply = false;
  bool _issueFilter = false;
  bool _showIssueMatchesOnly = false;

  /// What trees are coloured by; remembered on the device.
  MapColorBy _colorBy = MapColorBy.zone;
  bool _colorByLoaded = false;
  static const _colorByKey = 'awf_map_color_by';
  late final TreePhotoRepository? _treePhotos =
      widget.treePhotos ?? SupabaseTreePhotoRepository.shared();

  /// Issue filters; an empty set means all (TREES_AND_WALK_PLAN.md).
  Set<TreeIssueType> _issueTypes = const <TreeIssueType>{};
  Set<String> _issueSections = const <String>{};
  IssueSeverity? _issueSeverity;
  TreeIssueStatus? _issueStatus;
  ProjectedFarmMap? _lastAssetMap;
  FarmHierarchy? _lastLiveHierarchy;
  ProjectedFarmMap? _lastReconciledMap;
  FarmMapCompositionResult? _composition;
  ProjectedFarmMap? _lastPitMap;
  FarmHierarchy? _lastPitHierarchy;
  List<ProjectedPlantingPit>? _lastProjectedPits;
  String? _pendingFocus;
  bool _needsRefit = false;
  bool _fullScreenOpen = false;
  ValueListenable<bool>? _visibility;
  late final LocationWatcher _location = LocationWatcher(widget.location);
  bool _locationPreferenceLoaded = false;

  PlantingPitRepository get _plantingPitRepository =>
      widget.plantingPitRepository ??
      SupabasePlantingPitRepository(Supabase.instance.client);

  @override
  void initState() {
    super.initState();
    _pendingFocus = widget.focus;
    _issueFilter = widget.showIssues;
    _map = widget.mapFuture ??
        const MapAssetRepository().load().then(ProjectedFarmMap.new);
  }

  @override
  void didUpdateWidget(FarmMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new deep link while the map tab is alive re-arms the focus.
    if (widget.focus != oldWidget.focus && widget.focus != null) {
      _pendingFocus = widget.focus;
    }
    if (widget.showIssues && !oldWidget.showIssues) _issueFilter = true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The shell keeps this screen alive in an IndexedStack; TickerMode
    // flips to disabled when the user leaves the tab, which is our signal
    // to drop ephemeral state (selection, highlight, filter, camera).
    final services = AppServicesScope.maybeOf(context);
    if (!_locationPreferenceLoaded && services != null) {
      _locationPreferenceLoaded = true;
      unawaited(_location.restore(services.cacheStore));
    }
    if (!_colorByLoaded && services != null) {
      _colorByLoaded = true;
      unawaited(services.cacheStore.read(_colorByKey).then((value) {
        if (mounted) setState(() => _colorBy = MapColorBy.fromStorage(value));
      }));
    }
    final notifier = TickerMode.getNotifier(context);
    if (!identical(notifier, _visibility)) {
      _visibility?.removeListener(_handleVisibilityChanged);
      _visibility = notifier..addListener(_handleVisibilityChanged);
    }
  }

  void _handleVisibilityChanged() {
    if (_visibility?.value != false || !mounted) return;
    // Entering full-screen also disables tickers below the pushed route;
    // that is not "leaving the map".
    if (_fullScreenOpen) return;
    setState(() {
      _selectedTree = null;
      _selectedPlantingPit = null;
      _selectedValve = null;
      _section = null;
      _pendingFocus = null;
      _needsRefit = true; // default camera on the next visit
    });
  }

  @override
  void dispose() {
    _visibility?.removeListener(_handleVisibilityChanged);
    _location.dispose();
    _transformation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PaperBackground(
        child: FutureBuilder<ProjectedFarmMap>(
          future: _map,
          builder:
              (BuildContext context, AsyncSnapshot<ProjectedFarmMap> snapshot) {
            if (snapshot.hasError) return _MapError(error: snapshot.error!);
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final assetMap = snapshot.data!;
            final liveHierarchy =
                FarmHierarchyScope.maybeOf(context)?.hierarchy;
            final map = _effectiveMap(assetMap, liveHierarchy);
            final plantingPits = _projectPlantingPits(map, liveHierarchy);
            final issueController = IssueWorkspaceScope.maybeOf(context);
            final allIssues =
                issueController?.allIssues ?? const <TreeIssueSummary>[];
            final activeIssueTreeIds =
                allIssues.map((issue) => issue.treeId).toSet();
            final matchingIssues = _matchingIssues(allIssues);
            final issueMarkers =
                _issueFilter ? _issueMarkers(matchingIssues) : null;
            final pitCountsBySection = <String, int>{};
            for (final projected in plantingPits) {
              if (projected.pit.status == PlantingPitStatus.cancelled) continue;
              pitCountsBySection.update(
                projected.sectionCode,
                (count) => count + 1,
                ifAbsent: () => 1,
              );
            }
            final manager = OperationalContextScope.maybeOf(context)
                    ?.selectedMembership
                    .role
                    .canManageTasks ??
                false;
            final showDataWarning =
                manager && (_composition?.hasDiscrepancies ?? false);
            return LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final focus = _pendingFocus;
                if (focus != null) {
                  _pendingFocus = null;
                  _needsRefit = false;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    _applyFocus(map, focus, constraints.biggest);
                    // Consume the deep link so the route no longer carries
                    // it: re-opening the map later starts from the default
                    // state, and re-sending the same focus works again.
                    GoRouter.maybeOf(context)?.go('/map');
                  });
                } else if (_needsRefit) {
                  _needsRefit = false;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _fit(map, null, constraints.biggest);
                  });
                }
                final wide = constraints.maxWidth >= AppBreakpoints.tablet;
                final highlights = _highlights(map);
                final canvas = _MapPanel(
                  map: map,
                  transformation: _transformation,
                  location: _location,
                  section: _section,
                  selectedTree: _selectedTree,
                  plantingPits: plantingPits,
                  selectedPlantingPit: _selectedPlantingPit,
                  selectedValveId: _selectedValve?.assetId,
                  highlightZones: highlights.zones,
                  highlightSubmains: highlights.submains,
                  highlightLine: highlights.line,
                  issueMarkers: issueMarkers,
                  issueSemanticLabels:
                      _issueSemanticLabels(context, map, issueMarkers),
                  issueSemanticsLabel: issueMarkers == null
                      ? null
                      : context.l10n.mapIssueLayerSemantics(
                          issueMarkers.length,
                          matchingIssues.length,
                        ),
                  showIssueMatchesOnly: _showIssueMatchesOnly,
                  showTrees: _trees,
                  showPlantingPits: _plantingPits,
                  showIrrigation: _irrigation,
                  showUtilities: _utilities,
                  showValves: _valves,
                  showFlushValves: _flushValves,
                  showWaterSupply: _waterSupply,
                  colorBy: _colorBy,
                  onTapTree: (tree) => _selectTree(tree),
                  onTapPlantingPit: (pit) => _selectPlantingPit(pit),
                  onTapValve: (valve) => _selectValve(map, valve),
                  onTapMiss: () {
                    if (_selectedValve != null) {
                      setState(() => _selectedValve = null);
                    }
                  },
                );
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    wide ? 20 : 10,
                    12,
                    wide ? 20 : 10,
                    90,
                  ),
                  child: Column(
                    children: <Widget>[
                      _MapHeader(
                        map: map,
                        section: _section,
                        plantingPitCount: _section == null
                            ? 0
                            : pitCountsBySection[_section] ?? 0,
                        trees: _trees,
                        plantingPits: _plantingPits,
                        irrigation: _irrigation,
                        utilities: _utilities,
                        valves: _valves,
                        flushValves: _flushValves,
                        waterSupply: _waterSupply,
                        colorBy: _colorBy,
                        onColorBy: _setColorBy,
                        onFullScreen: () => _openFullScreen(map),
                        onTrees: (value) => setState(() => _trees = value),
                        onPlantingPits: (value) =>
                            setState(() => _plantingPits = value),
                        onIrrigation: (value) =>
                            setState(() => _irrigation = value),
                        onUtilities: (value) =>
                            setState(() => _utilities = value),
                        onValves: (value) => setState(() => _valves = value),
                        onFlushValves: (value) =>
                            setState(() => _flushValves = value),
                        onWaterSupply: (value) =>
                            setState(() => _waterSupply = value),
                      ),
                      const SizedBox(height: 8),
                      _SectionFilter(
                        sections: map.data.sections,
                        plantingPitCounts: pitCountsBySection,
                        selected: _section,
                        onSelected: (section) {
                          setState(() {
                            _section = section;
                            _selectedTree = null;
                            _selectedPlantingPit = null;
                          });
                          _fit(map, section, constraints.biggest);
                        },
                      ),
                      if (activeIssueTreeIds.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            FilterChip(
                              key: const Key('map-active-issue-layer'),
                              selected: _issueFilter,
                              avatar: const Icon(
                                Icons.report_problem_outlined,
                                size: 18,
                              ),
                              label: Text(_issueChipLabel(allIssues)),
                              onSelected: (value) => setState(() {
                                _issueFilter = value;
                                if (!value) _showIssueMatchesOnly = false;
                              }),
                            ),
                            if (_issueFilter)
                              OutlinedButton.icon(
                                key: const Key('map-issue-filters'),
                                onPressed: () => _showIssueFilters(
                                  map: map,
                                  viewport: constraints.biggest,
                                ),
                                icon: const Icon(Icons.tune, size: 18),
                                label: Text(context.l10n.mapIssueFilters(
                                  _activeIssueFilterCount,
                                )),
                              ),
                          ],
                        ),
                      ],
                      if (manager && _liveSectionFor(_section) != null) ...[
                        const SizedBox(height: 8),
                        _SectionActions(
                          createTaskLabel:
                              context.l10n.mapCreateTaskForSection(_section!),
                          createInspectionLabel:
                              context.l10n.inspectionCreateForSection(
                            _section!,
                          ),
                          addPitLabel:
                              context.l10n.plantingPitAddForSection(_section!),
                          onCreateTask: () => context.go(
                            '/tasks/create?sectionId='
                            '${_liveSectionFor(_section)!.id}',
                          ),
                          onAddPit: () => _showCreatePlantingPit(
                            _liveSectionFor(_section)!,
                          ),
                          onCreateInspection: () => context.go(
                            '/tasks/create-inspection?sectionId='
                            '${_liveSectionFor(_section)!.id}',
                          ),
                        ),
                      ],
                      if (showDataWarning) ...<Widget>[
                        const SizedBox(height: 8),
                        _DiscrepancyBanner(result: _composition!),
                      ],
                      const SizedBox(height: 8),
                      Expanded(
                        child: wide
                            ? Row(
                                children: <Widget>[
                                  Expanded(child: canvas),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 280,
                                    child: _MapSummary(
                                      map: map,
                                      selected: _selectedTree,
                                      selectedZoneLabel: _selectedTree == null
                                          ? null
                                          : _zoneLabel(_selectedTree!),
                                      selectedPlantingPit: _selectedPlantingPit,
                                    ),
                                  ),
                                ],
                              )
                            : canvas,
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      );

  List<ProjectedPlantingPit> _projectPlantingPits(
    ProjectedFarmMap map,
    FarmHierarchy? hierarchy,
  ) {
    if (hierarchy == null) return const <ProjectedPlantingPit>[];
    if (identical(map, _lastPitMap) &&
        identical(hierarchy, _lastPitHierarchy) &&
        _lastProjectedPits != null) {
      return _lastProjectedPits!;
    }
    final result = <ProjectedPlantingPit>[];
    for (final pit in hierarchy.plantingPits) {
      final latitude = pit.latitude;
      final longitude = pit.longitude;
      final section = hierarchy.sectionById(pit.sectionId);
      if (latitude == null ||
          longitude == null ||
          section == null ||
          !map.data.sections.any((item) => item.id == section.code)) {
        continue;
      }
      result.add(
        ProjectedPlantingPit(
          pit: pit,
          sectionCode: section.code,
          point: map.projection.project(
            GeoCoordinate(longitude: longitude, latitude: latitude),
          ),
        ),
      );
    }
    final projected = List<ProjectedPlantingPit>.unmodifiable(result);
    _lastPitMap = map;
    _lastPitHierarchy = hierarchy;
    _lastProjectedPits = projected;
    return projected;
  }

  ProjectedFarmMap _effectiveMap(
    ProjectedFarmMap assetMap,
    FarmHierarchy? liveHierarchy,
  ) {
    if (liveHierarchy == null) {
      _composition = null;
      return assetMap;
    }
    if (identical(assetMap, _lastAssetMap) &&
        identical(liveHierarchy, _lastLiveHierarchy) &&
        _lastReconciledMap != null) {
      return _lastReconciledMap!;
    }

    final result = const FarmMapComposer().compose(
      assetMap.data,
      liveHierarchy,
    );
    final reconciledMap = ProjectedFarmMap(result.data);
    _lastAssetMap = assetMap;
    _lastLiveHierarchy = liveHierarchy;
    _lastReconciledMap = reconciledMap;
    _composition = result;
    SafeLog.event(
      'farm_map_composition',
      data: <String, Object?>{
        'trees': result.data.trees.length,
        'resolved_map_zones': result.resolvedMapZones,
        'discrepancies': result.discrepancies.length,
      },
    );
    return reconciledMap;
  }

  Map<String, String>? _issueSemanticLabels(
    BuildContext context,
    ProjectedFarmMap map,
    Map<String, FarmMapIssueMarker>? markers,
  ) {
    if (markers == null) return null;
    final labels = <String, String>{};
    for (final tree in map.trees) {
      final marker = markers[tree.tree.id];
      if (marker == null) continue;
      labels[tree.tree.id] = context.l10n.mapIssueTreeSemantics(
        tree.tree.code,
        marker.count,
        marker.severity.localizedLabel(context.l10n),
      );
    }
    return labels;
  }

  /// The tree's irrigation zone code (for example IRR-ZCV-SM06-R02-W), or null
  /// when the live hierarchy has no such zone; [TreeIdentity] then shows the
  /// raw zone id.
  String? _zoneLabel(FarmTree tree) {
    final hierarchy = FarmHierarchyScope.maybeOf(context)?.hierarchy;
    if (hierarchy == null) return null;
    for (final zone in hierarchy.zones) {
      if (zone.id == tree.zoneId) return zone.code;
    }
    return null;
  }

  void _selectTree(FarmTree tree, {BuildContext? presentationContext}) {
    setState(() {
      _selectedTree = tree;
      _selectedPlantingPit = null;
      _section = tree.section;
    });
    final hierarchy = FarmHierarchyScope.maybeOf(context)?.hierarchy;
    final operational = OperationalContextScope.maybeOf(context);
    final isLive = hierarchy?.trees.any((item) => item.id == tree.id) ?? false;
    final identity = TreeIdentity.fromMapTree(
      tree,
      farmId: operational?.selectedMembership.farm.id,
      zoneLabel: _zoneLabel(tree),
      gradeSetAt: hierarchy?.trees
          .where((item) => item.id == tree.id)
          .firstOrNull
          ?.gradeSetAt,
    );
    final canManageTasks =
        operational?.selectedMembership.role.canManageTasks ?? false;
    final issueController = IssueWorkspaceScope.maybeOf(context);
    final activeIssues = issueController?.allIssues
            .where((issue) => issue.treeId == tree.id)
            .toList(growable: false) ??
        const <TreeIssueSummary>[];
    final photos = _treePhotos;
    final records = TreeRecordScope.maybeOf(context);
    final hierarchyController = FarmHierarchyScope.maybeControllerOf(context);
    final isOwner = operational?.selectedMembership.role == FarmRole.owner;
    showModalBottomSheet<void>(
      context: presentationContext ?? context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => TreeDetailSheet(
        tree: identity,
        activeIssues: activeIssues,
        loadHistory: issueController == null
            ? null
            : () => issueController.listTreeHistory(tree.id),
        loadPhotos:
            photos == null || !isLive ? null : () => photos.list(tree.id),
        loadOffshoots: records == null || !isLive || !isOwner
            ? null
            : () => records.latestOffshoots(tree.id),
        onEdit: records == null || !isLive || !canManageTasks
            ? null
            : (edit) async {
                final now = DateTime.now();
                if (edit.health case final health?) {
                  await records.setHealth(
                    treeId: tree.id,
                    health: health,
                    observedAt: now,
                  );
                  hierarchyController?.showHealth(tree.id, health);
                }
                if (edit.grade case final grade?) {
                  await records.setGrade(
                    treeId: tree.id,
                    grade: grade,
                    observedAt: now,
                  );
                  hierarchyController?.showGrade(tree.id, grade, now);
                }
                if (edit.offshoots case final count? when isOwner) {
                  await records.setOffshoots(
                    treeId: tree.id,
                    count: count,
                    countedAt: now,
                  );
                }
              },
        onOpenIssue: (issueId) {
          Navigator.of(sheetContext).pop();
          _leaveFullScreenIfOpen();
          context.go('/issues/$issueId');
        },
        onAttachTask: isLive && canManageTasks
            ? () {
                Navigator.of(sheetContext).pop();
                _leaveFullScreenIfOpen();
                context.go('/tasks/create?treeId=${tree.id}');
              }
            : null,
        onReportIssue: isLive
            ? () {
                Navigator.of(sheetContext).pop();
                _leaveFullScreenIfOpen();
                context.push('/map/tree/${tree.id}/report-issue');
              }
            : null,
      ),
    );
  }

  /// The sections the issue filter covers: the chosen ones, else the
  /// map's selected section; empty means the whole farm.
  Set<String> get _filterSections => _issueSections.isNotEmpty
      ? _issueSections
      : <String>{if (_section != null) _section!};

  List<TreeIssueSummary> _matchingIssues(List<TreeIssueSummary> issues) =>
      matchingMapIssues(
        issues,
        types: _issueTypes,
        severity: _issueSeverity,
        status: _issueStatus,
        sections: _filterSections,
      );

  Map<String, FarmMapIssueMarker> _issueMarkers(
    List<TreeIssueSummary> issues,
  ) {
    final grouped = <String, List<TreeIssueSummary>>{};
    for (final issue in issues) {
      grouped.putIfAbsent(issue.treeId, () => <TreeIssueSummary>[]).add(issue);
    }
    return <String, FarmMapIssueMarker>{
      for (final entry in grouped.entries)
        entry.key: FarmMapIssueMarker(
          count: entry.value.length,
          severity:
              entry.value.map((issue) => issue.severity).reduce(_moreSevere),
        ),
    };
  }

  IssueSeverity _moreSevere(IssueSeverity left, IssueSeverity right) =>
      left.index >= right.index ? left : right;

  int get _activeIssueFilterCount => <bool>[
        _issueTypes.isNotEmpty,
        _issueSeverity != null,
        _issueStatus != null,
        _filterSections.isNotEmpty,
      ].where((on) => on).length;

  /// The chip's text: every active-issue tree, or how many of them match
  /// when a filter is on.
  String _issueChipLabel(List<TreeIssueSummary> all) {
    final l10n = context.l10n;
    final total = all.map((issue) => issue.treeId).toSet().length;
    if (!_issueFilter || _activeIssueFilterCount == 0) {
      return l10n.mapActiveIssueFilter(total);
    }
    final matched =
        _matchingIssues(all).map((issue) => issue.treeId).toSet().length;
    return l10n.mapActiveIssueMatched(matched, total);
  }

  Future<void> _showIssueFilters({
    BuildContext? presentationContext,
    required ProjectedFarmMap map,
    required Size viewport,
  }) async {
    final issues = IssueWorkspaceScope.maybeOf(context)?.allIssues ??
        const <TreeIssueSummary>[];
    final result = await showModalBottomSheet<_MapIssueFilterSelection>(
      context: presentationContext ?? context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MapIssueFiltersSheet(
        selection: _MapIssueFilterSelection(
          types: _issueTypes,
          severity: _issueSeverity,
          status: _issueStatus,
          sections: _filterSections,
          matchesOnly: _showIssueMatchesOnly,
        ),
        sections: map.data.sections
            .map((section) => section.id)
            .toList(growable: false),
        issues: issues,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _issueFilter = true;
      _issueTypes = result.types;
      _issueSeverity = result.severity;
      _issueStatus = result.status;
      _issueSections = result.sections;
      // One section is also the map's section, as before; several or none
      // show the whole farm.
      _section = result.sections.length == 1 ? result.sections.single : null;
      _selectedTree = null;
      _selectedPlantingPit = null;
      _showIssueMatchesOnly = result.matchesOnly;
    });
    _fitIssues(map, _matchingIssues(issues), viewport);
  }

  /// Fits the trees that match the filter, else the chosen sections.
  void _fitIssues(
    ProjectedFarmMap map,
    List<TreeIssueSummary> matching,
    Size viewport,
  ) {
    final treeIds = matching.map((issue) => issue.treeId).toSet();
    final points = <Offset>[
      for (final projected in map.trees)
        if (treeIds.contains(projected.tree.id)) projected.point,
    ];
    if (points.isNotEmpty) {
      var rect = Rect.fromPoints(points.first, points.first);
      for (final point in points.skip(1)) {
        rect = rect.expandToInclude(Rect.fromPoints(point, point));
      }
      // A little room around them, and never closer than about a section.
      final pad = math.max(30.0, math.max(rect.width, rect.height) * 0.15);
      _fitRect(rect.inflate(pad), viewport);
      return;
    }
    final sections = _filterSections;
    if (sections.length == 1) {
      _fit(map, sections.single, viewport);
    } else if (sections.isEmpty) {
      _fit(map, null, viewport);
    } else {
      _fitRect(
        map.sections
            .where((item) => sections.contains(item.section.id))
            .map((item) => item.bounds)
            .reduce((a, b) => a.expandToInclude(b)),
        viewport,
      );
    }
  }

  void _selectPlantingPit(
    ProjectedPlantingPit projected, {
    BuildContext? presentationContext,
  }) {
    setState(() {
      _selectedPlantingPit = projected.pit;
      _selectedTree = null;
      _section = projected.sectionCode;
    });
    final canManage = OperationalContextScope.maybeOf(context)
            ?.selectedMembership
            .role
            .canManageTasks ??
        false;
    final next = projected.pit.status.next;
    showModalBottomSheet<void>(
      context: presentationContext ?? context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlantingPitSheet(
        pit: projected.pit,
        sectionCode: projected.sectionCode,
        onAdvance: canManage && next != null
            ? () => _plantingPitRepository.advanceStatus(
                  projected.pit.id,
                  next,
                )
            : null,
        onCancel: canManage && projected.pit.status.canCancel
            ? () => _plantingPitRepository.cancel(projected.pit.id)
            : null,
        onChanged: _plantingPitChanged,
      ),
    );
  }

  void _plantingPitChanged() {
    if (!mounted) return;
    final scope = FarmHierarchyScope.maybeOf(context);
    final controller = FarmHierarchyScope.maybeControllerOf(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.plantingPitUpdated)),
    );
    if (scope != null) controller?.load(scope.hierarchy.farmId);
  }

  Future<void> _showCreatePlantingPit(FarmSection section) async {
    final scope = FarmHierarchyScope.maybeOf(context);
    final controller = FarmHierarchyScope.maybeControllerOf(context);
    if (scope == null) return;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlantingPitCreateSheet(
        repository: _plantingPitRepository,
        farmId: scope.hierarchy.farmId,
        section: section,
        onCreated: () {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.plantingPitCreated)),
          );
          controller?.load(scope.hierarchy.farmId);
        },
      ),
    );
  }

  /// Highlight overlays for the current valve selection, shared by the
  /// embedded panel and the full-screen panel.
  ({Set<String>? zones, Set<String>? submains, List<Offset>? line}) _highlights(
      ProjectedFarmMap map) {
    final selectedValve = _selectedValve;
    final zones = selectedValve == null ? null : _zonesFor(map, selectedValve);
    final isolationSelected =
        selectedValve != null && !selectedValve.isZoneControl;
    final line = !isolationSelected
        ? null
        : map.valves
            .firstWhere(
              (projected) => projected.valve.assetId == selectedValve.assetId,
            )
            .downstreamPoints;
    final submains = selectedValve?.downstreamSubmains;
    return (
      zones: zones,
      submains: isolationSelected && (submains?.isNotEmpty ?? false)
          ? submains!.toSet()
          : null,
      line: line,
    );
  }

  /// The live-zone uuids a valve controls: its own zone for a zone control
  /// valve, every zone on its downstream submains for an isolation valve.
  Set<String>? _zonesFor(ProjectedFarmMap map, NetworkValve valve) {
    if (valve.isZoneControl) {
      final zone = valve.zoneUuid;
      return zone == null ? null : <String>{zone};
    }
    final submains = valve.downstreamSubmains;
    if (submains == null || submains.isEmpty) return null;
    final zones = <String>{
      for (final candidate in map.data.valves)
        if (candidate.isZoneControl &&
            candidate.zoneUuid != null &&
            submains.contains(candidate.submain))
          candidate.zoneUuid!,
    };
    return zones.isEmpty ? null : zones;
  }

  void _selectValve(
    ProjectedFarmMap map,
    NetworkValve valve, {
    BuildContext? presentationContext,
  }) {
    setState(() => _selectedValve = valve);
    final zones = _zonesFor(map, valve) ?? const <String>{};
    final actualTrees =
        map.data.trees.where((tree) => zones.contains(tree.zoneId)).length;
    final canManageTasks = OperationalContextScope.maybeOf(context)
            ?.selectedMembership
            .role
            .canManageTasks ??
        false;
    final zoneUuid = valve.zoneUuid;
    final zoneIsLive = zoneUuid != null &&
        (FarmHierarchyScope.maybeOf(context)
                ?.hierarchy
                .zones
                .any((zone) => zone.id == zoneUuid) ??
            false);
    showModalBottomSheet<void>(
      context: presentationContext ?? context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _ZoneSheet(
        valve: valve,
        actualTrees: actualTrees,
        onCreateTask: valve.isZoneControl && zoneIsLive && canManageTasks
            ? () {
                Navigator.of(sheetContext).pop();
                _leaveFullScreenIfOpen();
                context.go('/tasks/create?zoneId=$zoneUuid');
              }
            : null,
      ),
    );
  }

  /// Applies a `kind:id` deep-link focus: selects the entity, fits its
  /// section and opens its sheet. Unknown kinds or ids do nothing.
  void _applyFocus(ProjectedFarmMap map, String focus, Size viewport) {
    final separator = focus.indexOf(':');
    if (separator <= 0 || separator == focus.length - 1) return;
    final kind = focus.substring(0, separator);
    final id = focus.substring(separator + 1);
    switch (kind) {
      case 'tree':
        for (final tree in map.data.trees) {
          if (tree.id == id) {
            _fitSection(map, tree.section, viewport);
            _selectTree(tree);
            return;
          }
        }
      case 'zone':
        for (final valve in map.data.valves) {
          if (valve.isZoneControl && valve.zoneUuid == id) {
            final section = valve.section;
            if (section != null) _fitSection(map, section, viewport);
            _selectValve(map, valve);
            return;
          }
        }
      case 'section':
        final resolved = _mapSectionIdFor(map, id);
        if (resolved != null) {
          setState(() {
            _selectedTree = null;
          });
          _fitSection(map, resolved, viewport);
        }
    }
  }

  /// Resolves a section token that may be a map section id ("A") or a live
  /// hierarchy section uuid.
  String? _mapSectionIdFor(ProjectedFarmMap map, String token) {
    if (map.data.sections.any((section) => section.id == token)) return token;
    final hierarchy = FarmHierarchyScope.maybeOf(context)?.hierarchy;
    if (hierarchy == null) return null;
    for (final section in hierarchy.sections) {
      if (section.id == token) {
        return map.data.sections.any((item) => item.id == section.code)
            ? section.code
            : null;
      }
    }
    return null;
  }

  void _fitSection(ProjectedFarmMap map, String section, Size viewport) {
    if (!map.data.sections.any((item) => item.id == section)) return;
    setState(() => _section = section);
    _fit(map, section, viewport);
  }

  /// The live hierarchy section matching the map section filter, if any.
  FarmSection? _liveSectionFor(String? mapSectionId) {
    if (mapSectionId == null) return null;
    final hierarchy = FarmHierarchyScope.maybeOf(context)?.hierarchy;
    if (hierarchy == null) return null;
    for (final section in hierarchy.sections) {
      if (section.code == mapSectionId || section.id == mapSectionId) {
        return section;
      }
    }
    return null;
  }

  /// Navigating to another screen (e.g. create task from a sheet) while
  /// full screen is open must first dismiss the full-screen route, which
  /// sits above the shell on the root navigator.
  void _leaveFullScreenIfOpen() {
    if (!_fullScreenOpen) return;
    Navigator.of(context, rootNavigator: true).pop();
  }

  /// Full-screen mode reuses this state's transformation controller and
  /// selection, so camera and highlights survive entering and leaving.
  Future<void> _openFullScreen(ProjectedFarmMap map) async {
    _fullScreenOpen = true;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _FullScreenMap(host: this, map: map),
      ),
    );
    _fullScreenOpen = false;
    // Reflect any selection made while full screen was open.
    if (mounted) setState(() {});
  }

  void _setColorBy(MapColorBy mode) {
    setState(() => _colorBy = mode);
    unawaited(
      AppServicesScope.maybeOf(context)
              ?.cacheStore
              .write(_colorByKey, mode.storageValue) ??
          Future<void>.value(),
    );
  }

  /// Turns one map layer on or off (ids from [_LayersMenu]).
  void _toggleLayer(String layer) => setState(() {
        switch (layer) {
          case 'trees':
            _trees = !_trees;
          case 'plantingPits':
            _plantingPits = !_plantingPits;
          case 'irrigation':
            _irrigation = !_irrigation;
          case 'utilities':
            _utilities = !_utilities;
          case 'valves':
            _valves = !_valves;
          case 'flushValves':
            _flushValves = !_flushValves;
          case 'waterSupply':
            _waterSupply = !_waterSupply;
        }
      });

  /// Shows [section] (null: the whole farm) and drops the tree, pit and
  /// valve selection.
  void _showSection(ProjectedFarmMap map, String? section, Size viewport) {
    setState(() {
      _section = section;
      _selectedTree = null;
      _selectedPlantingPit = null;
      _selectedValve = null;
    });
    _fit(map, section, viewport);
  }

  /// Tapping empty ground drops the tree, pit or valve selection; the
  /// section stays.
  void _clearSelection() {
    if (_selectedTree == null &&
        _selectedPlantingPit == null &&
        _selectedValve == null) {
      return;
    }
    setState(() {
      _selectedTree = null;
      _selectedPlantingPit = null;
      _selectedValve = null;
    });
  }

  void _fit(ProjectedFarmMap map, String? section, Size viewport) {
    _fitRect(
      section == null
          ? Offset.zero & MapProjection.canvasSize
          : map.sections
              .firstWhere((item) => item.section.id == section)
              .bounds,
      viewport,
    );
  }

  void _fitRect(Rect rect, Size viewport) {
    final available = Size(viewport.width, viewport.height - 150);
    final scale = (available.width / rect.width).clamp(0.1, 8.0) <
            (available.height / rect.height).clamp(0.1, 8.0)
        ? available.width / rect.width
        : available.height / rect.height;
    _transformation.value = Matrix4.identity()
      ..translate(
        (available.width - rect.width * scale) / 2 - rect.left * scale,
        (available.height - rect.height * scale) / 2 - rect.top * scale,
      )
      ..scale(scale);
  }
}

/// Localized display name for a network valve, built from its structured
/// fields (the raw asset [NetworkValve.name] is English survey data).
String valveDisplayName(AppLocalizations l10n, NetworkValve valve) {
  final number = valve.assetId.split('-').last;
  if (!valve.isZoneControl) return l10n.mapValveNameIsolation(number);
  final section = valve.section;
  final submain = valve.submain;
  if (section != null && submain != null) {
    return l10n.mapValveNameZone(section, submain, number);
  }
  return valve.name;
}

/// Bottom sheet for a tapped valve: a zone control valve shows its zone and
/// tree counts, a mainline isolation valve just identifies itself. Dismissing
/// it keeps the map highlight; tapping empty map space clears it.
class _ZoneSheet extends StatelessWidget {
  const _ZoneSheet({
    required this.valve,
    required this.actualTrees,
    this.onCreateTask,
  });

  final NetworkValve valve;
  final int actualTrees;

  /// Manager-only: creates a task targeting this valve's live zone.
  final VoidCallback? onCreateTask;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final zone = valve.isZoneControl;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: WahatCard(
          key: const Key('zone-sheet'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: valve.color ??
                          (zone
                              ? AppColors.waterMain
                              : const Color(0xFF32424E)),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const SizedBox.square(dimension: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Eyebrow(
                          zone
                              ? l10n.mapZoneSheetTitle
                              : l10n.mapIsolationSheetTitle,
                        ),
                        Text(
                          valveDisplayName(l10n, valve),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (zone) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  l10n.mapZoneTreeCount(actualTrees),
                  key: const Key('zone-sheet-trees'),
                ),
                if (valve.zoneTreeCount != null)
                  Text(l10n.mapZoneTreesPlanned(valve.zoneTreeCount!)),
              ] else if (valve.downstreamSubmains?.isNotEmpty ??
                  false) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  l10n.mapValveTreeCount(actualTrees),
                  key: const Key('valve-sheet-trees'),
                ),
                Text(
                  l10n.mapValveDownstream(
                    valve.downstreamSubmains!.join(', '),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                zone ? l10n.mapZoneHighlightHint : l10n.mapValveHighlightHint,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppColors.muted),
              ),
              if (onCreateTask != null) ...<Widget>[
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const Key('zone-sheet-create-task'),
                  onPressed: onCreateTask,
                  icon: const Icon(Icons.assignment_add),
                  label: Text(l10n.attachTask),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscrepancyBanner extends StatelessWidget {
  const _DiscrepancyBanner({required this.result});

  final FarmMapCompositionResult result;

  @override
  Widget build(BuildContext context) {
    final summary = result.discrepancyCounts.entries
        .map((entry) => '${entry.key.name}: ${entry.value}')
        .join(' · ');
    return Semantics(
      label: context.l10n.mapDiscrepancySemantics,
      child: DecoratedBox(
        key: const Key('map-data-warning'),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEFE5),
          border: Border.all(color: AppColors.orange.withOpacity(0.55)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.orange,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.mapDiscrepancy(
                    result.discrepancies.length,
                    summary,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The issues the map's filters keep. An empty [types] or [sections] set
/// means all.
List<TreeIssueSummary> matchingMapIssues(
  List<TreeIssueSummary> issues, {
  required Set<TreeIssueType> types,
  required IssueSeverity? severity,
  required TreeIssueStatus? status,
  required Set<String> sections,
}) =>
    issues
        .where((issue) =>
            (types.isEmpty || types.contains(issue.type)) &&
            (severity == null || issue.severity == severity) &&
            (status == null || issue.status == status) &&
            (sections.isEmpty || sections.contains(issue.sectionCode)))
        .toList(growable: false);

class _MapIssueFilterSelection {
  const _MapIssueFilterSelection({
    required this.types,
    required this.severity,
    required this.status,
    required this.sections,
    required this.matchesOnly,
  });

  final Set<TreeIssueType> types;
  final IssueSeverity? severity;
  final TreeIssueStatus? status;
  final Set<String> sections;
  final bool matchesOnly;
}

class _MapIssueFiltersSheet extends StatefulWidget {
  const _MapIssueFiltersSheet({
    required this.selection,
    required this.sections,
    required this.issues,
  });

  final _MapIssueFilterSelection selection;
  final List<String> sections;

  /// Every active issue, for the live count.
  final List<TreeIssueSummary> issues;

  @override
  State<_MapIssueFiltersSheet> createState() => _MapIssueFiltersSheetState();
}

class _MapIssueFiltersSheetState extends State<_MapIssueFiltersSheet> {
  late Set<TreeIssueType> _types = Set.of(widget.selection.types);
  late IssueSeverity? _severity = widget.selection.severity;
  late TreeIssueStatus? _status = widget.selection.status;
  late Set<String> _sections = Set.of(widget.selection.sections);
  late bool _matchesOnly = widget.selection.matchesOnly;

  void _toggle<T>(Set<T> set, T value, bool on) =>
      setState(() => on ? set.add(value) : set.remove(value));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final matching = matchingMapIssues(
      widget.issues,
      types: _types,
      severity: _severity,
      status: _status,
      sections: _sections,
    );
    final trees = matching.map((issue) => issue.treeId).toSet().length;
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(text, style: theme.textTheme.titleSmall),
        );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          14,
          0,
          14,
          14 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: WahatCard(
            key: const Key('map-issue-filters-sheet'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  l10n.mapIssueFiltersTitle,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.mapIssueFilterNoneIsAll,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.muted),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        heading(l10n.issueTypeLabel),
                        Wrap(
                          key: const Key('map-issue-type-filter'),
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final type in TreeIssueType.reportable)
                              FilterChip(
                                key: Key('map-issue-type-${type.name}'),
                                selected: _types.contains(type),
                                showCheckmark: false,
                                avatar: Icon(
                                  type.visual.icon,
                                  size: 18,
                                  color: type.visual.color,
                                ),
                                label: Text(type.localizedLabel(l10n)),
                                onSelected: (on) => _toggle(_types, type, on),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        heading(l10n.treeDetailSection),
                        Wrap(
                          key: const Key('map-issue-section-filter'),
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final section in widget.sections)
                              FilterChip(
                                key: Key('map-issue-section-$section'),
                                selected: _sections.contains(section),
                                label: Text(l10n.mapSectionName(section)),
                                onSelected: (on) =>
                                    _toggle(_sections, section, on),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<IssueSeverity?>(
                          key: const Key('map-issue-severity-filter'),
                          value: _severity,
                          isExpanded: true,
                          decoration: InputDecoration(
                              labelText: l10n.issueSeverityLabel),
                          items: <DropdownMenuItem<IssueSeverity?>>[
                            DropdownMenuItem(
                                value: null, child: Text(l10n.commonAll)),
                            for (final severity in IssueSeverity.values)
                              DropdownMenuItem(
                                value: severity,
                                child: BarsLabel(
                                  severity.visual,
                                  severity.localizedLabel(l10n),
                                  fontSize: 14,
                                ),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _severity = value),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<TreeIssueStatus?>(
                          key: const Key('map-issue-status-filter'),
                          value: _status,
                          isExpanded: true,
                          decoration: InputDecoration(
                              labelText: l10n.mapIssueStatusFilter),
                          items: <DropdownMenuItem<TreeIssueStatus?>>[
                            DropdownMenuItem(
                                value: null, child: Text(l10n.commonAll)),
                            for (final status in <TreeIssueStatus>[
                              TreeIssueStatus.open,
                              TreeIssueStatus.inReview,
                            ])
                              DropdownMenuItem(
                                value: status,
                                child: OptionLabel(
                                  status.visual,
                                  status.localizedLabel(l10n),
                                  size: 24,
                                  maxLines: 1,
                                ),
                              ),
                          ],
                          onChanged: (value) => setState(() => _status = value),
                        ),
                        const SizedBox(height: 4),
                        SwitchListTile.adaptive(
                          key: const Key('map-issue-matches-only'),
                          contentPadding: EdgeInsets.zero,
                          value: _matchesOnly,
                          title: Text(l10n.mapShowIssueMatchesOnly),
                          onChanged: (value) =>
                              setState(() => _matchesOnly = value),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.mapIssueFilterMatches(trees, matching.length),
                  key: const Key('map-issue-filter-count'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: trees == 0 ? AppColors.issue : AppColors.green,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    TextButton(
                      key: const Key('map-issue-filters-clear'),
                      onPressed: () => setState(() {
                        _types = <TreeIssueType>{};
                        _severity = null;
                        _status = null;
                        _sections = <String>{};
                        _matchesOnly = false;
                      }),
                      child: Text(l10n.commonClear),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        key: const Key('map-issue-filters-apply'),
                        onPressed: () => Navigator.of(context).pop(
                          _MapIssueFilterSelection(
                            types: Set.unmodifiable(_types),
                            severity: _severity,
                            status: _status,
                            sections: Set.unmodifiable(_sections),
                            matchesOnly: _matchesOnly,
                          ),
                        ),
                        child: Text(
                          l10n.mapIssueFilterShow(trees),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapPanel extends StatefulWidget {
  const _MapPanel({
    required this.map,
    required this.transformation,
    required this.section,
    required this.selectedTree,
    required this.plantingPits,
    required this.selectedPlantingPit,
    required this.selectedValveId,
    required this.highlightZones,
    required this.highlightSubmains,
    required this.highlightLine,
    required this.issueMarkers,
    required this.issueSemanticLabels,
    required this.issueSemanticsLabel,
    required this.showIssueMatchesOnly,
    required this.showTrees,
    required this.showPlantingPits,
    required this.showIrrigation,
    required this.showUtilities,
    required this.showValves,
    required this.showFlushValves,
    required this.showWaterSupply,
    this.colorBy = MapColorBy.zone,
    required this.onTapTree,
    required this.onTapPlantingPit,
    required this.onTapValve,
    required this.onTapMiss,
    this.location,
    this.autoFit = true,
  });
  final ProjectedFarmMap map;
  final TransformationController transformation;

  /// The device location shown as a blue dot; null hides the control.
  final LocationWatcher? location;

  /// The full-screen panel shares the embedded panel's transformation
  /// controller and must not clobber its camera with an initial fit.
  final bool autoFit;
  final String? section;
  final FarmTree? selectedTree;
  final List<ProjectedPlantingPit> plantingPits;
  final PlantingPit? selectedPlantingPit;
  final String? selectedValveId;
  final Set<String>? highlightZones;
  final Set<String>? highlightSubmains;
  final List<Offset>? highlightLine;
  final Map<String, FarmMapIssueMarker>? issueMarkers;
  final Map<String, String>? issueSemanticLabels;
  final String? issueSemanticsLabel;
  final bool showIssueMatchesOnly;
  final bool showTrees;
  final bool showPlantingPits;
  final bool showIrrigation;
  final bool showUtilities;
  final bool showValves;
  final bool showFlushValves;
  final bool showWaterSupply;
  final MapColorBy colorBy;
  final ValueChanged<FarmTree> onTapTree;
  final ValueChanged<ProjectedPlantingPit> onTapPlantingPit;
  final ValueChanged<NetworkValve> onTapValve;
  final VoidCallback onTapMiss;

  @override
  State<_MapPanel> createState() => _MapPanelState();
}

class _MapPanelState extends State<_MapPanel> {
  static const _minScale = 0.1;
  static const _maxScale = 8.0;
  static const _zoomStep = 1.4;

  bool _fitted = false;
  Size? _viewport;

  /// Set when the user turns location on: the first fix centres the map.
  bool _centerOnNextFix = false;

  /// The zoom the markers are sized for, in 25% steps.
  late final ValueNotifier<double> _markerZoom = ValueNotifier<double>(
    FarmMapSizes.step(widget.transformation.value.getMaxScaleOnAxis()),
  );

  @override
  void initState() {
    super.initState();
    widget.location?.fix.addListener(_handleFix);
    widget.transformation.addListener(_handleTransformation);
  }

  @override
  void didUpdateWidget(_MapPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location) {
      oldWidget.location?.fix.removeListener(_handleFix);
      widget.location?.fix.addListener(_handleFix);
    }
    if (oldWidget.transformation != widget.transformation) {
      oldWidget.transformation.removeListener(_handleTransformation);
      widget.transformation.addListener(_handleTransformation);
      _handleTransformation();
    }
  }

  @override
  void dispose() {
    widget.location?.fix.removeListener(_handleFix);
    widget.transformation.removeListener(_handleTransformation);
    _markerZoom.dispose();
    super.dispose();
  }

  void _handleTransformation() {
    _markerZoom.value =
        FarmMapSizes.step(widget.transformation.value.getMaxScaleOnAxis());
  }

  Future<void> _toggleLocation() async {
    final location = widget.location;
    if (location == null) return;
    await location.toggle(AppServicesScope.maybeOf(context)?.cacheStore);
    _centerOnNextFix = location.isOn;
    _handleFix();
  }

  void _handleFix() {
    final fix = widget.location?.fix.value;
    final viewport = _viewport;
    if (!_centerOnNextFix || fix == null || viewport == null || !mounted) {
      return;
    }
    _centerOnNextFix = false;
    final point = widget.map.projection.project(
      GeoCoordinate(longitude: fix.longitude, latitude: fix.latitude),
    );
    if (!(Offset.zero & MapProjection.canvasSize).contains(point)) return;
    final scale = math.max(
      widget.transformation.value.getMaxScaleOnAxis(),
      1.6,
    );
    widget.transformation.value = Matrix4.identity()
      ..translate(
        viewport.width / 2 - point.dx * scale,
        viewport.height / 2 - point.dy * scale,
      )
      ..scale(scale);
  }

  void _zoom(double factor, Size viewportSize) {
    final current = widget.transformation.value;
    final currentScale = current.getMaxScaleOnAxis();
    final targetScale =
        (currentScale * factor).clamp(_minScale, _maxScale).toDouble();
    if ((targetScale - currentScale).abs() < 0.0001) return;

    final viewportCenter = Offset(
      viewportSize.width / 2,
      viewportSize.height / 2,
    );
    final sceneCenter = widget.transformation.toScene(viewportCenter);
    final relativeScale = targetScale / currentScale;
    widget.transformation.value = current.clone()
      ..translate(sceneCenter.dx, sceneCenter.dy)
      ..scale(relativeScale)
      ..translate(-sceneCenter.dx, -sceneCenter.dy);
  }

  /// The closest tappable valve (zone control or mainline isolation) within
  /// [tolerance] canvas units.
  NetworkValve? _nearestValve(Offset point, double tolerance) {
    NetworkValve? best;
    var bestDistance = tolerance;
    for (final projected in widget.map.valves) {
      final distance = (projected.point - point).distance;
      if (distance <= bestDistance) {
        bestDistance = distance;
        best = projected.valve;
      }
    }
    return best;
  }

  ProjectedPlantingPit? _nearestPlantingPit(
    Offset point,
    double tolerance,
  ) {
    ProjectedPlantingPit? best;
    var bestDistance = tolerance;
    for (final projected in widget.plantingPits) {
      if (widget.section != null && projected.sectionCode != widget.section) {
        continue;
      }
      final distance = (projected.point - point).distance;
      if (distance <= bestDistance) {
        bestDistance = distance;
        best = projected;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          _viewport = constraints.biggest;
          if (widget.autoFit && !_fitted) {
            _fitted = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              final scale = (constraints.maxWidth /
                          MapProjection.canvasSize.width) <
                      (constraints.maxHeight / MapProjection.canvasSize.height)
                  ? constraints.maxWidth / MapProjection.canvasSize.width
                  : constraints.maxHeight / MapProjection.canvasSize.height;
              widget.transformation.value = Matrix4.identity()
                ..translate(
                  (constraints.maxWidth -
                          MapProjection.canvasSize.width * scale) /
                      2,
                  (constraints.maxHeight -
                          MapProjection.canvasSize.height * scale) /
                      2,
                )
                ..scale(scale);
            });
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: ColoredBox(
              color: AppColors.sand,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) {
                        final inverse = Matrix4.inverted(
                          widget.transformation.value,
                        );
                        final point = MatrixUtils.transformPoint(
                          inverse,
                          details.localPosition,
                        );
                        final scale =
                            widget.transformation.value.getMaxScaleOnAxis();
                        // Valves sit above trees, so they win the tap.
                        if (widget.showValves) {
                          final valve = _nearestValve(point, 30 / scale);
                          if (valve != null) {
                            widget.onTapValve(valve);
                            return;
                          }
                        }
                        if (widget.showPlantingPits) {
                          final pit = _nearestPlantingPit(point, 40 / scale);
                          if (pit != null) {
                            widget.onTapPlantingPit(pit);
                            return;
                          }
                        }
                        if (widget.showTrees) {
                          final nearest = widget.map.treeIndex.nearest(
                            point,
                            tolerance: 44 / scale,
                            section: widget.section,
                          );
                          if (nearest != null) {
                            if (widget.showIssueMatchesOnly &&
                                !(widget.issueMarkers
                                        ?.containsKey(nearest.tree.id) ??
                                    false)) {
                              widget.onTapMiss();
                              return;
                            }
                            widget.onTapTree(nearest.tree);
                            return;
                          }
                        }
                        widget.onTapMiss();
                      },
                      // North-up geographic canvas uses absolute projected
                      // pixel coordinates, so it must never be mirrored in
                      // RTL locales. Only this map subtree is locked to LTR;
                      // the surrounding chrome keeps the ambient direction.
                      child: Semantics(
                        container: true,
                        label: widget.issueSemanticsLabel,
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: InteractiveViewer(
                            constrained: false,
                            minScale: _minScale,
                            maxScale: _maxScale,
                            transformationController: widget.transformation,
                            boundaryMargin: const EdgeInsets.all(220),
                            child: Stack(
                              children: <Widget>[
                                RepaintBoundary(
                                  child: ValueListenableBuilder<double>(
                                    valueListenable: _markerZoom,
                                    // Image tiles on the web, so a drag
                                    // stays smooth on budget phones.
                                    builder: (context, zoom, _) =>
                                        TiledMapLayer(
                                      transformation: widget.transformation,
                                      viewport: _viewport,
                                      painter: FarmMapPainter(
                                        zoom: zoom,
                                        map: widget.map,
                                        selectedSection: widget.section,
                                        selectedTreeId: widget.selectedTree?.id,
                                        plantingPits: widget.plantingPits,
                                        selectedPlantingPitId:
                                            widget.selectedPlantingPit?.id,
                                        showTrees: widget.showTrees,
                                        showPlantingPits:
                                            widget.showPlantingPits,
                                        showIrrigation: widget.showIrrigation,
                                        showUtilities: widget.showUtilities,
                                        showValves: widget.showValves,
                                        showFlushValves: widget.showFlushValves,
                                        showWaterSupply: widget.showWaterSupply,
                                        colorBy: widget.colorBy,
                                        now: DateUtils.dateOnly(DateTime.now()),
                                        selectedValveId: widget.selectedValveId,
                                        highlightZoneUuids:
                                            widget.highlightZones,
                                        highlightSubmains:
                                            widget.highlightSubmains,
                                        highlightLine: widget.highlightLine,
                                        issueMarkers: widget.issueMarkers,
                                        issueSemanticLabels:
                                            widget.issueSemanticLabels,
                                        issueSemanticsTextDirection:
                                            Directionality.of(context),
                                        showIssueMatchesOnly:
                                            widget.showIssueMatchesOnly,
                                      ),
                                    ),
                                  ),
                                ),
                                if (widget.location case final location?)
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: CustomPaint(
                                        key: const Key('map-user-location'),
                                        painter: _UserLocationPainter(
                                          projection: widget.map.projection,
                                          fix: location.fix,
                                          transformation: widget.transformation,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    end: 12,
                    bottom: 12,
                    child: _MapZoomControls(
                      location: widget.location,
                      onLocate: _toggleLocation,
                      onZoomIn: () => _zoom(_zoomStep, constraints.biggest),
                      onZoomOut: () =>
                          _zoom(1 / _zoomStep, constraints.biggest),
                    ),
                  ),
                  PositionedDirectional(
                    start: 12,
                    end: 72,
                    bottom: 12,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (widget.colorBy != MapColorBy.zone &&
                            widget.issueMarkers == null)
                          _ColorLegend(
                              map: widget.map, colorBy: widget.colorBy),
                        if (widget.location case final location?) ...<Widget>[
                          const SizedBox(height: 6),
                          _LocationNotice(
                            location: location,
                            bounds: widget.map.data.bounds,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
}

class _MapZoomControls extends StatelessWidget {
  const _MapZoomControls({
    required this.onZoomIn,
    required this.onZoomOut,
    this.location,
    this.onLocate,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final LocationWatcher? location;
  final VoidCallback? onLocate;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.card.withOpacity(0.94),
        elevation: 2,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (location case final location?) ...<Widget>[
              ListenableBuilder(
                listenable: location,
                builder: (context, _) => IconButton(
                  key: const Key('map-locate'),
                  tooltip: location.isOn
                      ? context.l10n.locationHide
                      : context.l10n.locationShow,
                  isSelected: location.isOn,
                  onPressed: onLocate,
                  icon: const Icon(Icons.location_searching),
                  selectedIcon: const Icon(
                    Icons.my_location,
                    color: AppColors.waterMain,
                  ),
                ),
              ),
              const SizedBox(
                width: 32,
                child: Divider(height: 1),
              ),
            ],
            IconButton(
              key: const Key('map-zoom-in'),
              tooltip: context.l10n.mapZoomIn,
              onPressed: onZoomIn,
              icon: const Icon(Icons.add),
            ),
            const SizedBox(
              width: 32,
              child: Divider(height: 1),
            ),
            IconButton(
              key: const Key('map-zoom-out'),
              tooltip: context.l10n.mapZoomOut,
              onPressed: onZoomOut,
              icon: const Icon(Icons.remove),
            ),
          ],
        ),
      );
}

/// The device position on the farm canvas. Its own layer, so a new fix
/// repaints only the dot, not the farm.
class _UserLocationPainter extends CustomPainter {
  _UserLocationPainter({
    required this.projection,
    required this.fix,
    required this.transformation,
  }) : super(repaint: Listenable.merge(<Listenable>[fix, transformation]));

  final MapProjection projection;
  final ValueListenable<LocationFix?> fix;
  final TransformationController transformation;

  @override
  void paint(Canvas canvas, Size size) {
    final value = fix.value;
    if (value == null) return;
    final point = projection.project(
      GeoCoordinate(longitude: value.longitude, latitude: value.latitude),
    );
    // Keep the dot the same size on screen at every zoom level.
    final zoom = transformation.value.getMaxScaleOnAxis();
    const blue = AppColors.waterMain;
    final accuracy = value.accuracyMeters / 111320 * projection.scale;
    canvas.drawCircle(
      point,
      math.max(accuracy, 9 / zoom),
      Paint()..color = blue.withOpacity(0.15),
    );
    // Zones use blue tree colours too, so the dot gets a dark outline.
    canvas.drawCircle(point, 11 / zoom, Paint()..color = AppColors.ink);
    canvas.drawCircle(point, 9.5 / zoom, Paint()..color = Colors.white);
    canvas.drawCircle(point, 6.5 / zoom, Paint()..color = blue);
  }

  @override
  bool shouldRepaint(covariant _UserLocationPainter oldDelegate) =>
      oldDelegate.projection != projection ||
      oldDelegate.fix != fix ||
      oldDelegate.transformation != transformation;
}

/// Explains why the blue dot is missing or unreliable.
class _LocationNotice extends StatelessWidget {
  const _LocationNotice({required this.location, required this.bounds});

  final LocationWatcher location;
  final FarmBounds bounds;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[location, location.fix]),
        builder: (context, _) {
          final message = _message(context);
          if (message == null) return const SizedBox.shrink();
          return Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Material(
              key: const Key('map-location-notice'),
              color: AppColors.card.withOpacity(0.94),
              elevation: 2,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Text(message),
              ),
            ),
          );
        },
      );

  String? _message(BuildContext context) {
    final l10n = context.l10n;
    if (!location.isOn) return null;
    final error = location.error;
    if (error != null) {
      return switch (error) {
        LocationUnavailableReason.denied => l10n.locationDenied,
        LocationUnavailableReason.serviceOff => l10n.locationServiceOff,
        LocationUnavailableReason.failed => l10n.locationFailed,
      };
    }
    final fix = location.fix.value;
    if (fix == null) return l10n.locationFinding;
    final outside = metersOutsideFarm(bounds, fix);
    if (outside > 30) return l10n.mapLocationOutside(outside.round());
    if (fix.accuracyMeters > 25) {
      return l10n.locationWeak(fix.accuracyMeters.round());
    }
    return null;
  }
}

/// Distance from [fix] to the farm's bounding box; 0 inside it.
@visibleForTesting
double metersOutsideFarm(FarmBounds bounds, LocationFix fix) {
  double gap(double value, double min, double max) =>
      value < min ? min - value : (value > max ? value - max : 0);
  final latitude = gap(fix.latitude, bounds.minLatitude, bounds.maxLatitude);
  final longitude =
      gap(fix.longitude, bounds.minLongitude, bounds.maxLongitude) *
          math.cos(fix.latitude * math.pi / 180);
  return math.sqrt(latitude * latitude + longitude * longitude) * 111320;
}

/// Root-navigator full-screen map. It renders through the HOST screen's
/// state (same transformation controller, same selection fields), so the
/// camera and highlights carry over in both directions; taps route through
/// the host's handlers and its sheets open above this route.
class _FullScreenMap extends StatefulWidget {
  const _FullScreenMap({required this.host, required this.map});

  final _FarmMapScreenState host;
  final ProjectedFarmMap map;

  @override
  State<_FullScreenMap> createState() => _FullScreenMapState();
}

class _FullScreenMapState extends State<_FullScreenMap> {
  @override
  Widget build(BuildContext context) {
    final host = widget.host;
    final highlights = host._highlights(widget.map);
    // The root full-screen navigator may sit above FarmHierarchyScope in the
    // production shell. Reuse the host screen's verified hierarchy instead
    // of relying on inherited data from this route.
    final hierarchy = FarmHierarchyScope.maybeOf(host.context)?.hierarchy;
    final plantingPits = host._projectPlantingPits(widget.map, hierarchy);
    final allIssues = IssueWorkspaceScope.maybeOf(host.context)?.allIssues ??
        const <TreeIssueSummary>[];
    final matchingIssues = host._matchingIssues(allIssues);
    final issueMarkers =
        host._issueFilter ? host._issueMarkers(matchingIssues) : null;
    return Scaffold(
      backgroundColor: AppColors.sand,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: _MapPanel(
                map: widget.map,
                transformation: host._transformation,
                location: host._location,
                section: host._section,
                selectedTree: host._selectedTree,
                plantingPits: plantingPits,
                selectedPlantingPit: host._selectedPlantingPit,
                selectedValveId: host._selectedValve?.assetId,
                highlightZones: highlights.zones,
                highlightSubmains: highlights.submains,
                highlightLine: highlights.line,
                issueMarkers: issueMarkers,
                issueSemanticLabels: host._issueSemanticLabels(
                    context, widget.map, issueMarkers),
                issueSemanticsLabel: issueMarkers == null
                    ? null
                    : context.l10n.mapIssueLayerSemantics(
                        issueMarkers.length,
                        matchingIssues.length,
                      ),
                showIssueMatchesOnly: host._showIssueMatchesOnly,
                showTrees: host._trees,
                showPlantingPits: host._plantingPits,
                showIrrigation: host._irrigation,
                showUtilities: host._utilities,
                showValves: host._valves,
                showFlushValves: host._flushValves,
                showWaterSupply: host._waterSupply,
                colorBy: host._colorBy,
                autoFit: false,
                onTapTree: (tree) {
                  host._selectTree(tree, presentationContext: context);
                  setState(() {});
                },
                onTapPlantingPit: (pit) {
                  host._selectPlantingPit(
                    pit,
                    presentationContext: context,
                  );
                  setState(() {});
                },
                onTapValve: (valve) {
                  host._selectValve(
                    widget.map,
                    valve,
                    presentationContext: context,
                  );
                  setState(() {});
                },
                onTapMiss: () {
                  host._clearSelection();
                  setState(() {});
                },
              ),
            ),
            PositionedDirectional(
              top: 10,
              start: 10,
              end: 10,
              child: _FullScreenControls(
                host: host,
                map: widget.map,
                allIssues: allIssues,
                onChanged: () => setState(() {}),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The full-screen map's control bar: the section with ✕ and a list to
/// switch, reset, layers, issues, and exit. Everything changes the host's
/// state, so leaving full screen keeps it.
class _FullScreenControls extends StatelessWidget {
  const _FullScreenControls({
    required this.host,
    required this.map,
    required this.allIssues,
    required this.onChanged,
  });

  final _FarmMapScreenState host;
  final ProjectedFarmMap map;
  final List<TreeIssueSummary> allIssues;
  bool get hasIssues => allIssues.isNotEmpty;
  final VoidCallback onChanged;

  Size _viewport(BuildContext context) => MediaQuery.sizeOf(context);

  Future<void> _chooseSection(BuildContext context) async {
    final l10n = context.l10n;
    final viewport = _viewport(context);
    // Wrapped so "All" (null) can be told apart from closing the sheet.
    final picked = await showModalBottomSheet<(String?,)>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          key: const Key('fullscreen-map-section-list'),
          shrinkWrap: true,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n.mapChooseSection,
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
            for (final section in <FarmSectionGeometry?>[
              null,
              ...map.data.sections,
            ])
              ListTile(
                key: Key('fullscreen-section-${section?.id ?? 'all'}'),
                leading: const Icon(Icons.grid_view_outlined),
                title: Text(
                  section == null
                      ? l10n.mapAllSections
                      : l10n.mapSectionName(section.id),
                ),
                trailing: host._section == section?.id
                    ? const Icon(Icons.check, color: AppColors.green)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop((section?.id,)),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    host._showSection(map, picked.$1, viewport);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final section = host._section;
    final bar = Material(
      color: AppColors.card.withOpacity(0.94),
      borderRadius: BorderRadius.circular(24),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _ColorByMenu(
              buttonKey: const Key('fullscreen-map-color-by'),
              map: map,
              value: host._colorBy,
              onChanged: (mode) {
                host._setColorBy(mode);
                onChanged();
              },
            ),
            _LayersMenu(
              buttonKey: const Key('fullscreen-map-layers'),
              trees: host._trees,
              plantingPits: host._plantingPits,
              irrigation: host._irrigation,
              utilities: host._utilities,
              valves: host._valves,
              flushValves: host._flushValves,
              waterSupply: host._waterSupply,
              onToggle: (layer) {
                host._toggleLayer(layer);
                onChanged();
              },
            ),
            if (hasIssues) ...<Widget>[
              IconButton(
                key: const Key('fullscreen-map-issue-layer'),
                tooltip: host._issueChipLabel(allIssues),
                isSelected: host._issueFilter,
                onPressed: () {
                  // ignore: invalid_use_of_protected_member
                  host.setState(() {
                    host._issueFilter = !host._issueFilter;
                    if (!host._issueFilter) host._showIssueMatchesOnly = false;
                  });
                  onChanged();
                },
                icon: const Icon(Icons.report_problem_outlined),
              ),
              if (host._issueFilter)
                IconButton(
                  key: const Key('fullscreen-map-issue-filters'),
                  tooltip: l10n.mapIssueFilters(host._activeIssueFilterCount),
                  onPressed: () async {
                    await host._showIssueFilters(
                      presentationContext: context,
                      map: map,
                      viewport: _viewport(context),
                    );
                    onChanged();
                  },
                  icon: const Icon(Icons.tune),
                ),
            ],
          ],
        ),
      ),
    );
    // Buttons on the first line, the section on the second, so both fit
    // a phone without scrolling.
    final sectionChip = Material(
      color: Colors.transparent,
      child: InputChip(
        key: const Key('fullscreen-map-section'),
        backgroundColor: AppColors.card,
        elevation: 2,
        avatar: const Icon(Icons.grid_view_outlined, size: 18),
        label: Text(
          section == null ? l10n.mapAllSections : l10n.mapSectionName(section),
        ),
        onPressed: () => _chooseSection(context),
        onDeleted: section == null
            ? null
            : () {
                host._showSection(map, null, _viewport(context));
                onChanged();
              },
        deleteIcon: const Icon(Icons.close, size: 18),
        deleteIconColor: AppColors.ink,
        deleteButtonTooltipMessage: l10n.mapShowWholeFarm,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            bar,
            const Spacer(),
            Material(
              color: AppColors.card.withOpacity(0.94),
              shape: const CircleBorder(),
              elevation: 2,
              child: IconButton(
                key: const Key('map-exit-full-screen'),
                tooltip: l10n.mapExitFullScreen,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.fullscreen_exit),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        sectionChip,
      ],
    );
  }
}

class _MapHeader extends StatelessWidget {
  const _MapHeader({
    required this.map,
    required this.section,
    required this.plantingPitCount,
    required this.trees,
    required this.plantingPits,
    required this.irrigation,
    required this.utilities,
    required this.valves,
    required this.flushValves,
    required this.waterSupply,
    required this.colorBy,
    required this.onColorBy,
    required this.onFullScreen,
    required this.onTrees,
    required this.onPlantingPits,
    required this.onIrrigation,
    required this.onUtilities,
    required this.onValves,
    required this.onFlushValves,
    required this.onWaterSupply,
  });
  final ProjectedFarmMap map;
  final String? section;
  final int plantingPitCount;
  final bool trees;
  final bool plantingPits;
  final bool irrigation;
  final bool utilities;
  final bool valves;
  final bool flushValves;
  final bool waterSupply;
  final MapColorBy colorBy;
  final ValueChanged<MapColorBy> onColorBy;
  final VoidCallback onFullScreen;
  final ValueChanged<bool> onTrees;
  final ValueChanged<bool> onPlantingPits;
  final ValueChanged<bool> onIrrigation;
  final ValueChanged<bool> onUtilities;
  final ValueChanged<bool> onValves;
  final ValueChanged<bool> onFlushValves;
  final ValueChanged<bool> onWaterSupply;

  @override
  Widget build(BuildContext context) {
    final selected = section == null
        ? null
        : map.data.sections.firstWhere((item) => item.id == section);
    final title = selected == null
        ? context.l10n.homeFarmOverview
        : <String>[
            context.l10n.mapSectionName(selected.id),
            selected.treeCount == 0
                ? context.l10n.mapSectionUnplanted
                : selected.treeCount.toString(),
            if (plantingPitCount > 0)
              context.l10n.mapSectionPitCount(plantingPitCount),
          ].join(' · ');
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Eyebrow(context.l10n.mapEyebrow),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ],
    );
    final controls = _controls(context);
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 380
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: 4),
                ...controls,
              ],
            )
          : Row(
              children: <Widget>[
                Expanded(child: titleBlock),
                ...controls,
              ],
            ),
    );
  }

  List<Widget> _controls(BuildContext context) => <Widget>[
        _Control(
          icon: Icons.fullscreen,
          tooltip: context.l10n.mapFullScreen,
          onTap: onFullScreen,
        ),
        _ColorByMenu(
          map: map,
          value: colorBy,
          onChanged: onColorBy,
        ),
        _LayersMenu(
          trees: trees,
          plantingPits: plantingPits,
          irrigation: irrigation,
          utilities: utilities,
          valves: valves,
          flushValves: flushValves,
          waterSupply: waterSupply,
          onToggle: (value) {
            if (value == 'trees') onTrees(!trees);
            if (value == 'plantingPits') onPlantingPits(!plantingPits);
            if (value == 'irrigation') onIrrigation(!irrigation);
            if (value == 'utilities') onUtilities(!utilities);
            if (value == 'valves') onValves(!valves);
            if (value == 'flushValves') onFlushValves(!flushValves);
            if (value == 'waterSupply') onWaterSupply(!waterSupply);
          },
        ),
      ];
}

/// The map layers menu, shared by the map header and full screen so the two
/// always offer the same layers. [onToggle] gets the layer's id.
class _LayersMenu extends StatelessWidget {
  const _LayersMenu({
    required this.trees,
    required this.plantingPits,
    required this.irrigation,
    required this.utilities,
    required this.valves,
    required this.flushValves,
    required this.waterSupply,
    required this.onToggle,
    this.buttonKey,
  });

  final bool trees;
  final bool plantingPits;
  final bool irrigation;
  final bool utilities;
  final bool valves;
  final bool flushValves;
  final bool waterSupply;
  final ValueChanged<String> onToggle;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        key: buttonKey,
        tooltip: context.l10n.mapLayers,
        icon: const Icon(Icons.layers_outlined),
        itemBuilder: (_) => <PopupMenuEntry<String>>[
          CheckedPopupMenuItem(
            value: 'trees',
            checked: trees,
            child: Text(context.l10n.mapLayerTrees),
          ),
          CheckedPopupMenuItem(
            key: const Key('map-layer-planting-pits'),
            value: 'plantingPits',
            checked: plantingPits,
            child: Text(context.l10n.mapLayerPlantingPits),
          ),
          CheckedPopupMenuItem(
            value: 'irrigation',
            checked: irrigation,
            child: Text(context.l10n.mapLayerIrrigation),
          ),
          CheckedPopupMenuItem(
            value: 'utilities',
            checked: utilities,
            child: Text(context.l10n.mapLayerUtilities),
          ),
          CheckedPopupMenuItem(
            value: 'valves',
            checked: valves,
            child: Text(context.l10n.mapLayerValves),
          ),
          CheckedPopupMenuItem(
            value: 'flushValves',
            checked: flushValves,
            child: Text(context.l10n.mapLayerFlushValves),
          ),
          CheckedPopupMenuItem(
            value: 'waterSupply',
            checked: waterSupply,
            child: Text(context.l10n.mapLayerWaterSupply),
          ),
        ],
        onSelected: onToggle,
      );
}

/// The colour-by menu (COLOR_BY_AND_REVIEW_PLAN.md A): zone, mainline
/// valve, section or tree health, each with a strip of its colours.
class _ColorByMenu extends StatelessWidget {
  const _ColorByMenu({
    required this.map,
    required this.value,
    required this.onChanged,
    this.buttonKey,
  });

  final ProjectedFarmMap map;
  final MapColorBy value;
  final ValueChanged<MapColorBy> onChanged;
  final Key? buttonKey;

  List<Color> _strip(MapColorBy mode) => switch (mode) {
        MapColorBy.zone => <Color>{
            for (final valve in map.data.valves)
              if (valve.color case final color?) color,
          }.take(4).toList(),
        MapColorBy.isolationValve =>
          MapPalettes.isolationValves.take(4).toList(),
        MapColorBy.section => MapPalettes.sections.values.take(4).toList(),
        MapColorBy.health => <Color>[
            TreeHealthStatus.healthy.visual.color,
            TreeHealthStatus.diseased.visual.color,
            TreeHealthStatus.yellowing.visual.color,
            MapPalettes.notChecked,
          ],
        MapColorBy.grade => <Color>[
            for (final grade in TreeGrade.values.reversed.take(4))
              grade.visual.color,
          ],
      };

  @override
  Widget build(BuildContext context) => PopupMenuButton<MapColorBy>(
        key: buttonKey ?? const Key('map-color-by'),
        tooltip: context.l10n.mapColorBy,
        icon: const Icon(Icons.palette_outlined),
        onSelected: onChanged,
        itemBuilder: (_) => <PopupMenuEntry<MapColorBy>>[
          for (final mode in MapColorBy.values)
            CheckedPopupMenuItem<MapColorBy>(
              key: Key('map-color-by-${mode.name}'),
              value: mode,
              checked: mode == value,
              child: Row(
                children: <Widget>[
                  for (final color in _strip(mode))
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsetsDirectional.only(end: 2),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  const SizedBox(width: 8),
                  Flexible(child: Text(mapColorByLabel(context.l10n, mode))),
                ],
              ),
            ),
        ],
      );
}

String mapColorByLabel(AppLocalizations l10n, MapColorBy mode) =>
    switch (mode) {
      MapColorBy.zone => l10n.mapColorByZone,
      MapColorBy.isolationValve => l10n.mapColorByValve,
      MapColorBy.section => l10n.mapColorBySection,
      MapColorBy.health => l10n.mapColorByHealth,
      MapColorBy.grade => l10n.mapColorByGrade,
    };

/// The key for the current colour-by mode; tap to open or close it.
class _ColorLegend extends StatefulWidget {
  const _ColorLegend({required this.map, required this.colorBy});

  final ProjectedFarmMap map;
  final MapColorBy colorBy;

  @override
  State<_ColorLegend> createState() => _ColorLegendState();
}

class _ColorLegendState extends State<_ColorLegend> {
  bool _open = true;

  List<(Color, String)> _entries(AppLocalizations l10n) =>
      switch (widget.colorBy) {
        MapColorBy.zone => const <(Color, String)>[],
        MapColorBy.isolationValve => <(Color, String)>[
            for (var index = 0;
                index < MapPalettes.isolationValves.length;
                index++)
              (
                MapPalettes.isolationValves[index],
                'ML-${(index + 1).toString().padLeft(2, '0')}',
              ),
          ],
        MapColorBy.section => <(Color, String)>[
            for (final section in widget.map.data.sections)
              if (section.treeCount > 0)
                (MapPalettes.section(section.id), section.id),
          ],
        MapColorBy.health => <(Color, String)>[
            for (final status in TreeHealthStatus.values)
              // Inactive trees aren't drawn; damage is no longer reported.
              if (status != TreeHealthStatus.inactive &&
                  status != TreeHealthStatus.damaged)
                (status.visual.color, status.localizedLabel(l10n)),
            (MapPalettes.notChecked, l10n.mapLegendNotChecked),
          ],
        MapColorBy.grade => <(Color, String)>[
            for (final grade in TreeGrade.values.reversed)
              (grade.visual.color, grade.localizedLabel(l10n)),
            (MapPalettes.notChecked, l10n.treeGradeNone),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entries = _entries(l10n);
    return Material(
      key: const Key('map-color-legend'),
      color: AppColors.card.withOpacity(0.94),
      borderRadius: BorderRadius.circular(14),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.palette_outlined, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    mapColorByLabel(l10n, widget.colorBy),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Icon(_open ? Icons.expand_more : Icons.expand_less, size: 18),
                ],
              ),
              if (_open) ...<Widget>[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: <Widget>[
                    for (final (color, label) in entries)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(label, style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon),
      );
}

class _SectionActions extends StatelessWidget {
  const _SectionActions({
    required this.createTaskLabel,
    required this.createInspectionLabel,
    required this.addPitLabel,
    required this.onCreateTask,
    required this.onCreateInspection,
    required this.onAddPit,
  });

  final String createTaskLabel;
  final String createInspectionLabel;
  final String addPitLabel;
  final VoidCallback onCreateTask;
  final VoidCallback onCreateInspection;
  final VoidCallback onAddPit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 520) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Tooltip(
                        message: createTaskLabel,
                        child: OutlinedButton(
                          key: const Key('map-section-create-task'),
                          onPressed: onCreateTask,
                          child: _CompactActionLabel(
                            icon: Icons.assignment_add,
                            label: createTaskLabel,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Tooltip(
                        message: addPitLabel,
                        child: FilledButton(
                          key: const Key('map-section-add-pit'),
                          onPressed: onAddPit,
                          child: _CompactActionLabel(
                            icon: Icons.add_location_alt,
                            label: addPitLabel,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('map-section-create-inspection'),
                  onPressed: onCreateInspection,
                  icon: const Icon(Icons.route_outlined),
                  label: Text(createInspectionLabel),
                ),
              ],
            );
          }
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  key: const Key('map-section-create-task'),
                  onPressed: onCreateTask,
                  icon: const Icon(Icons.assignment_add, size: 18),
                  label: Text(createTaskLabel),
                ),
                OutlinedButton.icon(
                  key: const Key('map-section-create-inspection'),
                  onPressed: onCreateInspection,
                  icon: const Icon(Icons.route_outlined, size: 18),
                  label: Text(createInspectionLabel),
                ),
                FilledButton.icon(
                  key: const Key('map-section-add-pit'),
                  onPressed: onAddPit,
                  icon: const Icon(Icons.add_location_alt),
                  label: Text(addPitLabel),
                ),
              ],
            ),
          );
        },
      );
}

class _CompactActionLabel extends StatelessWidget {
  const _CompactActionLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 18),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
}

class _SectionFilter extends StatelessWidget {
  const _SectionFilter({
    required this.sections,
    required this.plantingPitCounts,
    required this.selected,
    required this.onSelected,
  });
  final List<FarmSectionGeometry> sections;
  final Map<String, int> plantingPitCounts;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 42,
        child: ListView.separated(
          key: const Key('map-section-filter'),
          scrollDirection: Axis.horizontal,
          itemCount: sections.length + 1,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, index) {
            final section = index == 0 ? null : sections[index - 1];
            final active = selected == section?.id;
            final pitCount =
                section == null ? 0 : plantingPitCounts[section.id] ?? 0;
            return ChoiceChip(
              key: Key('section-${section?.id ?? 'all'}'),
              selected: active,
              onSelected: (_) => onSelected(section?.id),
              label: section == null
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(Icons.grid_view_outlined, size: 16),
                        const SizedBox(width: 5),
                        Text(context.l10n.mapAllSections),
                      ],
                    )
                  : _SectionChipLabel(
                      sectionName: context.l10n.mapSectionName(section.id),
                      treeCount: section.treeCount,
                      pitCount: pitCount,
                    ),
            );
          },
        ),
      );
}

class _SectionChipLabel extends StatelessWidget {
  const _SectionChipLabel({
    required this.sectionName,
    required this.treeCount,
    required this.pitCount,
  });

  final String sectionName;
  final int treeCount;
  final int pitCount;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.grid_view_outlined, size: 16),
          const SizedBox(width: 4),
          Text(sectionName),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 7),
            child: Text('/'),
          ),
          const Icon(Icons.park_outlined, size: 16),
          const SizedBox(width: 4),
          Text(treeCount.toString()),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 7),
            child: Text('/'),
          ),
          const Icon(Icons.location_on_outlined, size: 16),
          const SizedBox(width: 4),
          Text(pitCount.toString()),
        ],
      );
}

class _MapSummary extends StatelessWidget {
  const _MapSummary({
    required this.map,
    required this.selected,
    required this.selectedPlantingPit,
    this.selectedZoneLabel,
  });
  final ProjectedFarmMap map;
  final FarmTree? selected;
  final String? selectedZoneLabel;
  final PlantingPit? selectedPlantingPit;

  // Scrolls so a short window (a laptop browser) never clips the details.
  @override
  Widget build(BuildContext context) => WahatCard(
        child: SingleChildScrollView(
          child: _content(context),
        ),
      );

  Widget _content(BuildContext context) => selectedPlantingPit != null
      ? _PlantingPitContent(pit: selectedPlantingPit!)
      : selected == null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.touch_app_outlined,
                  size: 40,
                  color: AppColors.green,
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.mapSelectAnyTree,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  context.l10n.mapTreePointsAvailable(map.data.trees.length),
                ),
              ],
            )
          : TreeDetailContent(
              tree: TreeIdentity.fromMapTree(
                selected!,
                zoneLabel: selectedZoneLabel,
              ),
            );
}

class _PlantingPitCreateSheet extends StatefulWidget {
  const _PlantingPitCreateSheet({
    required this.repository,
    required this.farmId,
    required this.section,
    required this.onCreated,
  });

  final PlantingPitRepository repository;
  final String farmId;
  final FarmSection section;
  final VoidCallback onCreated;

  @override
  State<_PlantingPitCreateSheet> createState() =>
      _PlantingPitCreateSheetState();
}

class _PlantingPitCreateSheetState extends State<_PlantingPitCreateSheet> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _row = TextEditingController();
  final _number = TextEditingController();
  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  final _notes = TextEditingController();
  DateTime? _plannedFor;
  String? _formError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _code.text = 'PIT-${widget.section.code}-';
  }

  @override
  void dispose() {
    _code.dispose();
    _row.dispose();
    _number.dispose();
    _latitude.dispose();
    _longitude.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _plannedFor ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (selected != null && mounted) {
      setState(() => _plannedFor = selected);
    }
  }

  String? _positiveInteger(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final parsed = int.tryParse(text);
    return parsed == null || parsed <= 0
        ? context.l10n.inventoryInvalidNumber
        : null;
  }

  String? _coordinate(String? value, double min, double max) {
    final parsed = double.tryParse(value?.trim() ?? '');
    return parsed == null || parsed < min || parsed > max
        ? context.l10n.plantingPitInvalidCoordinate
        : null;
  }

  Future<void> _save() async {
    setState(() => _formError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final rowText = _row.text.trim();
    final numberText = _number.text.trim();
    if (rowText.isEmpty != numberText.isEmpty) {
      setState(() => _formError = context.l10n.plantingPitGridPairRequired);
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.repository.create(
        PlantingPitDraft(
          farmId: widget.farmId,
          sectionId: widget.section.id,
          pitCode: _code.text,
          rowNumber: rowText.isEmpty ? null : int.parse(rowText),
          pitNumber: numberText.isEmpty ? null : int.parse(numberText),
          latitude: double.parse(_latitude.text.trim()),
          longitude: double.parse(_longitude.text.trim()),
          plannedFor: _plannedFor,
          notes: _notes.text,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onCreated();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = context.l10n.plantingPitCreateFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            0,
            14,
            14 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: WahatCard(
            key: const Key('planting-pit-create-sheet'),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720, maxHeight: 650),
              child: SingleChildScrollView(
                child: Form(
                  key: _formKey,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final fieldWidth = constraints.maxWidth >= 600
                          ? (constraints.maxWidth - 12) / 2
                          : constraints.maxWidth;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Eyebrow(context.l10n.plantingPitEyebrow),
                          const SizedBox(height: 4),
                          Text(
                            context.l10n.plantingPitCreateTitle,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.l10n
                                .plantingPitSection(widget.section.code),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('planting-pit-code-field'),
                            controller: _code,
                            textCapitalization: TextCapitalization.characters,
                            decoration: InputDecoration(
                              labelText: context.l10n.plantingPitCodeField,
                            ),
                            validator: (value) => value?.trim().isEmpty ?? true
                                ? context.l10n.plantingPitRequiredField
                                : null,
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: <Widget>[
                              SizedBox(
                                width: fieldWidth,
                                child: TextFormField(
                                  key: const Key('planting-pit-row-field'),
                                  controller: _row,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: context.l10n.plantingPitRowField,
                                  ),
                                  validator: _positiveInteger,
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: TextFormField(
                                  key: const Key('planting-pit-number-field'),
                                  controller: _number,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText:
                                        context.l10n.plantingPitNumberField,
                                  ),
                                  validator: _positiveInteger,
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: TextFormField(
                                  key: const Key('planting-pit-latitude-field'),
                                  controller: _latitude,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                                  decoration: InputDecoration(
                                    labelText:
                                        context.l10n.plantingPitLatitudeField,
                                  ),
                                  validator: (value) =>
                                      _coordinate(value, -90, 90),
                                ),
                              ),
                              SizedBox(
                                width: fieldWidth,
                                child: TextFormField(
                                  key:
                                      const Key('planting-pit-longitude-field'),
                                  controller: _longitude,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                                  decoration: InputDecoration(
                                    labelText:
                                        context.l10n.plantingPitLongitudeField,
                                  ),
                                  validator: (value) =>
                                      _coordinate(value, -180, 180),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            key: const Key('planting-pit-date-field'),
                            onPressed: _saving ? null : _pickDate,
                            icon: const Icon(Icons.event_outlined),
                            label: Text(
                              _plannedFor == null
                                  ? context.l10n.plantingPitPlannedDateField
                                  : MaterialLocalizations.of(context)
                                      .formatMediumDate(_plannedFor!),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _notes,
                            maxLines: 3,
                            decoration: InputDecoration(
                              labelText: context.l10n.plantingPitNotesField,
                            ),
                          ),
                          if (_formError != null) ...<Widget>[
                            const SizedBox(height: 10),
                            Text(
                              _formError!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            key: const Key('planting-pit-save'),
                            onPressed: _saving ? null : _save,
                            icon: _saving
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.add_location_alt),
                            label: Text(
                              _saving
                                  ? context.l10n.plantingPitSaving
                                  : context.l10n.plantingPitSave,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _PlantingPitSheet extends StatefulWidget {
  const _PlantingPitSheet({
    required this.pit,
    required this.sectionCode,
    required this.onChanged,
    this.onAdvance,
    this.onCancel,
  });

  final PlantingPit pit;
  final String sectionCode;
  final Future<void> Function()? onAdvance;
  final Future<void> Function()? onCancel;
  final VoidCallback onChanged;

  @override
  State<_PlantingPitSheet> createState() => _PlantingPitSheetState();
}

class _PlantingPitSheetState extends State<_PlantingPitSheet> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onChanged();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.plantingPitUpdateFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: WahatCard(
            key: const Key('planting-pit-sheet'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _PlantingPitContent(
                  pit: widget.pit,
                  sectionCode: widget.sectionCode,
                ),
                if (widget.onAdvance != null || widget.onCancel != null) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      if (widget.onAdvance != null)
                        FilledButton.icon(
                          key: const Key('planting-pit-advance'),
                          onPressed:
                              _busy ? null : () => _run(widget.onAdvance!),
                          icon: _busy
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.arrow_forward),
                          label: Text(
                            _busy
                                ? context.l10n.plantingPitUpdating
                                : context.l10n.plantingPitAdvanceTo(
                                    _plantingPitStatusLabel(
                                      context,
                                      widget.pit.status.next!,
                                    ),
                                  ),
                          ),
                        ),
                      if (widget.onCancel != null)
                        OutlinedButton.icon(
                          key: const Key('planting-pit-cancel'),
                          onPressed:
                              _busy ? null : () => _run(widget.onCancel!),
                          icon: const Icon(Icons.block_outlined),
                          label: Text(context.l10n.plantingPitCancel),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      );
}

class _PlantingPitContent extends StatelessWidget {
  const _PlantingPitContent({required this.pit, this.sectionCode});

  final PlantingPit pit;
  final String? sectionCode;

  @override
  Widget build(BuildContext context) {
    final plannedFor = pit.plannedFor;
    final latitude = pit.latitude;
    final longitude = pit.longitude;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Eyebrow(context.l10n.plantingPitEyebrow),
        const SizedBox(height: 4),
        Text(
          pit.pitCode,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            Chip(label: Text(_plantingPitStatusLabel(context, pit.status))),
            if (sectionCode != null)
              Chip(
                label: Text(context.l10n.plantingPitSection(sectionCode!)),
              ),
          ],
        ),
        if (pit.rowNumber != null || pit.pitNumber != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            context.l10n.plantingPitPosition(
              pit.rowNumber?.toString() ?? '—',
              pit.pitNumber?.toString() ?? '—',
            ),
          ),
        ],
        if (latitude != null && longitude != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            context.l10n.plantingPitCoordinates(
              latitude.toStringAsFixed(6),
              longitude.toStringAsFixed(6),
            ),
            textDirection: TextDirection.ltr,
          ),
        ],
        if (plannedFor != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            context.l10n.plantingPitPlannedFor(
              MaterialLocalizations.of(context).formatMediumDate(plannedFor),
            ),
          ),
        ],
        if (pit.notes?.isNotEmpty ?? false) ...<Widget>[
          const SizedBox(height: 10),
          Text(pit.notes!),
        ],
      ],
    );
  }
}

String _plantingPitStatusLabel(
  BuildContext context,
  PlantingPitStatus status,
) =>
    switch (status) {
      PlantingPitStatus.planned => context.l10n.plantingPitStatusPlanned,
      PlantingPitStatus.marked => context.l10n.plantingPitStatusMarked,
      PlantingPitStatus.dug => context.l10n.plantingPitStatusDug,
      PlantingPitStatus.prepared => context.l10n.plantingPitStatusPrepared,
      PlantingPitStatus.completed => context.l10n.plantingPitStatusCompleted,
      PlantingPitStatus.cancelled => context.l10n.plantingPitStatusCancelled,
    };

class _MapError extends StatelessWidget {
  const _MapError({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.l10n.mapGeometryFailed(error.toString()),
            textAlign: TextAlign.center,
          ),
        ),
      );
}
