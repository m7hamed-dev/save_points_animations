// Regression tests for FxRefreshIndicator (all 18 styles) and FxGlow from the
// December 2026 audit. The `findings` group covers the defects found (R1…R6);
// the `guards` group pins behavior the audit verified. R5 is skipped: fixing
// it changes what show()'s future reports, which needs a decision.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show RestorationManager;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

Widget _host(
  Widget child, {
  bool reduceMotion = false,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MediaQuery(
    data: MediaQueryData(
      disableAnimations: reduceMotion,
      textScaler: textScaler,
    ),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: DefaultTextStyle(
        style: const TextStyle(fontSize: 14, color: Color(0xFF222222)),
        child: child,
      ),
    ),
  );
}

/// A list without overscroll glow, so only the indicator can animate.
Widget _list({bool reverse = false}) => ScrollConfiguration(
  behavior: const ScrollBehavior().copyWith(overscroll: false),
  child: ListView.builder(
    reverse: reverse,
    itemCount: 40,
    itemBuilder: (context, i) => SizedBox(height: 50, child: Text('Item $i')),
  ),
);

/// Drags the list down by [dy] in 10px steps, one frame each, and lets go
/// unless [hold].
Future<TestGesture> _pull(
  WidgetTester tester,
  double dy, {
  bool hold = false,
}) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(Scrollable).first),
  );
  for (var moved = 0.0; moved < dy; moved += 10) {
    await gesture.moveBy(const Offset(0, 10));
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (!hold) await gesture.up();
  return gesture;
}

/// Pumps [ms] milliseconds as 16ms frames.
Future<void> _frames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Records objects of type [T] created and disposed while it listens.
class _Allocations<T> {
  _Allocations() {
    FlutterMemoryAllocations.instance.addListener(_on);
  }

  final created = <Object>{};
  final disposed = <Object>{};

  void _on(ObjectEvent event) {
    final object = event.object;
    if (object is! T || object is RestorationManager) return;
    if (event is ObjectCreated) created.add(object);
    if (event is ObjectDisposed) disposed.add(object);
  }

  Set<Object> get alive => created.difference(disposed);

  void stop() => FlutterMemoryAllocations.instance.removeListener(_on);
}

