import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

final List<FxSwipeRevealController> _controllers = [
  for (var i = 0; i < 20; i++) FxSwipeRevealController(),
];
final List<FocusNode> _deleteNodes = [
  for (var i = 0; i < 20; i++) FocusNode(debugLabel: 'delete $i'),
];
final List<bool> _changes = [];

Widget _list({TextDirection dir = TextDirection.rtl, bool reduce = false}) =>
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduce),
      child: Directionality(
        textDirection: dir,
        child: ListView(
          children: [
            for (var i = 0; i < 20; i++)
              FxSwipeReveal(
                key: ValueKey(i),
                controller: _controllers[i],
                onOpenChanged: i == 0 ? _changes.add : null,
                actions: Focus(
                  focusNode: _deleteNodes[i],
                  child: SizedBox.expand(key: ValueKey('delete $i')),
                ),
                child: SizedBox(
                  key: ValueKey('row $i'),
                  height: 72,
                  child: const ColoredBox(color: Color(0xFFFFFFFF)),
                ),
              ),
          ],
        ),
      ),
    );

Finder _row(int i) => find.byKey(ValueKey('row $i'));

/// How far row [i] is pushed aside, in logical pixels (signed, physical).
double _dx(WidgetTester tester, int i) => tester
    .widget<Transform>(
      find
          .descendant(
            of: find.byKey(ValueKey(i)),
            matching: find.byType(Transform),
          )
          .first,
    )
    .transform
    .getTranslation()
    .x;

void main() {
  setUp(() {
    for (final c in _controllers) {
      c.close();
    }
    _changes.clear();
  });

  testWidgets('19 swipe reveal: a drag 10° off vertical scrolls the list and '
      'moves no row', (tester) async {
    await tester.pumpWidget(_list());
    final start = tester.getCenter(_row(1));
    final g = await tester.startGesture(start);
    const angle = 10 * math.pi / 180;
    for (var i = 0; i < 20; i++) {
      await g.moveBy(Offset(-math.sin(angle) * 10, -math.cos(angle) * 10));
      await tester.pump(const Duration(milliseconds: 16));
      for (var r = 0; r < 4; r++) {
        if (find.byKey(ValueKey(r)).evaluate().isNotEmpty) {
          expect(_dx(tester, r), 0);
        }
      }
    }
    await tester.pump(const Duration(milliseconds: 200)); // no fling
    await g.up();
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
      greaterThan(150),
    );
    expect(_controllers.any((c) => c.isOpen), isFalse);
  });

  testWidgets('19 swipe reveal: a 150px drag left in RTL stops at 90px and '
      'settles open at 80px within 360ms', (tester) async {
    await tester.pumpWidget(_list());
    final g = await tester.startGesture(tester.getCenter(_row(0)));
    var furthest = 0.0;
    for (var i = 0; i < 15; i++) {
      await g.moveBy(const Offset(-10, 0));
      await tester.pump(const Duration(milliseconds: 16));
      furthest = math.max(furthest, -_dx(tester, 0));
      // Ignored within the 12px slop, then follows the finger exactly
      // until the cap.
      expect(-_dx(tester, 0), i == 0 ? 0 : math.min(10.0 * (i + 1), 90));
    }
    expect(furthest, 90);
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 360));
    expect(_dx(tester, 0), closeTo(-80, 0.01));
    expect(_controllers[0].isOpen, isTrue);
    expect(_changes, [true]);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_dx(tester, 0), closeTo(-80, 0.01));
  });

  testWidgets('19 swipe reveal: a short slow drag springs back closed', (
    tester,
  ) async {
    await tester.pumpWidget(_list());
    final g = await tester.startGesture(tester.getCenter(_row(0)));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(-5, 0));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(-_dx(tester, 0), 30);
    await tester.pump(const Duration(milliseconds: 200)); // stop moving
    await g.up();
    await tester.pumpAndSettle();
    expect(_dx(tester, 0), 0);
    expect(_controllers[0].isOpen, isFalse);
  });

  testWidgets('19 swipe reveal: a quick flick opens even when short', (
    tester,
  ) async {
    await tester.pumpWidget(_list());
    final g = await tester.startGesture(tester.getCenter(_row(0)));
    // Pointer events carry their own clock: 6px every 8ms is 750px/s.
    for (var i = 1; i <= 5; i++) {
      await g.moveBy(
        const Offset(-6, 0),
        timeStamp: Duration(milliseconds: 8 * i),
      );
      await tester.pump(const Duration(milliseconds: 8));
    }
    expect(-_dx(tester, 0), lessThan(40));
    await g.up(timeStamp: const Duration(milliseconds: 41));
    await tester.pumpAndSettle();
    expect(_dx(tester, 0), closeTo(-80, 0.01));
  });

  testWidgets('19 swipe reveal: dragging back closes it', (tester) async {
    await tester.pumpWidget(_list());
    _controllers[0].open();
    await tester.pumpAndSettle();
    expect(_dx(tester, 0), closeTo(-80, 0.01));
    await tester.drag(_row(0), const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(_dx(tester, 0), 0);
    expect(_changes, [true, false]);
  });

  testWidgets('19 swipe reveal: in LTR the row slides right and the action '
      'sits on the left', (tester) async {
    await tester.pumpWidget(_list(dir: TextDirection.ltr));
    await tester.drag(_row(0), const Offset(150, 0));
    await tester.pumpAndSettle();
    expect(_dx(tester, 0), closeTo(80, 0.01));
    final action = tester.getRect(find.byKey(const ValueKey('delete 0')));
    expect(action.left, 0);
    expect(action.width, 80);
  });

  testWidgets('19 swipe reveal: the action takes focus only while open, and '
      'Escape closes', (tester) async {
    await tester.pumpWidget(_list());
    _deleteNodes[0].requestFocus();
    await tester.pump();
    expect(_deleteNodes[0].hasFocus, isFalse);

    _controllers[0].open();
    await tester.pumpAndSettle();
    _deleteNodes[0].requestFocus();
    await tester.pump();
    expect(_deleteNodes[0].hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_controllers[0].isOpen, isFalse);
    expect(_dx(tester, 0), 0);
    expect(_deleteNodes[0].hasFocus, isFalse);
  });

  testWidgets('19 swipe reveal: reduced motion follows the finger but '
      'settles at once', (tester) async {
    await tester.pumpWidget(_list(reduce: true));
    final g = await tester.startGesture(tester.getCenter(_row(0)));
    await g.moveBy(const Offset(-20, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await g.moveBy(const Offset(-40, 0));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_dx(tester, 0), -60);
    await g.up();
    await tester.pump();
    expect(_dx(tester, 0), -80);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('19 swipe reveal: leaving mid-settle is clean', (tester) async {
    await tester.pumpWidget(_list());
    _controllers[0].open();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  test('19 swipe reveal: the controller reports open / close once each', () {
    final c = FxSwipeRevealController(isOpen: true);
    var calls = 0;
    c.addListener(() => calls++);
    c.open();
    expect(calls, 0);
    c.toggle();
    expect(c.isOpen, isFalse);
    c.close();
    expect(calls, 1);
    c.dispose();
  });
}
