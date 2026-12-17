import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g4_support.dart';

const String _back = 'No. 0042';

Future<FxFlipCardController> _pump(
  WidgetTester tester, {
  bool reduce = false,
  TextDirection dir = TextDirection.ltr,
}) async {
  final controller = FxFlipCardController();
  await tester.pumpWidget(
    g4Host(
      FxFlipCard(
        controller: controller,
        draggable: true,
        curve: FxCurves.glide,
        durationFor: (degrees) =>
            Duration(milliseconds: (310 + 2 * degrees).round()),
        front: SizedBox(width: 300, height: 180, child: g4Box('Front')),
        back: SizedBox(
          width: 300,
          height: 180,
          child: g4Box(_back, color: const Color(0xFF111111)),
        ),
      ),
      reduce: reduce,
      dir: dir,
    ),
  );
  return controller;
}

/// The card's angle in degrees.
double _angle(WidgetTester tester) {
  final t = tester
      .widgetList<Transform>(
        find.descendant(
          of: find.byType(FxFlipCard),
          matching: find.byType(Transform),
        ),
      )
      .first;
  final m = t.transform;
  return math.atan2(m.entry(0, 2), m.entry(0, 0)) * 180 / math.pi;
}

Future<TestGesture> _drag(WidgetTester tester, double dx) async {
  final g = await tester.startGesture(
    tester.getCenter(find.byType(FxFlipCard)),
  );
  for (var i = 0; i < 6; i++) {
    await g.moveBy(Offset(dx / 6, 0));
    await tester.pump();
  }
  return g;
}

void main() {
  testWidgets('38 card flip: a tap turns to 180° in 670ms, one face at a '
      'time, front up to 90°, back after', (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(FxFlipCard));
    await tester.pump();
    var sawFront = false;
    var sawBack = false;
    // 95 steps of 7ms: 665ms.
    for (var step = 0; step < 95; step++) {
      await tester.pump(const Duration(milliseconds: 7));
      final angle = _angle(tester).abs();
      final front = find.text('Front').evaluate().length;
      final back = find.text(_back).evaluate().length;
      expect(front + back, 1, reason: 'exactly one face at $angle°');
      if (angle < 90) {
        expect(front, 1, reason: 'front at $angle°');
        sawFront = true;
      } else {
        expect(back, 1, reason: 'back at $angle°');
        sawBack = true;
      }
    }
    expect(sawFront && sawBack, isTrue);
    await tester.pump(const Duration(milliseconds: 4));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
    expect(_angle(tester).abs(), closeTo(180, 0.01));
    // The back reads the right way round: its net transform is not mirrored.
    final m = tester
        .renderObject<RenderBox>(find.text(_back))
        .getTransformTo(null);
    expect(m.entry(0, 0), greaterThan(0));
  });

  testWidgets('38 card flip: a 20% drag falls back in 382ms', (tester) async {
    await _pump(tester);
    final g = await _drag(tester, 60);
    expect(_angle(tester), closeTo(36, 0.01));
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 381));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
    expect(_angle(tester), closeTo(0, 0.01));
    expect(find.text('Front'), findsOneWidget);
  });

  testWidgets('38 card flip: a 30% drag completes to 180° in 562ms', (
    tester,
  ) async {
    await _pump(tester);
    final g = await _drag(tester, 90);
    expect(_angle(tester), closeTo(54, 0.01));
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 561));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
    expect(_angle(tester).abs(), closeTo(180, 0.01));
    expect(find.text(_back), findsOneWidget);
  });

  testWidgets('38 card flip: the angle follows the finger both ways', (
    tester,
  ) async {
    await _pump(tester);
    final g = await _drag(tester, 150);
    expect(_angle(tester), closeTo(90, 0.01));
    expect(find.text(_back), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(-25, 0));
      await tester.pump();
    }
    expect(_angle(tester), closeTo(0, 0.01));
    expect(find.text('Front'), findsOneWidget);
    // A drag the other way turns the other way.
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(-10, 0));
      await tester.pump();
    }
    expect(_angle(tester), closeTo(-36, 0.01));
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('38 card flip: a tap mid-turn turns back from the current '
      'angle', (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(FxFlipCard));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final mid = _angle(tester);
    expect(mid, inExclusiveRange(30, 170));
    await tester.tap(find.byType(FxFlipCard));
    await tester.pump();
    expect(_angle(tester), closeTo(mid, 0.5));
    final back = Duration(milliseconds: (310 + 2 * mid).round());
    await tester.pump();
    await tester.pump(back - const Duration(milliseconds: 2));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 4));
    expect(tester.hasRunningAnimations, isFalse);
    expect(_angle(tester), closeTo(0, 0.01));
  });

  testWidgets('38 card flip: under reduced motion the face swaps with a fade, '
      'without turning', (tester) async {
    await _pump(tester, reduce: true);
    await tester.tap(find.byType(FxFlipCard));
    await tester.pump();
    expect(find.text(_back), findsOneWidget);
    final fade = tester.widget<Opacity>(
      find.ancestor(of: find.text(_back), matching: find.byType(Opacity)).last,
    );
    expect(fade.opacity, lessThan(0.1));
    await tester.pump(const Duration(milliseconds: 151));
    expect(tester.hasRunningAnimations, isFalse);

    // A drag does not turn the card; past the threshold it swaps on release.
    final g = await _drag(tester, -90);
    expect(_angle(tester).abs(), closeTo(180, 0.01));
    await g.up();
    await tester.pump();
    expect(find.text('Front'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('38 card flip: one face in the semantics tree at a time', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final controller = await _pump(tester);
    expect(find.semantics.byLabel('Front'), findsOneWidget);
    expect(find.semantics.byLabel(_back), findsNothing);
    controller.flip();
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('Front'), findsNothing);
    expect(find.semantics.byLabel(_back), findsOneWidget);
    handle.dispose();
  });

  testWidgets('38 card flip: leaving mid-turn is clean', (tester) async {
    await _pump(tester, dir: TextDirection.rtl);
    await tester.tap(find.byType(FxFlipCard));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
