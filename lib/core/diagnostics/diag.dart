import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

/// Counters for finding runaway work on a phone, where there are no
/// developer tools. Off unless the page was opened with `?diag=1`; then a
/// small panel shows each counter per second (2026-10-21, the inspection
/// page reloading every minute on iPhones).
abstract final class Diag {
  static final bool enabled =
      kIsWeb && Uri.base.queryParameters.containsKey('diag');

  static final Map<String, int> _counts = <String, int>{};
  static final Map<String, String> _last = <String, String>{};

  static void hit(String key, [String? detail]) {
    if (!enabled) return;
    _counts[key] = (_counts[key] ?? 0) + 1;
    if (detail != null) _last[key] = detail;
  }

  static Map<String, int> snapshot() => Map<String, int>.of(_counts);
  static String? last(String key) => _last[key];
}

/// The `?diag=1` panel: counts per second over the last two seconds.
class DiagOverlay extends StatefulWidget {
  const DiagOverlay({required this.child, super.key});

  final Widget child;

  @override
  State<DiagOverlay> createState() => _DiagOverlayState();
}

class _DiagOverlayState extends State<DiagOverlay> {
  Timer? _timer;
  Map<String, int> _previous = const <String, int>{};
  Map<String, double> _rates = const <String, double>{};
  Map<String, int> _totals = const <String, int>{};

  @override
  void initState() {
    super.initState();
    if (!Diag.enabled) return;
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      final transient = SchedulerBinding.instance.transientCallbackCount;
      Diag.hit('frame', 'animations=$transient');
      if (transient > 0) Diag.hit('frame.animating');
    });
    PaintingBinding.instance.systemFonts
        .addListener(() => Diag.hit('fonts.changed'));
    WidgetsBinding.instance.addObserver(_metrics);
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      final now = Diag.snapshot();
      setState(() {
        _rates = <String, double>{
          for (final entry in now.entries)
            entry.key: (entry.value - (_previous[entry.key] ?? 0)) / 2,
        };
        _totals = now;
        _previous = now;
      });
    });
  }

  final _metrics = _MetricsObserver();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_metrics);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Diag.enabled) return widget.child;
    final keys = _totals.keys.toList()..sort();
    return Stack(
      textDirection: TextDirection.ltr,
      children: <Widget>[
        widget.child,
        Positioned(
          left: 4,
          top: 120,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.all(4),
              color: const Color(0xDD000000),
              child: Text(
                [
                  for (final key in keys)
                    '$key ${_rates[key]?.toStringAsFixed(1)}/s '
                        '(${_totals[key]})'
                        '${Diag.last(key) == null ? '' : ' ${Diag.last(key)}'}',
                ].join('\n'),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 10,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Counts the app's requests to the server by path, for the `?diag=1` panel.
class DiagHttpClient extends http.BaseClient {
  DiagHttpClient([http.Client? inner]) : _inner = inner ?? http.Client();

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final path = request.url.path;
    final name = path.contains('/rpc/')
        ? 'rpc ${path.split('/rpc/').last}'
        : path.split('/').where((part) => part.isNotEmpty).take(3).join('/');
    Diag.hit('http', '${request.method} $name');
    return _inner.send(request);
  }
}

class _MetricsObserver with WidgetsBindingObserver {
  @override
  void didChangeMetrics() {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    Diag.hit('metrics.changed', '${view.physicalSize}');
  }
}
