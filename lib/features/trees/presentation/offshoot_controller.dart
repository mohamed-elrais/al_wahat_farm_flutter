import 'dart:async';
import 'dart:convert';

import 'package:al_wahat_farm_flutter/core/app_services.dart';
import 'package:al_wahat_farm_flutter/core/cache/local_cache_store.dart';
import 'package:al_wahat_farm_flutter/core/platform/app_foreground.dart';
import 'package:al_wahat_farm_flutter/features/trees/data/tree_record_repository.dart';
import 'package:flutter/widgets.dart';

/// The owner's latest offshoot count per tree, for the dashboard's offshoot
/// card and the map's offshoot colours (OFFSHOOTS_DASHBOARD_PLAN.md). Owner
/// only. Kept on the phone, so both open offline.
class OffshootController extends ChangeNotifier {
  OffshootController({
    required TreeRecordRepository repository,
    required this.farmId,
    LocalCacheStore? cache,
    String cacheKeyPrefix = '${privateCachePrefix}offshoots',
  })  : _repository = repository,
        _cache = cache,
        _cacheKey = '$cacheKeyPrefix:$farmId';

  final TreeRecordRepository _repository;
  final String farmId;
  final LocalCacheStore? _cache;
  final String _cacheKey;

  Map<String, TreeOffshootCount> _counts = const <String, TreeOffshootCount>{};
  Map<String, int>? _numbers;
  bool _loaded = false;
  bool _loading = false;
  bool _disposed = false;
  Object? _error;

  /// Each counted tree's latest count, by tree id.
  Map<String, TreeOffshootCount> get counts => _counts;

  /// The counts alone, for the map: the same map object until a count
  /// changes, so the map keeps its drawn tiles.
  Map<String, int> get numbers => _numbers ??= Map<String, int>.unmodifiable(
        <String, int>{
          for (final entry in _counts.entries) entry.key: entry.value.count,
        },
      );

  /// True once the cache or the server answered.
  bool get hasLoaded => _loaded;

  /// The last refresh failed (offline, for example).
  Object? get error => _error;

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    if (!_loaded) await _readCache();
    try {
      _set(await _repository.farmOffshoots(farmId));
      _error = null;
      unawaited(_writeCache());
    } catch (caught) {
      _error = caught;
    } finally {
      _loading = false;
      _loaded = true;
      _notify();
    }
  }

  /// A count just made on this phone (the tree's Edit form or the walk),
  /// shown before the server has it. An older count never replaces a newer
  /// one.
  void show(String treeId, int count, DateTime countedAt) {
    final current = _counts[treeId];
    if (current != null && current.countedAt.isAfter(countedAt)) return;
    _set(<String, TreeOffshootCount>{
      ..._counts,
      treeId: TreeOffshootCount(count: count, countedAt: countedAt),
    });
    unawaited(_writeCache());
    _notify();
  }

  void _set(Map<String, TreeOffshootCount> counts) {
    _counts = Map<String, TreeOffshootCount>.unmodifiable(counts);
    _numbers = null;
  }

  Future<void> _readCache() async {
    final cache = _cache;
    if (cache == null) return;
    try {
      final raw = await cache.read(_cacheKey);
      if (raw == null) return;
      final json = Map<String, Object?>.from(jsonDecode(raw) as Map);
      _set(<String, TreeOffshootCount>{
        for (final entry in json.entries)
          entry.key: TreeOffshootCount.fromJson(
            Map<String, Object?>.from(entry.value! as Map),
          ),
      });
      _loaded = true;
      _notify();
    } catch (_) {
      // A corrupt cache is replaced by the next successful load.
    }
  }

  Future<void> _writeCache() async {
    final cache = _cache;
    if (cache == null) return;
    try {
      await cache.write(
        _cacheKey,
        jsonEncode(<String, Object?>{
          for (final entry in _counts.entries)
            entry.key: <String, Object?>{
              'offshoot_count': entry.value.count,
              'counted_at': entry.value.countedAt.toUtc().toIso8601String(),
            },
        }),
      );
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

/// The owner's [OffshootController]; absent for everyone else, which is how
/// screens know to hide offshoots.
class OffshootScope extends InheritedNotifier<OffshootController> {
  const OffshootScope({
    required OffshootController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static OffshootController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OffshootScope>()?.notifier;
}

/// Owns the owner's [OffshootController]: loads it, and again whenever the
/// app comes back to the front.
class OffshootProvider extends StatefulWidget {
  const OffshootProvider({
    required this.farmId,
    required this.child,
    this.controller,
    this.foreground,
    super.key,
  });

  final String farmId;
  final Widget child;

  /// Injected in tests; otherwise made from [TreeRecordScope].
  final OffshootController? controller;
  final Stream<void>? foreground;

  @override
  State<OffshootProvider> createState() => _OffshootProviderState();
}

class _OffshootProviderState extends State<OffshootProvider> {
  OffshootController? _controller;
  bool _owns = false;
  StreamSubscription<void>? _foreground;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final injected = widget.controller;
    if (injected != null) {
      _controller = injected;
    } else {
      final repository = TreeRecordScope.maybeOf(context);
      if (repository == null) return;
      _controller = OffshootController(
        repository: repository,
        farmId: widget.farmId,
        cache: AppServicesScope.maybeOf(context)?.cacheStore,
      );
      _owns = true;
    }
    final controller = _controller!;
    unawaited(controller.load());
    _foreground = (widget.foreground ?? appForegroundEvents())
        .listen((_) => controller.load());
  }

  @override
  void dispose() {
    unawaited(_foreground?.cancel());
    if (_owns) _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return widget.child;
    return OffshootScope(controller: controller, child: widget.child);
  }
}
