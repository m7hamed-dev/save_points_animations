// Frame timings of the example's animated showcase while it scrolls.
//
// Measure in profile mode on a real device or desktop, never in debug mode
// and not on a simulator:
//   flutter drive --profile -d macos \
//     --driver=test_driver/integration_test.dart \
//     --target=integration_test/perf_test.dart
//
// The showcase loops forever, so this never waits for it to settle: it
// scrolls for a fixed time and prints a summary of the engine's FrameTimings,
// where "build" is the UI thread and "raster" the raster thread. They are
// read with addTimingsCallback, which needs no VM service connection (the
// macOS sandbox refuses the one watchPerformance opens).
import 'dart:convert';

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations_example/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      // Let the engine draw every frame, as in the app, not only those a pump
      // asks for.
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('scrolling the animated showcase', (tester) async {
    app.main();
    await tester.pump(const Duration(seconds: 2));

    final timings = <FrameTiming>[];
    void collect(List<FrameTiming> batch) => timings.addAll(batch);
    SchedulerBinding.instance.addTimingsCallback(collect);

    final scrollable = find.byType(Scrollable).first;
    for (final dy in const [-600.0, 600.0]) {
      for (var i = 0; i < 12; i++) {
        await tester.fling(scrollable, Offset(0, dy), 2500);
        await tester.pump(const Duration(milliseconds: 800));
      }
    }
    // Timings arrive in batches; give the last one time to land.
    await tester.pump(const Duration(seconds: 1));
    SchedulerBinding.instance.removeTimingsCallback(collect);

    final refreshRate = tester.view.display.refreshRate;
    debugPrint(
      'PERF ${jsonEncode({
        'frames': timings.length,
        'refresh_rate_hz': refreshRate,
        'build_ms': _summary([for (final t in timings) t.buildDuration]),
        'raster_ms': _summary([for (final t in timings) t.rasterDuration]),
        'over_budget': _overBudget(timings, refreshRate),
      })}',
    );
    expect(timings, isNotEmpty);
    expect(tester.takeException(), isNull);
  });
}

Map<String, double> _summary(List<Duration> durations) {
  final ms = [for (final d in durations) d.inMicroseconds / 1000]..sort();
  if (ms.isEmpty) return const {};
  double at(double p) => ms[((ms.length - 1) * p).round()];
  double round(double v) => (v * 100).round() / 100;
  return {
    'average': round(ms.reduce((a, b) => a + b) / ms.length),
    'p50': round(at(0.5)),
    'p90': round(at(0.9)),
    'p99': round(at(0.99)),
    'worst': round(ms.last),
  };
}

/// Frames whose UI or raster work took longer than one refresh interval.
Map<String, int> _overBudget(List<FrameTiming> timings, double refreshRate) {
  final budget = Duration(microseconds: (1e6 / refreshRate).round());
  return {
    'build': timings.where((t) => t.buildDuration > budget).length,
    'raster': timings.where((t) => t.rasterDuration > budget).length,
  };
}
