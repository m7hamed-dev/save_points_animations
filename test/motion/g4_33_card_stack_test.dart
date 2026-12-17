import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g4_support.dart';

const double _deg = math.pi / 180;

class _Log {
  final List<(int, bool)> swipes = [];
}

Future<_Log> _pump(
  WidgetTester tester, {
  FxSwipeCardsController? controller,
  bool reduce = false,
}) async {
  final log = _Log();
  await tester.pumpWidget(
    g4Host(
      SizedBox(
        width: 300,
        height: 200,
        child: FxSwipeCards(
          controller: controller,
          onSwiped: (i, r) => log.swipes.add((i, r)),
          threshold: 0.24,
          flingVelocity: 550,
          flingMinDistance: 25,
          maxRotation: 22 * _deg,
          loop: true,
          visibleCards: 3,
          stackLift: 16,
          stackScaleStep: 0.057,
          stackTilt: 4 * _deg,
          throwDuration: const Duration(milliseconds: 365),
          returnDuration: const Duration(milliseconds: 390),
          promoteDuration: const Duration(milliseconds: 460),
          throwCurve: FxCurves.glide,
          returnCurve: FxCurves.springBack,
          cards: [
            for (var i = 1; i <= 3; i++)
              SizedBox(width: 300, height: 200, child: g4Box('Offer $i')),
          ],
        ),
      ),
      reduce: reduce,
    ),
  );
  return log;
}

/// The keys of the cards in the deck, back to front.
List<int> _order(WidgetTester tester) {
  final stack = tester.widget<Stack>(
    find
        .descendant(of: find.byType(FxSwipeCards), matching: find.byType(Stack))
        .first,
  );
  return [for (final c in stack.children) (c.key! as ValueKey<int>).value];
}

/// The total rotation, in degrees, of the card showing [label].
double _rotation(WidgetTester tester, String label) {
  var angle = 0.0;
  for (final t in tester.widgetList<Transform>(
    find.ancestor(of: find.text(label), matching: find.byType(Transform)),
  )) {
    angle += math.atan2(t.transform.entry(1, 0), t.transform.entry(0, 0));
  }
  return angle / _deg;
}

/// A horizontal flick of [dx] pixels at a steady [speed] (px/s), with event
/// timestamps so the velocity tracker sees exactly that speed.
Future<void> _flick(WidgetTester tester, double dx, double speed) async {
  const steps = 10;
  final stepMicros = (dx.abs() / speed * 1e6 / steps).round();
  final g = await tester.startGesture(
    tester.getCenter(find.byType(FxSwipeCards)),
  );
  for (var i = 1; i <= steps; i++) {
    await g.moveBy(
      Offset(dx / steps, 0),
      timeStamp: Duration(microseconds: stepMicros * i),
    );
  }
  await g.up(timeStamp: Duration(microseconds: stepMicros * steps));
}

