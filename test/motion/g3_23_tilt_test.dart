import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g3_probe.dart';

const _rad = 180 / math.pi;

Widget _card({
  bool followTouch = true,
  bool reduce = false,
  TextDirection direction = TextDirection.rtl,
}) => g3Host(
  reduceMotion: reduce,
  direction: direction,
  Center(
    child: FxTiltGlareCard(
      followTouch: followTouch,
      maxTiltXDegrees: 18.5,
      maxTiltYDegrees: 19.5,
      responseDuration: const Duration(milliseconds: 100),
      responseCurve: FxCurves.glide,
      returnDuration: const Duration(milliseconds: 560),
      returnCurve: FxCurves.springBack,
      child: const SizedBox(width: 300, height: 180),
    ),
  ),
);

/// (rx, ry) in degrees from the card's transform.
(double, double) _angles(WidgetTester tester) {
  final t = tester.widget<Transform>(
    find.descendant(
      of: find.byType(FxTiltGlareCard),
      matching: find.byType(Transform),
    ),
  );
  final m = t.transform;
  final ry = math.atan2(m.entry(0, 2), m.entry(0, 0)) * _rad;
  final rx = math.atan2(m.entry(2, 1), m.entry(1, 1)) * _rad;
  return (rx, ry);
}

Alignment _glare(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(FxTiltGlareCard),
      matching: find.byType(CustomPaint),
    ),
  );
  return (paint.painter! as dynamic).align as Alignment;
}

void main() {
  final card = find.byType(FxTiltGlareCard);

  testWidgets('23 tilt: touching the center gives (0°, 0°)', (tester) async {
    await tester.pumpWidget(_card());
    final g = await tester.startGesture(tester.getCenter(card));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final (rx, ry) = _angles(tester);
    expect(rx, closeTo(0, 0.5));
    expect(ry, closeTo(0, 0.5));
    await g.up();
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('23 tilt: the top-right corner reaches |rx| 18.5° and |ry| '
      '19.5° after ≈100ms, glare under the finger', (tester) async {
    await tester.pumpWidget(_card());
    final g = await tester.startGesture(
      tester.getTopRight(card) + const Offset(-0.5, 0.5),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final (rxMid, _) = _angles(tester);
    expect(rxMid.abs(), lessThan(18.5), reason: 'still catching up');
    await tester.pump(const Duration(milliseconds: 50));
    final (rx, ry) = _angles(tester);
    expect(rx.abs(), closeTo(18.5, 0.5));
    expect(ry.abs(), closeTo(19.5, 0.5));
    final glare = _glare(tester);
    expect(glare.x, closeTo(1, 0.02));
    expect(glare.y, closeTo(-1, 0.02));
    await g.up();
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('23 tilt: the four corners flip the signs, the card never '
      'flips over', (tester) async {
    await tester.pumpWidget(_card());
    final corners = <Offset>[
      tester.getTopLeft(card) + const Offset(1, 1),
      tester.getTopRight(card) + const Offset(-1, 1),
      tester.getBottomLeft(card) + const Offset(1, -1),
      tester.getBottomRight(card) + const Offset(-1, -1),
    ];
    final signs = <(int, int)>[];
    for (final c in corners) {
      final g = await tester.startGesture(c);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final (rx, ry) = _angles(tester);
      expect(rx.abs(), lessThanOrEqualTo(18.6));
      expect(ry.abs(), lessThanOrEqualTo(19.6));
      signs.add((rx.sign.toInt(), ry.sign.toInt()));
      await g.up();
      await tester.pump(const Duration(milliseconds: 600));
    }
    expect(signs.toSet().length, 4, reason: 'each corner has its own signs');
    expect(signs[0].$1, signs[1].$1, reason: 'top corners share rx');
    expect(signs[0].$2, isNot(signs[1].$2), reason: 'left/right flip ry');
  });

  testWidgets('23 tilt: lifting returns to 0° at 560ms after a small '
      'overshoot', (tester) async {
    await tester.pumpWidget(_card());
    final g = await tester.startGesture(
      tester.getTopRight(card) + const Offset(-1, 1),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final (rx0, _) = _angles(tester);
    await g.up();
    await tester.pump();
    var overshoot = false;
    for (var t = 0; t < 560; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      final (rx, _) = _angles(tester);
      if (rx.sign != rx0.sign && rx.abs() > 0.05) overshoot = true;
    }
    await tester.pump(const Duration(milliseconds: 4));
    final (rx, ry) = _angles(tester);
    expect(overshoot, isTrue, reason: 'springBack overshoots past flat');
    expect(rx, closeTo(0, 0.5));
    expect(ry, closeTo(0, 0.5));
  });

  testWidgets('23 tilt: touching again mid-return resumes from the current '
      'angles', (tester) async {
    await tester.pumpWidget(_card());
    final corner = tester.getTopRight(card) + const Offset(-1, 1);
    var g = await tester.startGesture(corner);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final (before, _) = _angles(tester);
    g = await tester.startGesture(corner);
    // The first frame of the new tracking (0ms elapsed) shows the angle the
    // return had reached.
    await tester.pump();
    final (after, _) = _angles(tester);
    expect((after - before).abs(), lessThan(0.5), reason: 'no jump');
    await tester.pump(const Duration(milliseconds: 100));
    final (tracked, _) = _angles(tester);
    expect(tracked.abs(), closeTo(18.5, 0.5));
    await g.up();
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('23 tilt: follows the real touch point in LTR too (no mirror)', (
    tester,
  ) async {
    Future<double> ryAtRight(TextDirection d) async {
      await tester.pumpWidget(_card(direction: d));
      final g = await tester.startGesture(
        Offset(tester.getTopRight(card).dx - 1, tester.getCenter(card).dy),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final (_, ry) = _angles(tester);
      await g.up();
      await tester.pump(const Duration(milliseconds: 600));
      return ry;
    }

    final rtl = await ryAtRight(TextDirection.rtl);
    final ltr = await ryAtRight(TextDirection.ltr);
    expect(rtl, closeTo(ltr, 0.01));
    expect(rtl.abs(), greaterThan(19));
  });

  testWidgets('23 tilt: reduced motion keeps the card flat', (tester) async {
    await tester.pumpWidget(_card(reduce: true));
    final g = await tester.startGesture(
      tester.getTopRight(card) + const Offset(-1, 1),
    );
    await tester.pump(const Duration(milliseconds: 200));
    final (rx, ry) = _angles(tester);
    expect(rx, 0);
    expect(ry, 0);
    await g.up();
  });

  testWidgets('23 tilt: defaults unchanged — touch does not tilt without '
      'followTouch, maxTilt stays 0.18 rad on hover', (tester) async {
    await tester.pumpWidget(
      g3Host(
        const Center(
          child: FxTiltGlareCard(child: SizedBox(width: 300, height: 180)),
        ),
      ),
    );
    final g = await tester.startGesture(
      tester.getTopRight(card) + const Offset(-1, 1),
    );
    await tester.pump(const Duration(milliseconds: 200));
    var (rx, ry) = _angles(tester);
    expect(rx, 0);
    expect(ry, 0);
    await g.up();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getTopRight(card) + const Offset(-1, 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    (rx, ry) = _angles(tester);
    expect(ry.abs(), closeTo(0.18 * _rad, 0.3));
    expect(rx.abs(), closeTo(0.18 * _rad, 0.3));
  });

  testWidgets('23 tilt: a pointer that ends after the card left the tree '
      'does not throw', (tester) async {
    await tester.pumpWidget(_card());
    final g = await tester.startGesture(tester.getCenter(card));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await g.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