void main() {
  late List<FxRefreshStatus?> statuses;
  late Completer<void> refresh;
  late int refreshes;

  setUp(() {
    statuses = [];
    refreshes = 0;
  });

  // A new completer per call, made inside the test's fake-async zone.
  Future<void> onRefresh() {
    refreshes++;
    return (refresh = Completer<void>()).future;
  }

  Widget indicator({
    Key? key,
    FxRefreshStyle style = FxRefreshStyle.ring,
    String? text,
    Future<void> Function()? onRefreshOverride,
    Widget? child,
  }) => FxRefreshIndicator(
    key: key,
    style: style,
    text: text,
    onRefresh: onRefreshOverride ?? onRefresh,
    onStatusChange: statuses.add,
    child: child ?? _list(),
  );

  group('findings', () {
    // R1: under reduced motion the capsule's AnimatedSize gets
    // Duration.zero, and RenderAnimatedSize then re-dirties itself inside its
    // own performLayout whenever the label's width changes.
    testWidgets('R1: capsule runs a cycle under reduced motion without '
        'layout assertions', (tester) async {
      final errors = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) =>
          errors.add(details.exceptionAsString().split('\n').first);
      try {
        await tester.pumpWidget(
          _host(indicator(style: FxRefreshStyle.capsule), reduceMotion: true),
        );
        await _pull(tester, 200);
        await _frames(tester, 300);
        refresh.complete();
        await _frames(tester, 300);
      } finally {
        FlutterError.onError = previous;
      }
      expect(statuses.last, isNull);
      expect(errors, isEmpty);
    });

    // R2: the capsule rebuilds its badge (and the icon's AnimatedSwitcher,
    // whose transitionBuilder is a fresh closure) on every pull frame, and
    // _swap() makes a CurvedAnimation per transition build that is never
    // disposed: each one leaves a status listener on the switcher's
    // controller.
    testWidgets('R2: capsule does not create undisposed CurvedAnimations '
        'on every pull frame', (tester) async {
      final curves = _Allocations<CurvedAnimation>();
      addTearDown(curves.stop);
      await tester.pumpWidget(_host(indicator(style: FxRefreshStyle.capsule)));
      final gesture = await _pull(tester, 40, hold: true);
      await _frames(tester, 400);

      // 30 frames of pull that stay short of the trigger point: the status
      // does not change, so nothing needs a new transition.
      final before = curves.created.length;
      for (var i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, 1));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final perHold = curves.created.length - before;

      await gesture.up();
      await _frames(tester, 1000);
      await tester.pumpWidget(_host(const SizedBox()));
      await tester.pump();

      expect(perHold, lessThanOrEqualTo(2), reason: 'created during the hold');
      expect(curves.alive, isEmpty, reason: 'never disposed');
    });

    // R3: onRefresh is called after _spin.repeat() with no guard, so a
    // synchronous throw leaves the indicator in `refresh` forever with the
    // spin controller ticking every frame, and show() never completes.
    testWidgets('R3: an onRefresh that throws synchronously does not leave '
        'the indicator spinning forever', (tester) async {
      final key = GlobalKey<FxRefreshIndicatorState>();
      await tester.pumpWidget(
        _host(
          indicator(
            key: key,
            onRefreshOverride: () => throw StateError('offline'),
          ),
        ),
      );
      final errors = <Object>[];
      var shown = false;
      // In a guarded zone so the thrown error is observed, not fatal.
      runZonedGuarded(
        () => unawaited(
          key.currentState!.show().whenComplete(() => shown = true),
        ),
        (error, _) => errors.add(error),
      );
      await _frames(tester, 3000);

      expect(errors, [isStateError]);
      expect(statuses.last, isNull, reason: 'stuck in refresh');
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
      expect(shown, isTrue, reason: 'show() future never completes');
    });

    // R4: show() during the finish animation does not reset _exit (only
    // _start() does, and it is skipped when the status is not null), so the
    // next finish animation starts at 1 and is skipped.
    testWidgets('R4: show() during the finish animation still plays the '
        'next finish animation', (tester) async {
      final key = GlobalKey<FxRefreshIndicatorState>();
      await tester.pumpWidget(_host(indicator(key: key)));
      await _pull(tester, 200);
      await _frames(tester, 300);
      refresh.complete();
      await tester.pump();
      await _frames(tester, 300);
      expect(statuses.last, FxRefreshStatus.done);

      unawaited(key.currentState!.show());
      await _frames(tester, 1500);
      expect(statuses.last, FxRefreshStatus.refresh);

      refresh.complete();
      await tester.pump();
      await _frames(tester, 100);
      // The ring's finish animation lasts 950ms.
      expect(statuses.last, FxRefreshStatus.done);
    });

    // R5: whenComplete() returns a future that carries onRefresh's error and
    // nobody listens to it, so a failed refresh is reported as an unhandled
    // error even when the caller handles show()'s future, which completes
    // normally.
    testWidgets(
      'R5: a failing onRefresh does not escape as an unhandled '
      'error when show() is handled',
      (tester) async {
        final key = GlobalKey<FxRefreshIndicatorState>();
        await tester.pumpWidget(
          _host(
            indicator(
              key: key,
              onRefreshOverride: () async => throw StateError('offline'),
            ),
          ),
        );
        final unhandled = <Object>[];
        runZonedGuarded(
          () => unawaited(
            key.currentState!.show().then((_) {}, onError: (Object _) {}),
          ),
          (error, _) => unhandled.add(error),
        );
        await _frames(tester, 2500);
        expect(statuses.last, isNull);
        expect(unhandled, isEmpty);
      },
      // Open: silencing the error, or passing it to show()'s future, changes
      // show()'s contract (Material's RefreshIndicator also lets it escape).
      skip: true,
    );

    // R6: the completer behind show() is completed only while mounted, so
    // removing the indicator mid-refresh leaves show()'s future pending
    // forever, though onRefresh's future completed.
    testWidgets('R6: show() completes with onRefresh even if the indicator '
        'was removed meanwhile', (tester) async {
      final key = GlobalKey<FxRefreshIndicatorState>();
      await tester.pumpWidget(_host(indicator(key: key)));
      var shown = false;
      unawaited(key.currentState!.show().then((_) => shown = true));
      await _frames(tester, 300);
      expect(statuses.last, FxRefreshStatus.refresh);

      await tester.pumpWidget(_host(const SizedBox()));
      refresh.complete();
      await _frames(tester, 100);
      expect(shown, isTrue);
    });
  });

  group('guards', () {
    for (final style in FxRefreshStyle.values) {
      testWidgets('${style.name}: nothing ticks once it is gone, after a '
          'cancel or a refresh', (tester) async {
        await tester.pumpWidget(_host(indicator(style: style)));
        await _pull(tester, 40);
        await _frames(tester, 1500);
        expect(statuses.last, isNull);
        expect(SchedulerBinding.instance.transientCallbackCount, 0);

        await _pull(tester, 200);
        await _frames(tester, 600);
        refresh.complete();
        await _frames(tester, 2500);
        expect(statuses.last, isNull);
        expect(SchedulerBinding.instance.transientCallbackCount, 0);
        expect(tester.binding.hasScheduledFrame, isFalse);
      });

      testWidgets('${style.name}: controllers, notifiers and text painters '
          'are disposed', (tester) async {
        final controllers = _Allocations<AnimationController>();
        final notifiers = _Allocations<ChangeNotifier>();
        final painters = _Allocations<TextPainter>();
        addTearDown(() {
          controllers.stop();
          notifiers.stop();
          painters.stop();
        });
        await tester.pumpWidget(_host(indicator(style: style, text: 'savyo')));
        await _pull(tester, 200);
        await _frames(tester, 3000);
        refresh.complete();
        await _frames(tester, 2500);
        await tester.pumpWidget(_host(const SizedBox()));
        await tester.pump();
        expect(controllers.alive, isEmpty);
        expect(notifiers.alive, isEmpty);
        expect(painters.alive, isEmpty);
      });

      testWidgets('${style.name}: a reversed list refreshes from its '
          'visual top', (tester) async {
        await tester.pumpWidget(
          _host(indicator(style: style, child: _list(reverse: true))),
        );
        final position = tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position;
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();
        await _pull(tester, 200);
        await _frames(tester, 600);
        expect(refreshes, 1);
        refresh.complete();
        await _frames(tester, 2500);
        expect(statuses.last, isNull);
      });

      testWidgets('${style.name}: a 60px-wide host, empty text and a 3x '
          'text scale do not throw', (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(60, 400);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _host(
            indicator(style: style, text: ''),
            textScaler: const TextScaler.linear(3),
          ),
        );
        await _pull(tester, 200);
        await _frames(tester, 1200);
        refresh.complete();
        await _frames(tester, 2500);
        expect(statuses.last, isNull);
        expect(tester.takeException(), isNull);
      });

      // The capsule is R1.
      if (style != FxRefreshStyle.capsule) {
        testWidgets('${style.name}: holds still under reduced motion and '
            'still completes', (tester) async {
          await tester.pumpWidget(
            _host(indicator(style: style), reduceMotion: true),
          );
          await _pull(tester, 200);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          expect(statuses.last, FxRefreshStatus.refresh);
          expect(SchedulerBinding.instance.transientCallbackCount, 0);
          refresh.complete();
          await tester.pump();
          await tester.pump();
          expect(statuses.last, isNull);
        });
      }
    }

    testWidgets('the style and word can change mid-refresh', (tester) async {
      var style = FxRefreshStyle.ring;
      var text = 'abc';
      late StateSetter set;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return indicator(style: style, text: text);
            },
          ),
        ),
      );
      await _pull(tester, 200);
      await _frames(tester, 400);
      for (final next in FxRefreshStyle.values) {
        set(() {
          style = next;
          text = '$text!';
        });
        await _frames(tester, 200);
      }
      refresh.complete();
      await _frames(tester, 2500);
      expect(statuses.last, isNull);
      expect(tester.takeException(), isNull);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    });

    Widget glow(FxGlowStyle style, {Widget? child}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: FxGlow(
          style: style,
          child: child ?? const SizedBox(width: 100, height: 50),
        ),
      ),
    );

    testWidgets('FxGlow: leaving hover while pressed resets the flare', (
      tester,
    ) async {
      await tester.pumpWidget(glow(FxGlowStyle.hover));
      final touch = await tester.startGesture(
        tester.getCenter(find.byType(FxGlow)),
      );
      await _frames(tester, 300);
      await tester.pumpWidget(glow(FxGlowStyle.pulse));
      await tester.pump();
      await touch.up();
      await tester.pumpWidget(glow(FxGlowStyle.hover));
      await tester.pumpAndSettle();
      final painter = tester.renderObject(
        find.descendant(
          of: find.byType(FxGlow),
          matching: find.byType(CustomPaint),
        ),
      );
      // Only the faint resting halo.
      expect(painter, paintsExactlyCountTimes(#drawRRect, 1));
    });

    for (final style in FxGlowStyle.values) {
      testWidgets('FxGlow ${style.name}: a zero-size child is fine and '
          'everything is disposed', (tester) async {
        final controllers = _Allocations<AnimationController>();
        final notifiers = _Allocations<ChangeNotifier>();
        addTearDown(() {
          controllers.stop();
          notifiers.stop();
        });
        await tester.pumpWidget(glow(style, child: const SizedBox.shrink()));
        await _frames(tester, 200);
        await tester.pumpWidget(const SizedBox());
        expect(tester.takeException(), isNull);
        expect(controllers.alive, isEmpty);
        expect(notifiers.alive, isEmpty);
      });
    }
  });
}
