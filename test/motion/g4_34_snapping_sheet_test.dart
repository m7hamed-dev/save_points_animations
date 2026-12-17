import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

import 'g4_support.dart';

const double _height = 306;

class _State {
  int paid = 0;
  final List<int> snaps = [];
}

Future<_State> _pump(
  WidgetTester tester, {
  FxSnapSheetController? controller,
  bool reduce = false,
}) async {
  final state = _State();
  await tester.pumpWidget(
    g4Host(
      SizedBox(
        width: 390,
        height: 600,
        child: FxSnapSheet(
          controller: controller,
          onSnapChanged: state.snaps.add,
          snapLabels: const ['collapsed', 'partial', 'expanded'],
          body: Column(
            children: [
              const SizedBox(height: 40),
              GestureDetector(
                onTap: () => state.paid++,
                child: const SizedBox(
                  width: 200,
                  height: 60,
                  child: Center(child: Text('Pay')),
                ),
              ),
            ],
          ),
          child: const Align(
            alignment: Alignment.topCenter,
            child: Text('Sheet body'),
          ),
        ),
      ),
      reduce: reduce,
    ),
  );
  return state;
}

Rect _area(WidgetTester tester) => tester.getRect(find.byType(FxSnapSheet));

/// How far below fully open the sheet sits.
double _offset(WidgetTester tester) =>
    tester.getTopLeft(find.text('Sheet body')).dy -
    (_area(tester).bottom - _height + 29);

Offset _handle(WidgetTester tester) => Offset(
  _area(tester).center.dx,
  _area(tester).bottom - _height + _offset(tester) + 14,
);

/// A vertical flick of [dy] pixels at a steady [speed] (px/s).
Future<void> _flick(
  WidgetTester tester,
  Offset from,
  double dy,
  double speed,
) async {
  const steps = 10;
  final stepMicros = (dy.abs() / speed * 1e6 / steps).round();
  final g = await tester.startGesture(from);
  for (var i = 1; i <= steps; i++) {
    await g.moveBy(
      Offset(0, dy / steps),
      timeStamp: Duration(microseconds: stepMicros * i),
    );
  }
  await g.up(timeStamp: Duration(microseconds: stepMicros * steps));
}

