import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g1_support.dart';

const _box = Key('gift');

void main() {
  late int points;

  setUp(() => points = 0);

  Future<Rect> pumpPress(
    WidgetTester tester, {
    bool reduce = false,
    bool app = false,
  }) async {
    await tester.pumpWidget(
      g1Host(
        Center(
          child: FxSpringPress(
            onPressed: () => points += 5,
            child: const SizedBox(
              key: _box,
              width: 100,
              height: 50,
              child: ColoredBox(color: Color(0xFF6A5AE0)),
            ),
          ),
        ),
        reduceMotion: reduce,
        app: app,
      ),
    );
    return tester.getRect(find.byKey(_box));
  }

  // (scale, offset) of the child relative to its rest rect.
  (double, double) pose(WidgetTester tester, Rect rest) {
    final r = tester.getRect(find.byKey(_box));
    return (r.width / rest.width, r.center.dy - rest.center.dy);
  }

  testWidgets('03 spring press: holding keeps +7px and 0.90 for 1000ms', (
    tester,
  ) async {
    final rest = await pumpPress(tester);
    final gesture = await tester.startGesture(rest.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await pumpFrames(
      tester,
      const Duration(milliseconds: 1000),
      step: const Duration(milliseconds: 100),
      each: (_) {
        final (scale, offset) = pose(tester, rest);
        expect(scale, moreOrLessEquals(0.90, epsilon: 0.01));
        expect(offset, moreOrLessEquals(7, epsilon: 1));
      },
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('03 spring press: release bounces 1.085 → 0.974 → 1.018 and '
      'rests at 1.00 / 0px at 590ms, adding 5 points once', (tester) async {
    final rest = await pumpPress(tester);
    final gesture = await tester.startGesture(rest.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pump();
    expect(points, 5);

    await tester.pump(const Duration(milliseconds: 177));
    var (scale, offset) = pose(tester, rest);
    expect(scale, moreOrLessEquals(1.085, epsilon: 0.01));
    expect(offset, moreOrLessEquals(-7, epsilon: 1));
    await tester.pump(const Duration(milliseconds: 148)); // 325ms
    (scale, offset) = pose(tester, rest);
    expect(scale, moreOrLessEquals(0.974, epsilon: 0.01));
    expect(offset, moreOrLessEquals(0, epsilon: 1));
    await tester.pump(const Duration(milliseconds: 135)); // 460ms
    (scale, _) = pose(tester, rest);
    expect(scale, moreOrLessEquals(1.018, epsilon: 0.01));
    await tester.pump(const Duration(milliseconds: 130)); // 590ms
    (scale, offset) = pose(tester, rest);
    expect(scale, moreOrLessEquals(1, epsilon: 0.001));
    expect(offset, moreOrLessEquals(0, epsilon: 0.01));
    await tester.pumpAndSettle();
    expect(points, 5);
  });

  testWidgets('03 spring press: sliding out of the button and lifting '
      'cancels: back to 1.0 / 0px, no points', (tester) async {
    final rest = await pumpPress(tester);
    final gesture = await tester.startGesture(rest.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await gesture.moveBy(const Offset(0, 120));
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
    final (midScale, _) = pose(tester, rest);
    expect(midScale, inExclusiveRange(0.9, 1.0));
    expect(midScale, lessThanOrEqualTo(1.0));
    await tester.pump(const Duration(milliseconds: 120));
    final (scale, offset) = pose(tester, rest);
    expect(scale, moreOrLessEquals(1, epsilon: 0.001));
    expect(offset, moreOrLessEquals(0, epsilon: 0.01));
    expect(points, 0);
  });

  testWidgets('03 spring press: a new press mid-bounce starts from the '
      'current pose; quick taps each add 5 once', (tester) async {
    final rest = await pumpPress(tester);
    await tester.tapAt(rest.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final (before, _) = pose(tester, rest);
    final gesture = await tester.startGesture(rest.center);
    await tester.pump();
    final (after, _) = pose(tester, rest);
    expect(after, moreOrLessEquals(before, epsilon: 0.01));
    await gesture.up();
    await tester.tapAt(rest.center);
    await tester.pumpAndSettle();
    expect(points, 15);
  });

  testWidgets('03 spring press: Space down holds, Space up confirms', (
    tester,
  ) async {
    final rest = await pumpPress(tester, app: true);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final (scale, _) = pose(tester, rest);
    expect(scale, moreOrLessEquals(0.90, epsilon: 0.01));
    expect(points, 0);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(points, 5);
    await tester.pumpAndSettle();
  });

  testWidgets('03 spring press: reduced motion presses and returns at once, '
      'points unchanged', (tester) async {
    final rest = await pumpPress(tester, reduce: true);
    final gesture = await tester.startGesture(rest.center);
    await tester.pump();
    var (scale, _) = pose(tester, rest);
    expect(scale, moreOrLessEquals(0.90, epsilon: 0.001));
    await gesture.up();
    await tester.pump();
    (scale, _) = pose(tester, rest);
    expect(scale, 1);
    expect(points, 5);
  });

  testWidgets('03 spring press: leaving mid-bounce is clean', (tester) async {
    final rest = await pumpPress(tester);
    await tester.tapAt(rest.center);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
