import 'dart:async';
import 'dart:convert';

import 'package:al_wahat_farm_flutter/core/app_services.dart';
import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/core/platform/app_foreground.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/data/dashboard_repository.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/owner_dashboard.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

enum DashboardStatus { idle, loading, ready, failure }

/// The periods the dashboard's trend numbers can cover.
const List<int> dashboardPeriods = <int>[1, 7, 30];

/// Loads the owner dashboard, keeps the section and period filters, and
/// caches the last result per filter so it opens offline.
class DashboardController extends ChangeNotifier {
  DashboardController({
    required DashboardRepository repository,
    required this.farmId,
    LocalCacheStore? cache,
    String cacheKeyPrefix = '${privateCachePrefix}dashboard',
  })  : _repository = repository,
        _cache = cache,
        _cacheKeyPrefix = cacheKeyPrefix;

  final DashboardRepository _repository;
  final String farmId;
  final LocalCacheStore? _cache;
  final String _cacheKeyPrefix;

  DashboardStatus _status = DashboardStatus.idle;
  OwnerDashboard? _dashboard;
  Object? _error;
  String? _sectionId;
  int _periodDays = 7;
  bool _loading = false;
  bool _reloadQueued = false;
  bool _disposed = false;

  DashboardStatus get status => _status;
  OwnerDashboard? get dashboard => _dashboard;
  Object? get error => _error;
  String? get sectionId => _sectionId;
  int get periodDays => _periodDays;
  bool get isRefreshing => _loading && _dashboard != null;

  /// True when what is shown came from the cache and the last refresh
  /// failed (offline, for example).
  bool get isStale => _error != null && _dashboard != null;

  Future<void> setSection(String? sectionId) async {
    if (sectionId == _sectionId) return;
    _sectionId = sectionId;
    _dashboard = null;
    _status = DashboardStatus.idle;
    _notify();
    await load();
  }

  Future<void> setPeriod(int days) async {
    if (days == _periodDays) return;
    _periodDays = days;
    await load();
  }

  Future<void> load() async {
    if (_loading) {
      _reloadQueued = true;
      return;
    }
    _loading = true;
    final section = _sectionId;
    final period = _periodDays;
    if (_dashboard == null) {
      _status = DashboardStatus.loading;
      _notify();
      await _readCache(section, period);
    } else {
      _notify();
    }
    try {
      final result = await _repository.load(
        farmId,
        sectionId: section,
        periodDays: period,
      );
      if (section == _sectionId && period == _periodDays) {
        _dashboard = result;
        _error = null;
        _status = DashboardStatus.ready;
        unawaited(_writeCache(section, period, result));
      }
    } catch (caught) {
      _error = caught;
      if (_dashboard == null) _status = DashboardStatus.failure;
    } finally {
      _loading = false;
      _notify();
    }
    if (_reloadQueued ||
        section != _sectionId ||
        period != _periodDays) {
      _reloadQueued = false;
      await load();
    }
  }

  /// Makes one fix task for a zone's issues, then reloads so the zone's
  /// list reflects it. Returns the task id.
  Future<String> createFixTask({
    required List<String> issueIds,
    required String assigneeProfileId,
    required String title,
    DateTime? scheduledFor,
  }) async {
    final taskId = await _repository.createFixTask(
      issueIds: issueIds,
      assigneeProfileId: assigneeProfileId,
      title: title,
      scheduledFor: scheduledFor,
      opId: const Uuid().v4(),
    );
    unawaited(load());
    return taskId;
  }

  String _cacheKey(String? section, int period) =>
      '$_cacheKeyPrefix:$farmId:${section ?? 'all'}:$period';

  Future<void> _readCache(String? section, int period) async {
    final cache = _cache;
    if (cache == null) return;
    try {
      final raw = await cache.read(_cacheKey(section, period));
      if (raw == null) return;
      _dashboard = OwnerDashboard.fromJson(
        Map<String, Object?>.from(jsonDecode(raw) as Map),
      );
      _status = DashboardStatus.ready;
      _notify();
    } catch (_) {
      // A corrupt cache is replaced by the next successful load.
    }
  }

  Future<void> _writeCache(
    String? section,
    int period,
    OwnerDashboard dashboard,
  ) async {
    final cache = _cache;
    if (cache == null) return;
    try {
      await cache.write(_cacheKey(section, period), jsonEncode(dashboard.json));
    } catch (_) {
      // Caching is best effort.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class DashboardScope extends InheritedNotifier<DashboardController> {
  const DashboardScope({
    required DashboardController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static DashboardController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DashboardScope>()?.notifier;
}

/// Owns the [DashboardController] for the owner and the engineer: loads it,
/// and refreshes it every few minutes and whenever the app comes back to
/// the front.
class DashboardProvider extends StatefulWidget {
  const DashboardProvider({
    required this.farmId,
    required this.child,
    this.controller,
    this.refreshEvery = const Duration(minutes: 5),
    this.foreground,
    super.key,
  });

  final String farmId;
  final Widget child;

  /// Injected in tests; otherwise a Supabase-backed one is created.
  final DashboardController? controller;
  final Duration? refreshEvery;
  final Stream<void>? foreground;

  @override
  State<DashboardProvider> createState() => _DashboardProviderState();
}

class _DashboardProviderState extends State<DashboardProvider> {
  DashboardController? _controller;
  bool _owns = false;
  Timer? _timer;
  StreamSubscription<void>? _foreground;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final injected = widget.controller;
    if (injected != null) {
      _controller = injected;
    } else {
      try {
        _controller = DashboardController(
          repository: SupabaseDashboardRepository(Supabase.instance.client),
          farmId: widget.farmId,
          cache: AppServicesScope.maybeOf(context)?.cacheStore,
        );
        _owns = true;
      } catch (_) {
        _controller = null; // Supabase not initialized (tests)
      }
    }
    final controller = _controller;
    if (controller == null) return;
    unawaited(controller.load());
    final every = widget.refreshEvery;
    if (every != null) {
      _timer = Timer.periodic(every, (_) => controller.load());
    }
    _foreground = (widget.foreground ?? appForegroundEvents())
        .listen((_) => controller.load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_foreground?.cancel());
    if (_owns) _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return widget.child;
    return DashboardScope(controller: controller, child: widget.child);
  }
}
