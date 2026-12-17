import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const Key _content = Key('receipt');
const double _contentHeight = 160;

class _Counts {
  int printed = 0;
  int torn = 0;
}

Widget _host(
  FxReceiptPrinterController controller,
  _Counts counts, {
  bool reduceMotion = false,
  TextDirection direction = TextDirection.rtl,
}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Directionality(
      textDirection: direction,
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 260,
          child: FxReceiptPrinter(
            controller: controller,
            onPrinted: () => counts.printed++,
            onTorn: () => counts.torn++,
            receipt: const SizedBox(key: _content, height: _contentHeight),
          ),
        ),
      ),
    ),
  );
}

/// Top of the slot: the paper area's clip.
double _slotY(WidgetTester tester) => tester
    .getTopLeft(
      find.descendant(
        of: find.byType(FxReceiptPrinter),
        matching: find.byType(ClipRect),
      ),
    )
    .dy;

/// Where the receipt content's bottom is painted (follows the feed).
double _contentBottom(WidgetTester tester) =>
    tester.getBottomLeft(find.byKey(_content)).dy;

/// The paper's tear pose: the drag translation.
Offset _tearShift(WidgetTester tester) {
  final t = tester
      .widget<Transform>(
        find
            .descendant(
              of: find.byType(FxReceiptPrinter),
              matching: find.byType(Transform),
            )
            .first,
      )
      .transform
      .getTranslation();
  return Offset(t.x, t.y);
}

double _paperOpacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find.descendant(
        of: find.byType(FxReceiptPrinter),
        matching: find.byType(Opacity),
      ),
    )
    .opacity;

/// A point on the paper's visible part, just below the slot.
Offset _onPaper(WidgetTester tester) {
  final x = tester.getCenter(find.byType(FxReceiptPrinter)).dx;
  return Offset(x, _slotY(tester) + 6);
}

Future<void> _printFully(
  WidgetTester tester,
  FxReceiptPrinterController controller,
) async {
  controller.printReceipt();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1500));
}