void main() {
  testWidgets('34 snapping sheet: three handle taps pass 138, 0 and 227, '
      'each settling in 390ms', (tester) async {
    final state = await _pump(tester);
    expect(_offset(tester), closeTo(227, 0.01));
    for (final target in [138.0, 0.0, 227.0]) {
      await tester.tapAt(_handle(tester));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 389));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 2));
      expect(tester.hasRunningAnimations, isFalse);
      expect(_offset(tester), closeTo(target, 0.01));
    }
    expect(state.snaps, [1, 2, 0]);
  });

  testWidgets('34 snapping sheet: a slow drag from 227 to 150 settles at 138', (
    tester,
  ) async {
    await _pump(tester);
    await tester.timedDragFrom(
      _handle(tester),
      const Offset(0, -77),
      const Duration(seconds: 2),
    );
    await tester.pumpAndSettle();
    expect(_offset(tester), closeTo(138, 0.01));
  });

  testWidgets('34 snapping sheet: a 27px flick up at 1200px/s passes 138 and '
      'opens fully', (tester) async {
    await _pump(tester);
    await _flick(tester, _handle(tester), -27, 1200);
    await tester.pumpAndSettle();
    expect(_offset(tester), closeTo(0, 0.01));
  });

  testWidgets(
    '34 snapping sheet: a 700px/s flick down from full lands on 138',
    (tester) async {
      final controller = FxSnapSheetController();
      await _pump(tester, controller: controller);
      controller.snapTo(2);
      await tester.pumpAndSettle();
      await _flick(tester, _handle(tester), 20, 700);
      await tester.pumpAndSettle();
      expect(_offset(tester), closeTo(138, 0.01));
    },
  );

  testWidgets('34 snapping sheet: fully open, the scrim is 32%, the page is '
      'at 93.5% and its buttons take no taps', (tester) async {
    final controller = FxSnapSheetController();
    final state = await _pump(tester, controller: controller);
    await tester.tap(find.text('Pay'));
    expect(state.paid, 1);

    controller.snapTo(2);
    await tester.pumpAndSettle();
    final scrim = tester
        .widgetList<ColoredBox>(
          find.descendant(
            of: find.byType(FxSnapSheet),
            matching: find.byType(ColoredBox),
          ),
        )
        .where((b) => b.color.r == 0 && b.color.g == 0 && b.color.b == 0)
        .single;
    expect(scrim.color.a, closeTo(0.32, 0.001));
    final scale = tester
        .widgetList<Transform>(
          find.ancestor(of: find.text('Pay'), matching: find.byType(Transform)),
        )
        .first;
    expect(scale.transform.entry(0, 0), closeTo(0.935, 0.0005));

    // The tap lands on the scrim: no payment, the sheet steps back.
    await tester.tap(find.text('Pay'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(state.paid, 1);
    expect(_offset(tester), closeTo(138, 0.01));
    await tester.tap(find.text('Pay'));
    expect(state.paid, 2);
  });

  testWidgets('34 snapping sheet: close via the controller and Escape both '
      'return to 227', (tester) async {
    final controller = FxSnapSheetController();
    await _pump(tester, controller: controller);
    controller.snapTo(2);
    await tester.pumpAndSettle();
    controller.snapTo(0);
    await tester.pumpAndSettle();
    expect(_offset(tester), closeTo(227, 0.01));

    controller.snapTo(1);
    await tester.pumpAndSettle();
    Focus.of(
      tester.element(
        find.descendant(
          of: find.byType(FxSnapSheet),
          matching: find.byType(FxFocusRing),
        ),
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_offset(tester), closeTo(227, 0.01));
  });

  testWidgets('34 snapping sheet: a touch mid-settle carries on from where the '
      'sheet is', (tester) async {
    await _pump(tester);
    await tester.tapAt(_handle(tester));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final mid = _offset(tester);
    expect(mid, lessThan(227));
    expect(mid, greaterThan(138));
    final g = await tester.startGesture(_handle(tester));
    await g.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(_offset(tester), closeTo(mid + 30, 0.5));
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('34 snapping sheet: reduced motion settles at once and keeps '
      'the page at full size', (tester) async {
    final controller = FxSnapSheetController();
    await _pump(tester, controller: controller, reduce: true);
    await tester.tapAt(_handle(tester));
    await tester.pump();
    expect(_offset(tester), closeTo(138, 0.01));
    controller.snapTo(2);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    final scales = tester.widgetList<Transform>(
      find.ancestor(of: find.text('Pay'), matching: find.byType(Transform)),
    );
    expect(scales, isEmpty);
  });

  testWidgets('34 snapping sheet: the handle announces its snap', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    expect(
      find.semantics.byPredicate(
        (n) => n.label == 'Details' && n.value == 'collapsed',
      ),
      findsOneWidget,
    );
    tester.semantics.tap(find.semantics.byLabel('Details'));
    await tester.pumpAndSettle();
    expect(
      find.semantics.byPredicate(
        (n) => n.label == 'Details' && n.value == 'partial',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('34 draggable sheet: flingVelocity is a parameter; the default '
      'stays 600', (tester) async {
    Future<List<int>> run(double? velocity) async {
      final snaps = <int>[];
      await tester.pumpWidget(
        g4Host(
          SizedBox(
            width: 300,
            height: 400,
            child: velocity == null
                ? FxDraggableSheet(
                    onSnapChanged: snaps.add,
                    child: const Text('Sheet'),
                  )
                : FxDraggableSheet(
                    flingVelocity: velocity,
                    onSnapChanged: snaps.add,
                    child: const Text('Sheet'),
                  ),
          ),
        ),
      );
      final handle = find.byWidgetPredicate(
        (w) => w is GestureDetector && w.onVerticalDragUpdate != null,
      );
      await tester.fling(handle, const Offset(0, -60), 1500);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      return snaps;
    }

    // 0.3 -> ~0.4 is nearest 0.3; a 1500px/s flick steps on to 0.6 …
    expect(await run(null), [1]);
    // … unless the threshold is above the flick's speed.
    expect(await run(2000), [0]);
  });

  testWidgets('34 snapping sheet: leaving mid-settle is clean', (tester) async {
    await _pump(tester);
    await tester.tapAt(_handle(tester));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
