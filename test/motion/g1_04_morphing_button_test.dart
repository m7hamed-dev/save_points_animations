import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g1_support.dart';

/// A save flow: idle → loading → success / error (retry), one request at a
/// time, late results ignored after dispose.
class _SaveHost extends StatefulWidget {
  const _SaveHost({required this.requests});
  final List<Completer<bool>> requests;

  @override
  State<_SaveHost> createState() => _SaveHostState();
}

class _SaveHostState extends State<_SaveHost> {
  FxButtonState state = FxButtonState.idle;
  int _generation = 0;

  Future<void> _save() async {
    if (state == FxButtonState.loading) return;
    final generation = ++_generation;
    final request = Completer<bool>();
    widget.requests.add(request);
    setState(() => state = FxButtonState.loading);
    final ok = await request.future;
    if (!mounted || generation != _generation) return;
    setState(() => state = ok ? FxButtonState.success : FxButtonState.error);
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: 300,
      child: FxProgressButton(
        state: state,
        onPressed: _save,
        duration: const Duration(milliseconds: 360),
        curve: FxCurves.glide,
        collapsedDiameter: 50,
        collapsedStates: const {FxButtonState.loading},
        successPulse: true,
        errorShake: true,
        retryChild: const Text('Retry'),
        child: const Text('Save'),
      ),
    ),
  );
}

void main() {
  late List<Completer<bool>> requests;

  setUp(() => requests = <Completer<bool>>[]);

  Rect box(WidgetTester tester) =>
      tester.getRect(find.byType(AnimatedContainer));

  testWidgets('04 morphing button: five taps in 300ms start one request; a '
      '50px circle at 360ms', (tester) async {
    await tester.pumpWidget(g1Host(_SaveHost(requests: requests)));
    await tester.tap(find.byType(FxProgressButton));
    await tester.pump(); // the shrink starts in this frame
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.byType(FxProgressButton), warnIfMissed: false);
    }
    expect(requests, hasLength(1));
    await tester.pump(const Duration(milliseconds: 120)); // 360ms
    expect(box(tester).size, const Size(50, 50));
    expect(box(tester).center, const Offset(200, 300));
  });

  testWidgets('04 morphing button: a failure expands, shakes 0,7,−6,…,0 '
      'and offers a working retry', (tester) async {
    await tester.pumpWidget(g1Host(_SaveHost(requests: requests)));
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    requests.single.complete(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 360));
    expect(box(tester).width, moreOrLessEquals(300, epsilon: 0.5));
    final rest = box(tester).left;
    // The shake follows the expansion: 420ms through 8 offsets.
    const step = 60; // 420 / 7
    final seen = <double>[];
    for (var i = 1; i <= 7; i++) {
      await tester.pump(const Duration(milliseconds: step));
      seen.add(box(tester).left - rest);
    }
    final expected = FxProgressButton.errorShakeOffsets.skip(1).toList();
    for (var i = 0; i < expected.length; i++) {
      expect(seen[i], moreOrLessEquals(expected[i], epsilon: 1.5));
    }
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(requests, hasLength(2));
  });

  testWidgets('04 morphing button: a successful retry shows the check with '
      'a pulse and the button is usable again', (tester) async {
    await tester.pumpWidget(g1Host(_SaveHost(requests: requests)));
    await tester.tap(find.text('Save'));
    await tester.pump();
    requests.last.complete(false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(requests, hasLength(2));
    await tester.pump(const Duration(milliseconds: 400));
    requests.last.complete(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 360)); // expanded
    expect(find.byType(FxAnimatedCheck), findsOneWidget);
    final check = tester.getSize(find.byType(FxAnimatedCheck));
    await tester.pump(const Duration(milliseconds: 209)); // pulse peak
    final peak = tester.getRect(find.byType(FxAnimatedCheck));
    expect(peak.width / check.width, moreOrLessEquals(1.13, epsilon: 0.02));
    await tester.pump(const Duration(milliseconds: 160));
    expect(
      tester.getRect(find.byType(FxAnimatedCheck)).width / check.width,
      moreOrLessEquals(1, epsilon: 0.01),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('04 morphing button: leaving while waiting ignores the late '
      'result', (tester) async {
    await tester.pumpWidget(g1Host(_SaveHost(requests: requests)));
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    requests.single.complete(true);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('04 morphing button: defaults unchanged — every non-idle state '
      'is a circle the height of the button; error has no retry', (
    tester,
  ) async {
    var presses = 0;
    Future<void> pump(FxButtonState state) => tester.pumpWidget(
      g1Host(
        Center(
          child: SizedBox(
            width: 300,
            child: FxProgressButton(
              state: state,
              onPressed: () => presses++,
              child: const Text('Go'),
            ),
          ),
        ),
      ),
    );
    for (final state in [
      FxButtonState.loading,
      FxButtonState.success,
      FxButtonState.error,
    ]) {
      await pump(state);
      await tester.pump(const Duration(milliseconds: 400)); // spinner loops
      expect(box(tester).size, const Size(48, 48), reason: '$state');
    }
    await tester.tap(find.byType(FxProgressButton), warnIfMissed: false);
    expect(presses, 0);
    await pump(FxButtonState.idle);
    await tester.pump(const Duration(milliseconds: 400));
    expect(box(tester).size, const Size(300, 48));
  });

  testWidgets('04 morphing button: reduced motion — no shake', (tester) async {
    await tester.pumpWidget(
      g1Host(_SaveHost(requests: requests), reduceMotion: true),
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    requests.single.complete(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 360));
    final rest = box(tester).left;
    await pumpFrames(
      tester,
      const Duration(milliseconds: 420),
      each: (_) => expect(box(tester).left, rest),
    );
  });
}