void main() {
  testWidgets('42 receipt: the paper feeds out in 11 distinct steps, is out '
      'at 1450 ms, and the area above the slot is clipped', (tester) async {
    final controller = FxReceiptPrinterController();
    final counts = _Counts();
    await tester.pumpWidget(_host(controller, counts));

    final slot = _slotY(tester);
    // Idle: only the jagged edge peeks out; the content is above the slot.
    expect(_contentBottom(tester), lessThan(slot));
    final clip = tester.renderObject<RenderClipRect>(
      find.descendant(
        of: find.byType(FxReceiptPrinter),
        matching: find.byType(ClipRect),
      ),
    );
    expect(clip.clipper!.getClip(clip.size).top, 0);

    controller.printReceipt();
    await tester.pump(); // the feed starts on this frame
    final positions = <double>[_contentBottom(tester)];
    for (var t = 0; t < 1440; t += 4) {
      await tester.pump(const Duration(milliseconds: 4));
      positions.add(_contentBottom(tester));
    }
    // Count the pauses: runs of unchanged position after a move.
    var pauses = 0;
    var moving = true;
    for (var i = 1; i < positions.length; i++) {
      final still = (positions[i] - positions[i - 1]).abs() < 0.01;
      if (still && moving) pauses++;
      moving = !still;
    }
    expect(pauses, 11);
    expect(counts.printed, 0, reason: 'not done before 1450 ms');
    // Positions only ever go down (out of the slot).
    for (var i = 1; i < positions.length; i++) {
      expect(positions[i], greaterThanOrEqualTo(positions[i - 1] - 1e-9));
    }

    await tester.pump(const Duration(milliseconds: 20));
    expect(counts.printed, 1);
    // Fully out: the paper's top is at the slot.
    expect(
      tester.getTopLeft(find.byKey(_content)).dy,
      greaterThanOrEqualTo(slot),
    );
  });

  testWidgets('42 receipt: dragging 60 px while printing leaves the paper '
      'where it is, and printing completes', (tester) async {
    final controller = FxReceiptPrinterController();
    final counts = _Counts();
    await tester.pumpWidget(_host(controller, counts));
    controller.printReceipt();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final gesture = await tester.startGesture(_onPaper(tester));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_tearShift(tester), Offset.zero);
    }
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 900));
    expect(counts.printed, 1);
    expect(counts.torn, 0);
    expect(_tearShift(tester), Offset.zero);
  });

  testWidgets('42 receipt: after printing, a 30 px pull springs back and a '
      '50 px pull tears it off in 620 ms; it prints once', (tester) async {
    final controller = FxReceiptPrinterController();
    final counts = _Counts();
    await tester.pumpWidget(_host(controller, counts));
    await _printFully(tester, controller);
    expect(counts.printed, 1);

    // 30 px: follows the finger, then returns.
    var gesture = await tester.startGesture(_onPaper(tester));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, 8));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final pulled = _tearShift(tester).dy;
    expect(pulled, greaterThan(10));
    expect(pulled, lessThan(44));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(_tearShift(tester).dy, closeTo(0, 0.5));
    expect(counts.torn, 0);

    // A second print request while printed is ignored.
    controller.printReceipt();
    await tester.pump(const Duration(milliseconds: 100));

    // 50 px (well past the 44 px threshold): torn off.
    gesture = await tester.startGesture(_onPaper(tester));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(3, 8));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final dy = _tearShift(tester).dy;
    expect(dy, greaterThan(44));
    // It tilts with the sideways pull (3 px per 8 px down): 0.1° per px.
    final m = tester
        .widget<Transform>(
          find
              .descendant(
                of: find.byType(FxReceiptPrinter),
                matching: find.byType(Transform),
              )
              .at(1),
        )
        .transform;
    final tilt = math.atan2(m.entry(1, 0), m.entry(0, 0)) * 180 / math.pi;
    expect(tilt, closeTo(dy * 3 / 8 * 0.1, 0.1));
    await gesture.up();
    expect(counts.torn, 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_paperOpacity(tester), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 340));
    // Back to standby: the content is above the slot again.
    expect(_contentBottom(tester), lessThan(_slotY(tester)));
    expect(_paperOpacity(tester), 1);
    expect(counts.printed, 1);

    // Ready to print again.
    await _printFully(tester, controller);
    expect(counts.printed, 2);
  });

  testWidgets('42 receipt: a tap on the printed paper tears it off; repeated '
      'print requests while printing print once', (tester) async {
    final controller = FxReceiptPrinterController();
    final counts = _Counts();
    await tester.pumpWidget(_host(controller, counts));
    controller.printReceipt();
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      controller.printReceipt();
      // Tapping the printer head (above the slot) while printing.
      await tester.tapAt(
        tester.getTopLeft(find.byType(FxReceiptPrinter)) + const Offset(30, 20),
      );
    }
    await tester.pump(const Duration(milliseconds: 1500));
    expect(counts.printed, 1);
    await tester.tapAt(_onPaper(tester));
    expect(counts.torn, 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(_contentBottom(tester), lessThan(_slotY(tester)));
  });

  testWidgets('42 receipt: under reduced motion the receipt fades in whole, '
      'with no feed steps, and the 44 px threshold still applies', (
    tester,
  ) async {
    final controller = FxReceiptPrinterController();
    final counts = _Counts();
    await tester.pumpWidget(_host(controller, counts, reduceMotion: true));
    final slot = _slotY(tester);
    controller.printReceipt();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      tester.getTopLeft(find.byKey(_content)).dy,
      greaterThanOrEqualTo(slot),
    );
    expect(_paperOpacity(tester), inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 150));
    expect(counts.printed, 1);
    expect(_paperOpacity(tester), 1);

    // A short pull does not tear.
    final gesture = await tester.startGesture(_onPaper(tester));
    for (var i = 0; i < 4; i++) {
      await gesture.moveBy(const Offset(0, 8));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump();
    expect(counts.torn, 0);
    controller.tear();
    expect(counts.torn, 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_contentBottom(tester), lessThan(_slotY(tester)));
  });

  testWidgets('42 receipt: leaving the screen mid-print is clean', (
    tester,
  ) async {
    final controller = FxReceiptPrinterController();
    final counts = _Counts();
    await tester.pumpWidget(_host(controller, counts));
    controller.printReceipt();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(const SizedBox());
    controller.printReceipt(); // detached: a no-op
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(counts.printed, 0);
  });

  testWidgets('42 receipt: works the same in LTR', (tester) async {
    final controller = FxReceiptPrinterController();
    final counts = _Counts();
    await tester.pumpWidget(
      _host(controller, counts, direction: TextDirection.ltr),
    );
    await _printFully(tester, controller);
    expect(counts.printed, 1);
  });
}
