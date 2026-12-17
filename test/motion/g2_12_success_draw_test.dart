import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const double _size = 100;

Widget _host(Widget child, {bool reduce = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(
    textDirection: TextDirection.rtl,
    child: Center(child: child),
  ),
);

Widget _check({int trigger = 0, VoidCallback? onEnd}) => FxAnimatedCheck(
  size: _size,
  autoPlay: false,
  showCircle: false,
  delay: const Duration(milliseconds: 140),
  duration: const Duration(milliseconds: 640),
  curve: FxCurves.glide,
  trigger: trigger,
  onAnimationEnd: onEnd,
);

Finder get _paint => find.descendant(
  of: find.byType(FxAnimatedCheck),
  matching: find.byType(CustomPaint),
);

/// Bounds of the drawn mark, or null when nothing is drawn.
Rect? _mark(WidgetTester tester) {
  Rect? bounds;
  expect(
    tester.renderObject(_paint),
    paints..everything((method, args) {
      if (method == #drawPath) {
        final b = (args[0] as Path).getBounds();
        if (!b.isEmpty || b.width > 0 || b.height > 0) bounds = b;
      }
      return true;
    }),
  );
  return bounds;
}

void main() {
  testWidgets('12 success draw: drawing starts at 140ms and completes at '
      '780ms', (tester) async {
    await tester.pumpWidget(_host(_check()));
    expect(_mark(tester), isNull);
    await tester.pumpWidget(_host(_check(trigger: 1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    expect(_mark(tester), isNull, reason: 'still in the 140ms delay');
    await tester.pump(const Duration(milliseconds: 30)); // 160ms
    final early = _mark(tester)!;
    // Starts at the short stroke's top.
    expect(early.left, closeTo(_size * 0.28, 1));
    expect(early.top, closeTo(_size * 0.52, 1));

    await tester.pump(const Duration(milliseconds: 610)); // 770ms
    expect(_mark(tester)!.top, greaterThan(_size * 0.34));
    await tester.pump(const Duration(milliseconds: 10)); // 780ms
    final done = _mark(tester)!;
    expect(done.right, closeTo(_size * 0.72, 0.5));
    expect(done.top, closeTo(_size * 0.34, 0.5));
    expect(done.bottom, closeTo(_size * 0.68, 0.5));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('12 success draw: the short stroke completes before the long '
      'one starts', (tester) async {
    await tester.pumpWidget(_host(_check()));
    await tester.pumpWidget(_host(_check(trigger: 1)));
    await tester.pump();
    var sawShortOnly = false;
    for (var t = 0; t <= 800; t += 8) {
      final mark = _mark(tester);
      if (mark != null) {
        final longStarted = mark.top < _size * 0.52 - 0.5;
        final shortDone = mark.right >= _size * 0.44 - 0.5;
        if (!longStarted) sawShortOnly = true;
        if (longStarted) expect(shortDone, isTrue, reason: 'at ${t}ms');
      }
      await tester.pump(const Duration(milliseconds: 8));
    }
    expect(sawShortOnly, isTrue);
  });

  testWidgets('12 success draw: redraw restarts mid-draw, three redraws end '
      'three times', (tester) async {
    var ends = 0;
    void onEnd() => ends++;
    await tester.pumpWidget(_host(_check(onEnd: onEnd)));
    for (var i = 1; i <= 3; i++) {
      await tester.pumpWidget(_host(_check(trigger: i, onEnd: onEnd)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
    }
    expect(ends, 3);

    // A redraw mid-draw starts the path from zero again.
    await tester.pumpWidget(_host(_check(trigger: 4, onEnd: onEnd)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final before = _mark(tester)!;
    await tester.pumpWidget(_host(_check(trigger: 5, onEnd: onEnd)));
    await tester.pump();
    expect(_mark(tester), isNull);
    expect(before.width, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 800));
    expect(ends, 4);
  });

  testWidgets('12 success draw: reduced motion shows the mark at once', (
    tester,
  ) async {
    var ends = 0;
    await tester.pumpWidget(_host(_check(onEnd: () => ends++), reduce: true));
    await tester.pumpWidget(
      _host(_check(trigger: 1, onEnd: () => ends++), reduce: true),
    );
    await tester.pump();
    expect(_mark(tester)!.right, closeTo(_size * 0.72, 0.5));
    expect(ends, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('12 success draw: leaving mid-draw is clean', (tester) async {
    await tester.pumpWidget(_host(_check()));
    await tester.pumpWidget(_host(_check(trigger: 1)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(_host(const SizedBox()));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('12 success draw: the default circle-then-check is unchanged', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const FxAnimatedCheck(size: _size)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    // Still drawing the circle, no mark yet.
    expect(tester.renderObject(_paint), paints..arc());
    expect(tester.renderObject(_paint), paintsExactlyCountTimes(#drawPath, 0));
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      tester.renderObject(_paint),
      paints
        ..arc()
        ..path(),
    );
  });
}
