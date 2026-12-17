import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const Key _button = ValueKey('save');

Widget _host(Widget child, {bool reduce = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(
    textDirection: TextDirection.rtl,
    child: Center(child: child),
  ),
);

Widget _magnet({VoidCallback? onTap, double room = 60, bool touch = true}) =>
    FxMagneticButton(
      onTap: onTap,
      scaleOnHover: 1,
      ratio: const Offset(0.42, 0.44),
      maxOffset: const Size(62, 52),
      attractionPadding: EdgeInsets.all(room),
      followDuration: const Duration(milliseconds: 160),
      followCurve: FxCurves.glide,
      returnDuration: const Duration(milliseconds: 520),
      returnCurve: FxCurves.springBack,
      followTouch: touch,
      child: const SizedBox(key: _button, width: 120, height: 48),
    );

/// The button's displacement from its resting center.
Offset _offset(WidgetTester tester, Offset home) =>
    tester.getCenter(find.byKey(_button)) - home;

void main() {
  testWidgets('20 magnetic hover: a pointer at (+100, +50) pulls the button '
      'to (42, 22) within 160ms', (tester) async {
    await tester.pumpWidget(_host(_magnet()));
    final home = tester.getCenter(find.byKey(_button));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: home + const Offset(100, 50));
    addTearDown(mouse.removePointer);
    await tester.pump();
    await mouse.moveTo(home + const Offset(100, 50));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final halfway = _offset(tester, home);
    expect(halfway.dx, greaterThan(0));
    expect(halfway.dx, lessThan(42));
    await tester.pump(const Duration(milliseconds: 80)); // 160ms
    final off = _offset(tester, home);
    expect(off.dx, closeTo(42, 1));
    expect(off.dy, closeTo(22, 1));
  });

  testWidgets('20 magnetic hover: a far pointer is capped at (62, 52)', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1200, 1200);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(_magnet(room: 320)));
    final home = tester.getCenter(find.byKey(_button));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: home + const Offset(10, 10));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(home + const Offset(300, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final off = _offset(tester, home);
    expect(off.dx, closeTo(62, 0.01));
    expect(off.dy, closeTo(52, 0.01));
  });

  testWidgets('20 magnetic hover: leaving returns to center at 520ms after a '
      'small overshoot', (tester) async {
    await tester.pumpWidget(_host(_magnet()));
    final home = tester.getCenter(find.byKey(_button));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: home + const Offset(100, 50));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(home + const Offset(100, 60));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_offset(tester, home).dx, closeTo(42, 1));

    await mouse.moveTo(const Offset(1, 1)); // out of the attraction area
    await tester.pump();
    var overshoot = 0.0;
    for (var t = 0; t < 520; t += 10) {
      await tester.pump(const Duration(milliseconds: 10));
      final dx = _offset(tester, home).dx;
      if (dx < overshoot) overshoot = dx;
    }
    expect(overshoot, lessThan(-0.5), reason: 'springs slightly past center');
    expect(overshoot, greaterThan(-15));
    expect(_offset(tester, home).dx, closeTo(0, 0.01));
    expect(_offset(tester, home).dy, closeTo(0, 0.01));
  });

  testWidgets('20 magnetic hover: hovering never saves; a tap saves once, '
      'even while pulled aside', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(_magnet(onTap: () => taps++)));
    final home = tester.getCenter(find.byKey(_button));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: home + const Offset(80, 40));
    addTearDown(mouse.removePointer);
    for (var i = 0; i < 10; i++) {
      await mouse.moveBy(const Offset(-4, -2));
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(taps, 0);
    await tester.pump(const Duration(milliseconds: 200));
    final displaced = tester.getCenter(find.byKey(_button));
    expect((displaced - home).dx, greaterThan(10));
    // A click on the button where it is now counts.
    await tester.tapAt(displaced, kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(taps, 1);
    // A click in the attraction margin (not on the button) does not.
    await tester.tapAt(home + const Offset(-110, 0));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('20 magnetic hover: a finger pulls it and lifting returns it', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_magnet()));
    final home = tester.getCenter(find.byKey(_button));
    final finger = await tester.startGesture(home + const Offset(70, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_offset(tester, home).dx, closeTo(0.42 * 70, 1));
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 520));
    expect(_offset(tester, home).dx, closeTo(0, 0.01));
  });

  testWidgets('20 magnetic hover: reduced motion never moves; taps work', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(_host(_magnet(onTap: () => taps++), reduce: true));
    final home = tester.getCenter(find.byKey(_button));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: home + const Offset(100, 50));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(home + const Offset(90, 40));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_offset(tester, home), Offset.zero);
    await tester.tap(find.byKey(_button));
    expect(taps, 1);
  });

  testWidgets('20 magnetic hover: the default pull is unchanged', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const FxMagneticButton(
          scaleOnHover: 1,
          child: SizedBox(key: _button, width: 100, height: 40),
        ),
      ),
    );
    final home = tester.getCenter(find.byKey(_button));
    expect(tester.getSize(find.byType(FxMagneticButton)), const Size(100, 40));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: home + const Offset(25, 10));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(home + const Offset(25, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Half-way to the edge on x, half on y: (9, 9) at strength 18.
    final off = _offset(tester, home);
    expect(off.dx, closeTo(9, 0.5));
    expect(off.dy, closeTo(9, 0.5));
  });
}
