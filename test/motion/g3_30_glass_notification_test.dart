import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g3_probe.dart';

class _Host extends StatefulWidget {
  const _Host({this.reduce = false, this.autoDismiss});

  final bool reduce;
  final Duration? autoDismiss;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int? id;
  int dismissed = 0;

  void send(int n) => setState(() => id = n);

  @override
  Widget build(BuildContext context) {
    return g3Host(
      reduceMotion: widget.reduce,
      FxGlassNotification(
        autoDismiss: widget.autoDismiss,
        closeLabel: 'Close',
        onDismissed: () => setState(() {
          dismissed++;
          id = null;
        }),
        notification: id == null
            ? null
            : SizedBox(
                key: ValueKey(id),
                height: 40,
                child: Text('notice $id'),
              ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

void main() {
  final card = find.byType(FxGlassCard);
  _HostState host(WidgetTester tester) => tester.state(find.byType(_Host));

  /// The card's vertical center offset from its resting center.
  double offsetY(WidgetTester tester, double rest) =>
      tester.getCenter(card.first).dy - rest;

  Future<double> restCenter(WidgetTester tester) async {
    await tester.pumpWidget(const _Host());
    host(tester).send(99);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final rest = tester.getCenter(card).dy;
    host(tester).send(-1);
    host(tester).id = null;
    await tester.pumpWidget(const SizedBox());
    return rest;
  }

  testWidgets('30 notification: drops from 115% of its height above at 0.90, '
      'reaches +10px at 55%, −3px at 80%, settles at 685ms', (tester) async {
    final rest = await restCenter(tester);
    await tester.pumpWidget(const _Host());
    host(tester).send(1);
    await tester.pump();
    final h = tester.getSize(card).height;
    expect(offsetY(tester, rest), closeTo(-1.15 * h, 1));
    final scale0 = tester.getSize(card).height; // layout size, unscaled
    expect(scale0, h);
    final rect0 = tester.getRect(card);
    expect(rect0.height, closeTo(0.9 * h, 0.5), reason: 'painted at 0.90');
    await tester.pump(const Duration(milliseconds: 377)); // 55%
    expect(offsetY(tester, rest), closeTo(10, 1));
    expect(tester.getRect(card).height, closeTo(h, 0.5));
    await tester.pump(const Duration(milliseconds: 171)); // 80%
    expect(offsetY(tester, rest), closeTo(-3, 1));
    await tester.pump(const Duration(milliseconds: 137)); // 685
    expect(offsetY(tester, rest), closeTo(0, 0.5));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('30 notification: a second one at 300ms leaves only the newest '
      'after 350ms', (tester) async {
    await tester.pumpWidget(const _Host());
    host(tester).send(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    host(tester).send(2);
    await tester.pump();
    expect(find.text('notice 1'), findsOneWidget, reason: 'leaving');
    expect(find.text('notice 2'), findsOneWidget, reason: 'entering');
    // ±1 frame (the guide's tolerance): an animation is done just past its
    // duration.
    await tester.pump(const Duration(milliseconds: 351));
    expect(find.text('notice 1'), findsNothing);
    expect(find.text('notice 2'), findsOneWidget);
    expect(card, findsOneWidget, reason: 'no stacking');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('30 notification: a 20px swipe up springs back within 350ms', (
    tester,
  ) async {
    await tester.pumpWidget(const _Host());
    host(tester).send(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final rest = tester.getCenter(card).dy;
    final g = await tester.startGesture(tester.getCenter(card));
    for (var i = 0; i < 2; i++) {
      await g.moveBy(const Offset(0, -10));
      await tester.pump();
    }
    expect(
      tester.getCenter(card).dy - rest,
      closeTo(-20, 0.5),
      reason: 'follows the finger 1:1',
    );
    await g.up();
    await tester.pump();
    var overshoot = false;
    for (var t = 0; t < 350; t += 25) {
      await tester.pump(const Duration(milliseconds: 25));
      if (tester.getCenter(card).dy - rest > 0.2) overshoot = true;
    }
    expect(overshoot, isTrue, reason: 'springBack');
    expect(tester.getCenter(card).dy, closeTo(rest, 0.5));
    expect(find.text('notice 1'), findsOneWidget);
    expect(host(tester).dismissed, 0);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('30 notification: a 30px swipe up leaves in 350ms and reports '
      'one dismissal', (tester) async {
    await tester.pumpWidget(const _Host());
    host(tester).send(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final g = await tester.startGesture(tester.getCenter(card));
    for (var i = 0; i < 3; i++) {
      await g.moveBy(const Offset(0, -10));
      await tester.pump();
    }
    await g.up();
    expect(host(tester).dismissed, 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 340));
    expect(card, findsOneWidget, reason: 'still leaving');
    await tester.pump(const Duration(milliseconds: 11));
    expect(card, findsNothing);
    expect(host(tester).dismissed, 1);
  });

  testWidgets('30 notification: downward drags resist (×0.3)', (tester) async {
    await tester.pumpWidget(const _Host());
    host(tester).send(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final rest = tester.getCenter(card).dy;
    final g = await tester.startGesture(tester.getCenter(card));
    for (var i = 0; i < 5; i++) {
      await g.moveBy(const Offset(0, 10));
      await tester.pump();
    }
    expect(tester.getCenter(card).dy - rest, closeTo(15, 0.5));
    await g.up();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('30 notification: the close button and Escape dismiss', (
    tester,
  ) async {
    await tester.pumpWidget(const _Host());
    host(tester).send(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.bySemanticsLabel('Close'));
    expect(host(tester).dismissed, 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 351));
    expect(card, findsNothing);

    host(tester).send(2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    // Move keyboard focus onto the close button, then press Escape.
    final inClose = find
        .descendant(
          of: find.byType(FocusableActionDetector),
          matching: find.byType(CustomPaint),
        )
        .last;
    Focus.of(tester.element(inClose)).requestFocus();
    await tester.pump();
    expect(Focus.of(tester.element(inClose)).hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(host(tester).dismissed, 2);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('30 notification: auto-dismiss after 4000ms, paused while held', (
    tester,
  ) async {
    await tester.pumpWidget(const _Host(autoDismiss: Duration(seconds: 4)));
    host(tester).send(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3000));
    final g = await tester.startGesture(tester.getCenter(card));
    await tester.pump(const Duration(milliseconds: 3000));
    expect(host(tester).dismissed, 0, reason: 'held');
    await g.up();
    await tester.pump(const Duration(milliseconds: 3900));
    expect(host(tester).dismissed, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(host(tester).dismissed, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(card, findsNothing);
  });

  testWidgets('30 notification: announced once through a live region, '
      'without taking focus', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const _Host());
    host(tester).send(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final node = tester.getSemantics(find.text('notice 1'));
    expect(node.flagsCollection.isLiveRegion, isTrue);
    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(isA<Text>()),
    );
    expect(find.bySemanticsLabel('notice 1'), findsOneWidget);
    handle.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('30 notification: reduced motion fades in and out, no '
      'overshoot', (tester) async {
    final rest = await restCenter(tester);
    await tester.pumpWidget(const _Host(reduce: true));
    host(tester).send(1);
    await tester.pump();
    for (var t = 0; t < 160; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(offsetY(tester, rest), closeTo(0, 0.01));
    }
    expect(g3Opacity(tester, find.text('notice 1')), 1);
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    final o = g3Opacity(tester, find.text('notice 1'));
    expect(o, greaterThan(0));
    expect(o, lessThan(1));
    expect(offsetY(tester, rest), closeTo(0, 0.01));
    await tester.pump(const Duration(milliseconds: 80));
    expect(card, findsNothing);
  });

  testWidgets('30 notification: leaving the screen mid-entrance disposes '
      'cleanly', (tester) async {
    await tester.pumpWidget(const _Host());
    host(tester).send(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });
}
