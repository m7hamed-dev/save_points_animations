import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g4_support.dart';

// Track 300 wide, height 56: thumb 48, travel M = 300 - 48 - 8 = 244.
const double _width = 300;
const double _travel = 244;

final Finder _slider = find.byType(FxSlideToConfirm);
final Finder _thumb = find.descendant(
  of: _slider,
  matching: find.byType(GestureDetector),
);

Future<int Function()> _pump(
  WidgetTester tester, {
  TextDirection dir = TextDirection.ltr,
  bool reduce = false,
  bool hintOnTap = false,
  String? confirmActionLabel,
  FxSlideToConfirmController? controller,
}) async {
  var confirmed = 0;
  await tester.pumpWidget(
    g4Host(
      SizedBox(
        width: _width,
        child: FxSlideToConfirm(
          label: const Text('Slide to confirm'),
          onConfirmed: () => confirmed++,
          threshold: 0.84,
          completeDuration: const Duration(milliseconds: 320),
          returnDuration: const Duration(milliseconds: 410),
          completeCurve: FxCurves.glide,
          returnCurve: FxCurves.springBack,
          hintOnTap: hintOnTap,
          confirmActionLabel: confirmActionLabel,
          controller: controller,
        ),
      ),
      dir: dir,
      reduce: reduce,
    ),
  );
  return () => confirmed;
}

/// How far the thumb has travelled from its start, 0 to [_travel].
double _progress(WidgetTester tester) {
  final track = tester.getRect(_slider);
  final thumb = tester.getRect(_thumb);
  final rtl = Directionality.of(tester.element(_slider)) == TextDirection.rtl;
  return rtl ? track.right - 4 - thumb.right : thumb.left - track.left - 4;
}

/// Drags the thumb toward the end until it has covered at least [fraction]
/// of the travel, one pixel at a time, and returns the gesture still down.
Future<TestGesture> _dragTo(WidgetTester tester, double fraction) async {
  final rtl = Directionality.of(tester.element(_slider)) == TextDirection.rtl;
  final g = await tester.startGesture(tester.getCenter(_thumb));
  final step = Offset(rtl ? -1 : 1, 0);
  for (var i = 0; i < 600 && _progress(tester) < fraction * _travel; i++) {
    await g.moveBy(step);
    await tester.pump();
  }
  return g;
}

