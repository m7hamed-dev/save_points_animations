import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g4_support.dart';

Future<List<int>> _pump(
  WidgetTester tester, {
  bool reduce = false,
  bool enabled = true,
}) async {
  final claims = <int>[];
  await tester.pumpWidget(
    g4Host(
      FxHoldButton(
        holdDuration: const Duration(milliseconds: 1000),
        pressedScale: 0.92,
        releaseDuration: const Duration(milliseconds: 210),
        enabled: enabled,
        size: 96,
        onConfirmed: () => claims.add(claims.length),
        child: const Text('Claim'),
      ),
      reduce: reduce,
    ),
  );
  return claims;
}

/// How full the ring is, 0..1.
double _ring(WidgetTester tester) {
  final paint = tester
      .widgetList<CustomPaint>(
        find.descendant(
          of: find.byType(FxHoldButton),
          matching: find.byType(CustomPaint),
        ),
      )
      .firstWhere(
        (p) => p.painter?.runtimeType.toString() == '_HoldRingPainter',
      );
  // The painter is private; its `animation` is the ring's progress.
  // ignore: avoid_dynamic_calls
  return (paint.painter! as dynamic).animation.value as double;
}

double _scale(WidgetTester tester) {
  final t = find.ancestor(
    of: find.text('Claim'),
    matching: find.byType(ScaleTransition),
  );
  if (t.evaluate().isEmpty) return 1;
  return tester.widget<ScaleTransition>(t.first).scale.value;
}

void main() {
  testWidgets('39 hold to claim: letting go at 900ms does not claim; the '
      'ring empties in 210ms', (tester) async {
    final claims = await _pump(tester);
    final g = await tester.startGesture(tester.getCenter(find.text('Claim')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(_ring(tester), closeTo(0.9, 0.01));
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 105));
    expect(_ring(tester), closeTo(0.45, 0.01));
    await tester.pump(const Duration(milliseconds: 106));
    expect(_ring(tester), 0);
    await tester.pumpAndSettle();
    expect(claims, isEmpty);
  });

  testWidgets('39 hold to claim: holding 1100ms claims exactly once, at '
      '1000ms', (tester) async {
    final claims = await _pump(tester);
    final g = await tester.startGesture(tester.getCenter(find.text('Claim')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 999));
    expect(claims, isEmpty);
    await tester.pump(const Duration(milliseconds: 2));
    expect(claims, [0]);
    await tester.pump(const Duration(milliseconds: 99));
    await g.up();
    await tester.pumpAndSettle();
    expect(claims, [0]);
    expect(_ring(tester), 0);
  });

  testWidgets('39 hold to claim: the content shrinks to 92% while held', (
    tester,
  ) async {
    await _pump(tester);
    expect(_scale(tester), 1);
    final g = await tester.startGesture(tester.getCenter(find.text('Claim')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_scale(tester), closeTo(0.92, 0.001));
    await g.up();
    await tester.pumpAndSettle();
    expect(_scale(tester), 1);
  });

  testWidgets('39 hold to claim: a pointer cancel or the app going to the '
      'background never claims', (tester) async {
    final claims = await _pump(tester);
    var g = await tester.startGesture(tester.getCenter(find.text('Claim')));
    await tester.pump(const Duration(milliseconds: 500));
    await g.cancel();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(claims, isEmpty);
    expect(_ring(tester), 0);

    g = await tester.startGesture(tester.getCenter(find.text('Claim')));
    await tester.pump(const Duration(milliseconds: 500));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(claims, isEmpty);
    expect(_ring(tester), 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await g.up();
    await tester.pumpAndSettle();
    expect(claims, isEmpty);
  });

  testWidgets('39 hold to claim: a release before the first frame of the '
      'fill stops it', (tester) async {
    final claims = await _pump(tester);
    await tester.tap(find.text('Claim'));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(claims, isEmpty);
    expect(_ring(tester), 0);
  });

  testWidgets('39 hold to claim: sliding off the button cancels', (
    tester,
  ) async {
    final claims = await _pump(tester);
    final g = await tester.startGesture(tester.getCenter(find.text('Claim')));
    await tester.pump(const Duration(milliseconds: 400));
    await g.moveBy(const Offset(120, 0));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(claims, isEmpty);
    await g.up();
  });

  testWidgets('39 hold to claim: reduced motion keeps the 1000ms hold and '
      'drops the shrink', (tester) async {
    final claims = await _pump(tester, reduce: true);
    final g = await tester.startGesture(tester.getCenter(find.text('Claim')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_scale(tester), 1);
    await tester.pump(const Duration(milliseconds: 799));
    expect(claims, isEmpty);
    await tester.pump(const Duration(milliseconds: 2));
    expect(claims, [0]);
    await g.up();
  });

  testWidgets('39 hold to claim: a disabled button ignores holds, keys and '
      'screen-reader taps', (tester) async {
    final handle = tester.ensureSemantics();
    final claims = await _pump(tester, enabled: false);
    final g = await tester.startGesture(tester.getCenter(find.text('Claim')));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(_ring(tester), 0);
    await g.up();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(
      tester.getSemantics(find.byType(FxHoldButton)),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );
    expect(claims, isEmpty);
    handle.dispose();
  });

  testWidgets('39 hold to claim: the screen-reader tap claims once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final claims = await _pump(tester);
    tester.semantics.tap(find.semantics.byLabel('Claim'));
    await tester.pump();
    expect(claims, [0]);
    handle.dispose();
  });

  testWidgets('39 hold to claim: leaving mid-hold is clean', (tester) async {
    final claims = await _pump(tester);
    final g = await tester.startGesture(tester.getCenter(find.text('Claim')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await g.up();
    expect(tester.takeException(), isNull);
    expect(claims, isEmpty);
  });
}
