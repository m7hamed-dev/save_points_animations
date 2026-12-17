import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g3_probe.dart';

const _next = Key('next');
const _bodyKey = Key('body');

Widget _card({
  bool? expanded,
  ValueChanged<bool>? onChanged,
  Animation<double>? Function(Animation<double>)? spy,
  Widget? body,
}) => g3Host(
  Column(
    children: [
      FxExpandable(
        expanded: expanded,
        onExpansionChanged: onChanged,
        duration: const Duration(milliseconds: 460),
        curve: FxCurves.glide,
        fadeDuration: const Duration(milliseconds: 340),
        header: const SizedBox(height: 40, child: Text('SAVE20')),
        body:
            body ??
            const SizedBox(key: _bodyKey, height: 120, child: Text('terms')),
        bodyBuilder: spy == null
            ? null
            : (context, progress, body) {
                spy(progress);
                return body;
              },
      ),
      const SizedBox(key: _next, height: 50),
    ],
  ),
);

void main() {
  double height(WidgetTester tester) =>
      tester.getSize(find.byType(SizeTransition)).height;
  double fade(WidgetTester tester) => tester
      .widget<FadeTransition>(
        find.descendant(
          of: find.byType(FxExpandable),
          matching: find.byType(FadeTransition),
        ),
      )
      .opacity
      .value;
  double turns(WidgetTester tester) => tester
      .widget<RotationTransition>(find.byType(RotationTransition))
      .turns
      .value;

  testWidgets('28 expandable: height done at 460ms, opacity at 340ms, the '
      'chevron at 180°; the next card moves with the growth', (tester) async {
    await tester.pumpWidget(_card());
    final next0 = tester.getTopLeft(find.byKey(_next)).dy;
    await tester.tap(find.text('SAVE20'));
    await tester.pump();
    for (var t = 0; t < 330; t += 30) {
      await tester.pump(const Duration(milliseconds: 30));
      final grown = height(tester);
      expect(
        tester.getTopLeft(find.byKey(_next)).dy - next0,
        closeTo(grown, 0.01),
        reason: 'pushed by exactly the growth',
      );
    }
    await tester.pump(const Duration(milliseconds: 10)); // 340
    expect(fade(tester), closeTo(1, 0.001));
    expect(height(tester), lessThan(120));
    await tester.pump(const Duration(milliseconds: 120)); // 460
    expect(height(tester), closeTo(120, 0.01));
    expect(turns(tester), closeTo(0.5, 0.001));
  });

  testWidgets('28 expandable: collapsing at 200ms returns from the current '
      'height', (tester) async {
    await tester.pumpWidget(_card());
    await tester.tap(find.text('SAVE20'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final mid = height(tester);
    expect(mid, greaterThan(10));
    expect(mid, lessThan(120));
    await tester.tap(find.text('SAVE20'));
    await tester.pump();
    expect(height(tester), closeTo(mid, 0.5), reason: 'no jump');
    await tester.pump(const Duration(milliseconds: 16));
    expect(height(tester), lessThan(mid));
    await tester.pump(const Duration(milliseconds: 460));
    expect(height(tester), 0);
  });

  testWidgets('28 expandable: bodyBuilder gets the linear progress, so lines '
      'can start at 65, 112 and 159ms', (tester) async {
    Animation<double>? progress;
    await tester.pumpWidget(_card(spy: (p) => progress = p));
    await tester.tap(find.text('SAVE20'));
    await tester.pump();
    // 65ms, then 47ms steps: the progress is linear in time.
    var elapsed = 0;
    for (final step in [65, 47, 47]) {
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      expect(progress!.value * 460, closeTo(elapsed, 0.5));
    }
    expect(elapsed, 159);
    await tester.pump(const Duration(milliseconds: 400));
    expect(progress!.value, 1);
  });

  testWidgets('28 expandable: Tab never reaches the collapsed details', (
    tester,
  ) async {
    final inside = FocusNode(debugLabel: 'inside');
    addTearDown(inside.dispose);
    await tester.pumpWidget(
      _card(
        body: Focus(
          focusNode: inside,
          child: const SizedBox(height: 60, child: Text('terms')),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(inside.hasFocus, isFalse);
    }
  });

  testWidgets('28 expandable: controlled — the header asks, the app decides', (
    tester,
  ) async {
    final asks = <bool>[];
    await tester.pumpWidget(_card(expanded: false, onChanged: asks.add));
    await tester.tap(find.text('SAVE20'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(asks, [true]);
    expect(height(tester), 0, reason: 'not opened until the app says so');
    await tester.pumpWidget(_card(expanded: true, onChanged: asks.add));
    await tester.pump(const Duration(milliseconds: 460));
    expect(height(tester), closeTo(120, 0.01));
  });

  testWidgets('28 FxExpandable defaults unchanged: no fade, 280ms', (
    tester,
  ) async {
    await tester.pumpWidget(
      g3Host(
        const FxExpandable(
          header: SizedBox(height: 40, child: Text('h')),
          body: SizedBox(height: 100),
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(FxExpandable),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    await tester.tap(find.text('h'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(tester.getSize(find.byType(SizeTransition)).height, 100);
    expect(g3Opacity(tester, find.byType(SizeTransition)), 1);
  });
}