void main() {
  testWidgets('32 slide to confirm: release at 83% returns in 410ms, at 85% '
      'confirms once in 320ms', (tester) async {
    final confirmed = await _pump(tester);

    var g = await _dragTo(tester, 0.83);
    expect(_progress(tester) / _travel, inInclusiveRange(0.83, 0.835));
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 409));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
    expect(_progress(tester), closeTo(0, 0.01));
    expect(confirmed(), 0);

    g = await _dragTo(tester, 0.85);
    expect(_progress(tester) / _travel, inInclusiveRange(0.85, 0.855));
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 319));
    expect(confirmed(), 0);
    await tester.pump(const Duration(milliseconds: 2));
    expect(confirmed(), 1);
    expect(_progress(tester), closeTo(_travel, 0.01));

    // Locked: more drags neither move it nor confirm again.
    await tester.drag(_thumb, const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(confirmed(), 1);
    expect(_progress(tester), closeTo(_travel, 0.01));
  });

  testWidgets('32 slide to confirm: a drag during the trip to the end cannot '
      'cancel it; it confirms once', (tester) async {
    final confirmed = await _pump(tester);
    final g = await _dragTo(tester, 0.9);
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // Grab it again and pull back.
    final again = await tester.startGesture(tester.getCenter(_thumb));
    await again.moveBy(const Offset(-150, 0));
    await tester.pump();
    await again.up();
    await tester.pumpAndSettle();
    expect(confirmed(), 1);
    expect(_progress(tester), closeTo(_travel, 0.01));
  });

  testWidgets('32 slide to confirm: a plain tap only hints', (tester) async {
    final confirmed = await _pump(tester, hintOnTap: true);
    final track = tester.getRect(_slider);
    await tester.tapAt(track.center + const Offset(60, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_progress(tester), greaterThan(10));
    expect(_progress(tester), lessThanOrEqualTo(24));
    await tester.pump(const Duration(milliseconds: 301));
    expect(_progress(tester), closeTo(0, 0.01));
    expect(tester.hasRunningAnimations, isFalse);
    expect(confirmed(), 0);

    // Repeated taps never confirm either.
    for (var i = 0; i < 5; i++) {
      await tester.tapAt(track.center);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(confirmed(), 0);
  });

  testWidgets('32 slide to confirm: controller.hint() nudges without '
      'confirming; reset() re-arms after a confirm', (tester) async {
    final slider = FxSlideToConfirmController();
    final confirmed = await _pump(tester, controller: slider);
    slider.hint();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_progress(tester), greaterThan(10));
    await tester.pump(const Duration(milliseconds: 301));
    expect(_progress(tester), closeTo(0, 0.01));
    expect(confirmed(), 0);

    final g = await _dragTo(tester, 0.9);
    await g.up();
    await tester.pumpAndSettle();
    expect(confirmed(), 1);
    // Confirmed: a hint does nothing.
    slider.hint();
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    slider.reset();
    await tester.pumpAndSettle();
    expect(_progress(tester), closeTo(0, 0.01));
    expect(confirmed(), 1);
  });

  testWidgets('32 slide to confirm: the screen-reader action and Enter '
      'confirm without a drag', (tester) async {
    final handle = tester.ensureSemantics();
    final confirmed = await _pump(tester, confirmActionLabel: 'Confirm order');
    final node = tester.getSemantics(_slider);
    expect(node.getSemanticsData().customSemanticsActionIds, hasLength(1));
    tester.semantics.customAction(
      find.semantics.byLabel(RegExp('^Slide to confirm')),
      const CustomSemanticsAction(label: 'Confirm order'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 321));
    expect(confirmed(), 1);
    handle.dispose();
  });

  testWidgets('32 slide to confirm: Enter on the focused thumb confirms', (
    tester,
  ) async {
    final confirmed = await _pump(tester, confirmActionLabel: 'Confirm order');
    Focus.of(
      tester.element(
        find.descendant(of: _thumb, matching: find.byType(CustomPaint)).last,
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(confirmed(), 1);
    // A second Enter does nothing more.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(confirmed(), 1);
  });

  testWidgets('32 slide to confirm: in RTL the thumb starts at the right and '
      'slides left', (tester) async {
    final confirmed = await _pump(tester, dir: TextDirection.rtl);
    final track = tester.getRect(_slider);
    expect(tester.getRect(_thumb).right, closeTo(track.right - 4, 0.01));
    // Dragging right (backwards) is clamped at the start.
    await tester.drag(_thumb, const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(_progress(tester), closeTo(0, 0.01));
    final g = await _dragTo(tester, 0.86);
    await g.up();
    await tester.pumpAndSettle();
    expect(confirmed(), 1);
    expect(tester.getRect(_thumb).left, closeTo(track.left + 4, 0.01));
  });

  testWidgets('32 slide to confirm: reduced motion keeps the 84% threshold '
      'and jumps', (tester) async {
    final confirmed = await _pump(tester, reduce: true);
    var g = await _dragTo(tester, 0.83);
    await g.up();
    await tester.pump();
    expect(_progress(tester), 0);
    expect(confirmed(), 0);
    g = await _dragTo(tester, 0.85);
    await g.up();
    await tester.pump();
    expect(confirmed(), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('32 slide to confirm: leaving mid-return is clean', (
    tester,
  ) async {
    final confirmed = await _pump(tester);
    final g = await _dragTo(tester, 0.5);
    await g.up();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(confirmed(), 0);
  });
}
