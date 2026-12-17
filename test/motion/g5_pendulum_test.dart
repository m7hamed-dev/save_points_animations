import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const double _length = 72;
const Key _card = Key('card');

Widget _host({
  bool reduceMotion = false,
  FxPendulumController? controller,
  VoidCallback? onRest,
  TextDirection direction = TextDirection.ltr,
}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Directionality(
      textDirection: direction,
      child: Center(
        child: FxPendulum(
          controller: controller,
          onRest: onRest,
          child: const SizedBox(key: _card, width: 160, height: 100),
        ),
      ),
    ),
  );
}

/// The outer translate: where the hole is relative to its rest position.
Offset _holeShift(WidgetTester tester) {
  final transform = tester
      .widget<Transform>(
        find
            .descendant(
              of: find.byType(FxPendulum),
              matching: find.byType(Transform),
            )
            .first,
      )
      .transform;
  final t = transform.getTranslation();
  return Offset(t.x, t.y);
}

/// The string angle θ, read back from the hole's position.
double _theta(WidgetTester tester) {
  final s = _holeShift(tester);
  return math.atan2(s.dx / _length, 1 + s.dy / _length);
}

double _stringLength(WidgetTester tester) {
  final s = _holeShift(tester);
  return Offset(s.dx, _length + s.dy).distance;
}

const double _deg = math.pi / 180;

/// Drags the card from rest so that it ends at 30°, with the finger moving
/// at [pxPerStep] px per 8 ms along x over the last 6 moves (0 = still), and
/// returns the gesture still held.
Future<TestGesture> _dragTo30(WidgetTester tester, double pxPerStep) async {
  // θ = 60° · tanh(u / 60°) = 30°  ⇒  u = 60° · atanh(0.5).
  const max = math.pi / 3;
  final u = max * 0.5 * math.log(3); // atanh(0.5) = ln(3) / 2
  final hole = Offset(math.sin(u), math.cos(u)) * _length;
  final shift = hole - const Offset(0, _length);
  var time = Duration.zero;
  final gesture = await tester.startGesture(
    tester.getCenter(find.byKey(_card)),
  );
  // With no onTap the pan is the only gesture: it follows from touch-down.
  final approach = Offset(6 * pxPerStep, 0);
  time += const Duration(milliseconds: 8);
  await gesture.moveBy(shift - approach, timeStamp: time);
  await tester.pump(const Duration(milliseconds: 100));
  time += const Duration(milliseconds: 100);
  for (var i = 0; i < 6; i++) {
    time += const Duration(milliseconds: 8);
    await gesture.moveBy(Offset(pxPerStep, 0), timeStamp: time);
  }
  if (pxPerStep == 0) {
    // Hold still before letting go: zero release velocity.
    await tester.pump(const Duration(milliseconds: 120));
  } else {
    await tester.pump(); // rebuild only; no time passes
  }
  return gesture;
}

/// Pumps [duration] in 4 ms frames and returns θ after each one.
Future<List<double>> _record(WidgetTester tester, Duration duration) async {
  final out = <double>[];
  const frame = Duration(milliseconds: 4);
  for (var t = Duration.zero; t < duration; t += frame) {
    await tester.pump(frame);
    out.add(_theta(tester));
  }
  return out;
}