void main() {
  testWidgets('33 card stack: depth layout — +16px lift, −5.7% scale and '
      'alternating 4° tilt per back layer', (tester) async {
    await _pump(tester);
    expect(_order(tester), [2, 1, 0]);
    final front = tester.getRect(find.text('Offer 1'));
    final second = tester.getRect(find.text('Offer 2'));
    final third = tester.getRect(find.text('Offer 3'));
    expect(second.center.dy, lessThan(front.center.dy));
    expect(third.center.dy, lessThan(second.center.dy));
    expect(_rotation(tester, 'Offer 1'), closeTo(0, 1e-6));
    expect(_rotation(tester, 'Offer 2'), closeTo(4, 1e-6));
    expect(_rotation(tester, 'Offer 3'), closeTo(-4, 1e-6));
  });

  testWidgets('33 card stack: three 30% throws R, L, R loop back to offer 1 '
      'in the order 1, 2, 3', (tester) async {
    final log = await _pump(tester);
    for (final dx in [90.0, -90.0, 90.0]) {
      await tester.drag(find.byType(FxSwipeCards), Offset(dx, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
    }
    expect(log.swipes, [(0, true), (1, false), (2, true)]);
    expect(_order(tester), [2, 1, 0]);
  });

  testWidgets('33 card stack: 40px at 600px/s throws; at 400px/s it returns '
      'in 390ms', (tester) async {
    final log = await _pump(tester);
    await _flick(tester, 40, 400);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 389));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
    expect(log.swipes, isEmpty);
    expect(_rotation(tester, 'Offer 1'), closeTo(0, 1e-6));

    await _flick(tester, 40, 600);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 364));
    expect(log.swipes, isEmpty);
    await tester.pump(const Duration(milliseconds: 2));
    expect(log.swipes, [(0, true)]);
  });

  testWidgets('33 card stack: the tilt never exceeds 22°', (tester) async {
    await _pump(tester);
    final g = await tester.startGesture(
      tester.getCenter(find.byType(FxSwipeCards)),
    );
    await g.moveBy(const Offset(100, 0));
    await tester.pump();
    final at100 = _rotation(tester, 'Offer 1');
    expect(at100, closeTo(100 / 300 * 22, 0.01));
    await g.moveBy(const Offset(400, 0));
    await tester.pump();
    expect(_rotation(tester, 'Offer 1'), closeTo(22, 1e-6));
    await g.moveBy(const Offset(-1000, 0));
    await tester.pump();
    expect(_rotation(tester, 'Offer 1'), closeTo(-22, 1e-6));
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('33 card stack: touching a back card does nothing', (
    tester,
  ) async {
    final log = await _pump(tester);
    final front = tester.getRect(find.byType(FxSwipeCards));
    // The second card peeks above the front one.
    final peek = Offset(front.center.dx, front.top - 8);
    final before = tester.getCenter(find.text('Offer 2'));
    await tester.dragFrom(peek, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Offer 2')), before);
    expect(log.swipes, isEmpty);
  });

  testWidgets('33 card stack: a drag during a throw moves the new front card', (
    tester,
  ) async {
    final log = await _pump(tester);
    await tester.drag(find.byType(FxSwipeCards), const Offset(120, 0));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.drag(find.byType(FxSwipeCards), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(log.swipes, [(0, true), (1, false)]);
    expect(_order(tester), [1, 0, 2]);
  });

  testWidgets('33 card stack: the controller throws for keyboard buttons', (
    tester,
  ) async {
    final deck = FxSwipeCardsController();
    final log = await _pump(tester, controller: deck);
    deck.swipe(toRight: false);
    await tester.pumpAndSettle();
    deck.swipe(toRight: true);
    await tester.pumpAndSettle();
    expect(log.swipes, [(0, false), (1, true)]);
  });

  testWidgets('33 card stack: reduced motion drops tilt and rotation; a throw '
      'fades', (tester) async {
    final log = await _pump(tester, reduce: true);
    expect(_rotation(tester, 'Offer 2'), closeTo(0, 1e-6));
    final g = await tester.startGesture(
      tester.getCenter(find.byType(FxSwipeCards)),
    );
    await g.moveBy(const Offset(120, 0));
    await tester.pump();
    expect(_rotation(tester, 'Offer 1'), closeTo(0, 1e-6));
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 151));
    expect(log.swipes, [(0, true)]);
  });

  testWidgets('33 card stack: only the front card is in the semantics tree', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    expect(find.semantics.byLabel('Offer 1'), findsOneWidget);
    expect(find.semantics.byLabel('Offer 2'), findsNothing);
    expect(find.semantics.byLabel('Offer 3'), findsNothing);
    handle.dispose();
  });

  testWidgets('33 card stack: leaving mid-throw is clean', (tester) async {
    final log = await _pump(tester);
    await tester.drag(find.byType(FxSwipeCards), const Offset(120, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(log.swipes, isEmpty);
  });
}
