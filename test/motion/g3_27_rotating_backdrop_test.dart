import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g3_probe.dart';

Widget _card(int trigger, {bool reduce = false}) => g3Host(
  reduceMotion: reduce,
  Center(
    child: FxRotatingBackdrop(
      trigger: trigger,
      background: ColoredBox(color: Color(0xFF000000 + trigger * 0x1F3F5F)),
      child: const SizedBox(
        width: 300,
        height: 160,
        child: Center(child: Text('30% off')),
      ),
    ),
  ),
);

Finder get _layer => find
    .descendant(
      of: find.byType(FxRotatingBackdrop),
      matching: find.byType(Transform),
    )
    .first;

/// Angle in degrees (wrapped to (−180, 180]) and scale of the layer.
(double, double) _read(WidgetTester tester) {
  final m = tester.widget<Transform>(_layer).transform;
  final angle = math.atan2(m.entry(1, 0), m.entry(0, 0)) * 180 / math.pi;
  final scale = math.sqrt(
    m.entry(0, 0) * m.entry(0, 0) + m.entry(1, 0) * m.entry(1, 0),
  );
  return (angle, scale);
}

void main() {
  testWidgets('27 rotating backdrop: at 1100ms 56° and 125%, at 2200ms 125° '
      'and 100%', (tester) async {
    await tester.pumpWidget(_card(0));
    var (a, s) = _read(tester);
    expect(a, 0);
    expect(s, 1);
    await tester.pumpWidget(_card(1));
    await tester.pump(const Duration(milliseconds: 1100));
    (a, s) = _read(tester);
    expect(a, closeTo(56, 0.5));
    expect(s, closeTo(1.25, 0.01));
    await tester.pump(const Duration(milliseconds: 1100));
    (a, s) = _read(tester);
    expect(a, closeTo(125, 0.5));
    expect(s, closeTo(1, 0.01));
  });

  testWidgets('27 rotating backdrop: 4 presses 500ms apart — the angle never '
      'decreases and reaches 500°', (tester) async {
    await tester.pumpWidget(_card(0));
    var total = 0.0;
    var last = 0.0;
    var trigger = 0;
    Future<void> step() async {
      await tester.pump(const Duration(milliseconds: 16));
      final (a, _) = _read(tester);
      var d = a - last;
      if (d < -180) d += 360;
      if (d > 180) d -= 360;
      expect(d, greaterThanOrEqualTo(-1e-9), reason: 'never turns back');
      total += d;
      last = a;
    }

    for (var press = 0; press < 4; press++) {
      await tester.pumpWidget(_card(++trigger));
      for (var t = 0; t < 500; t += 16) {
        await step();
      }
    }
    for (var t = 0; t < 2400; t += 16) {
      await step();
    }
    expect(total, closeTo(500, 0.5));
    final (a, s) = _read(tester);
    expect(a, closeTo(140, 0.5), reason: 'folded to 500 − 360 at rest');
    expect(s, closeTo(1, 0.001));
  });

  testWidgets('27 rotating backdrop: the layer covers the card diagonal and '
      'is clipped to its corners', (tester) async {
    await tester.pumpWidget(_card(0));
    final card = tester.getSize(find.byType(FxRotatingBackdrop));
    final layer = tester.renderObject<RenderBox>(_layer).size;
    final diagonal = math.sqrt(
      card.width * card.width + card.height * card.height,
    );
    expect(layer.width, greaterThanOrEqualTo(diagonal - 0.01));
    expect(layer.height, greaterThanOrEqualTo(diagonal - 0.01));
    expect(
      find.descendant(
        of: find.byType(FxRotatingBackdrop),
        matching: find.byType(ClipRRect),
      ),
      findsOneWidget,
    );
    // The content does not turn.
    await tester.pumpWidget(_card(1));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(g3Transform(tester, find.text('30% off')).entry(1, 0), 0);
  });

  test('27 turnCurve: 0.448 at the midpoint, monotonic, 0 → 1', () {
    const c = FxRotatingBackdrop.turnCurve;
    expect(c.transform(0), 0);
    expect(c.transform(1), 1);
    expect(c.transform(0.5), closeTo(56 / 125, 0.002));
    var prev = 0.0;
    for (var i = 1; i <= 100; i++) {
      final v = c.transform(i / 100);
      expect(v, greaterThanOrEqualTo(prev));
      prev = v;
    }
  });

  testWidgets('27 rotating backdrop: reduced motion — no turn, no scale, a '
      '150ms color fade', (tester) async {
    await tester.pumpWidget(_card(0, reduce: true));
    await tester.pumpWidget(_card(1, reduce: true));
    await tester.pump(const Duration(milliseconds: 75));
    final (a, s) = _read(tester);
    expect(a, 0);
    expect(s, 1);
    expect(find.byType(ColoredBox), findsNWidgets(2), reason: 'cross-fading');
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byType(ColoredBox), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('27 rotating backdrop: leaving mid-turn disposes cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(_card(0));
    await tester.pumpWidget(_card(1));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });
}