void main() {
  testWidgets('41 pendulum: dragged to 30° and released still, it swings '
      'with a decaying amplitude and a period of about 0.91 s, then the '
      'ticker stops', (tester) async {
    var rests = 0;
    await tester.pumpWidget(_host(onRest: () => rests++));
    final gesture = await _dragTo30(tester, 0);
    expect(_theta(tester), closeTo(30 * _deg, 0.5 * _deg));
    await gesture.up();

    final thetas = await _record(tester, const Duration(seconds: 3));
    // Successive downward zero crossings → the period.
    final crossings = <double>[];
    for (var i = 1; i < thetas.length; i++) {
      if (thetas[i - 1] > 0 && thetas[i] <= 0) crossings.add(i * 4 / 1000);
    }
    expect(crossings.length, greaterThanOrEqualTo(3));
    final period = crossings[1] - crossings[0];
    expect(period, closeTo(0.91, 0.05));
    // The swing never grows past where it was let go, and it decays.
    final firstPeak = thetas.take(120).map((t) => t.abs()).reduce(math.max);
    final latePeak = thetas.skip(500).map((t) => t.abs()).reduce(math.max);
    expect(firstPeak, lessThanOrEqualTo(30 * _deg + 1e-6));
    expect(latePeak, lessThan(firstPeak * 0.5));

    // Comes to rest: θ is pinned to 0 and no frame is scheduled any more.
    for (var i = 0; i < 80 && tester.binding.hasScheduledFrame; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(_theta(tester), 0);
    expect(rests, 1);
  });

  testWidgets('41 pendulum: the same 30° released with speed swings wider '
      'than released still', (tester) async {
    Future<double> amplitude(double pxPerStep) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_host());
      final gesture = await _dragTo30(tester, pxPerStep);
      expect(_theta(tester), closeTo(30 * _deg, 0.5 * _deg));
      await gesture.up();
      final thetas = await _record(tester, const Duration(milliseconds: 500));
      return thetas.map((t) => t.abs()).reduce(math.max);
    }

    final still = await amplitude(0);
    final thrown = await amplitude(6);
    expect(thrown, greaterThan(still + 5 * _deg));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('41 pendulum: grabbing mid-swing keeps the angle in the same '
      'frame, and the string stays 72 px in every frame', (tester) async {
    final controller = FxPendulumController();
    await tester.pumpWidget(_host(controller: controller));
    controller.push(4);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_stringLength(tester), closeTo(_length, 1e-6));
    }
    final before = _theta(tester);
    expect(before.abs(), greaterThan(5 * _deg));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_card)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(_theta(tester), closeTo(before, 0.5 * _deg));
    // Still held a while later: it doesn't swing out of the hand.
    await tester.pump(const Duration(milliseconds: 200));
    expect(_theta(tester), closeTo(before, 0.5 * _deg));
    // Dragging continues from the held pose: no jump when the pan starts.
    await gesture.moveBy(const Offset(0, 1));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_theta(tester), closeTo(before, 0.5 * _deg));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(-6, 0));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_stringLength(tester), closeTo(_length, 1e-6));
    }
    expect(_theta(tester), lessThan(before));
    await gesture.up();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_stringLength(tester), closeTo(_length, 1e-6));
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('41 pendulum: a drag meets growing resistance and never passes '
      '60°', (tester) async {
    await tester.pumpWidget(_host());
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_card)),
    );
    final angles = <double>[];
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump(const Duration(milliseconds: 16));
      angles.add(_theta(tester));
    }
    expect(angles.last, lessThan(60 * _deg));
    // Equal finger steps gain less and less angle.
    final firstGain = angles[1] - angles[0];
    final lastGain = angles[11] - angles[10];
    expect(lastGain, lessThan(firstGain * 0.5));
    await gesture.up();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('41 pendulum: under reduced motion it follows the finger and '
      'goes straight back to rest on release', (tester) async {
    var rests = 0;
    await tester.pumpWidget(_host(reduceMotion: true, onRest: () => rests++));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_card)),
    );
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(_theta(tester), greaterThan(10 * _deg));
    await gesture.up();
    await tester.pump();
    expect(_theta(tester), 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(rests, 1);
    // A push does nothing either.
    final controller = FxPendulumController();
    await tester.pumpWidget(_host(reduceMotion: true, controller: controller));
    controller.push(5);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_theta(tester), 0);
  });

  testWidgets('41 pendulum: the arrow keys push a focused card', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    Focus.of(tester.element(find.byKey(_card))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await _record(tester, const Duration(milliseconds: 100));
    expect(_theta(tester), greaterThan(0));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('41 pendulum: no mirroring in RTL (physics)', (tester) async {
    final controller = FxPendulumController();
    await tester.pumpWidget(
      _host(controller: controller, direction: TextDirection.rtl),
    );
    controller.push(3);
    await _record(tester, const Duration(milliseconds: 100));
    expect(_holeShift(tester).dx, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('41 pendulum: leaving the screen mid-swing stops cleanly', (
    tester,
  ) async {
    final controller = FxPendulumController();
    await tester.pumpWidget(_host(controller: controller));
    controller.push(4);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
    controller.push(4); // detached: a no-op
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
