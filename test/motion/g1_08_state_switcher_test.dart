import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g1_support.dart';

Widget _switcher(String state, {Duration? reverse}) => Center(
  child: SizedBox(
    key: const Key('area'),
    width: 300,
    height: 200,
    child: FxSwitcher(
      effect: FxSwitcherEffect.riseBlur,
      duration: const Duration(milliseconds: 430),
      reverseDuration: reverse ?? const Duration(milliseconds: 215),
      curve: FxCurves.glide,
      switchOutCurve: FxCurves.smoothStep,
      child: SizedBox(
        key: ValueKey(state),
        width: 100,
        height: 100,
        child: Text(state),
      ),
    ),
  ),
);

void main() {
  Rect rectOf(WidgetTester tester, String state) =>
      tester.getRect(find.byKey(ValueKey(state)));

  ImageFiltered blurOf(WidgetTester tester, String state) =>
      tester.widget<ImageFiltered>(
        find.ancestor(
          of: find.byKey(ValueKey(state)),
          matching: find.byType(ImageFiltered),
        ),
      );

  double opacityOf(WidgetTester tester, String state) => tester
      .widget<Opacity>(
        find
            .ancestor(
              of: find.byKey(ValueKey(state)),
              matching: find.byType(Opacity),
            )
            .first,
      )
      .opacity;

  testWidgets('08 state switcher: the incoming state rises from +14px, 0.93 '
      'and a 5px blur and settles at 430ms; the old one fades out in 215ms; '
      'the area keeps its height', (tester) async {
    await tester.pumpWidget(g1Host(_switcher('success')));
    final rest = rectOf(tester, 'success');
    final area = tester.getSize(find.byKey(const Key('area')));

    await tester.pumpWidget(g1Host(_switcher('error')));
    final start = rectOf(tester, 'error');
    expect(
      start.center.dy - rest.center.dy,
      moreOrLessEquals(14, epsilon: 0.5),
    );
    expect(start.width / rest.width, moreOrLessEquals(0.93, epsilon: 0.01));
    expect(blurOf(tester, 'error').enabled, isTrue);
    expect(opacityOf(tester, 'error'), 0);

    await tester.pump(const Duration(milliseconds: 215));
    expect(opacityOf(tester, 'success'), moreOrLessEquals(0, epsilon: 0.01));
    expect(tester.getSize(find.byKey(const Key('area'))), area);

    await tester.pump(const Duration(milliseconds: 215)); // 430ms
    final end = rectOf(tester, 'error');
    expect(end.center, rest.center);
    expect(end.width, rest.width);
    expect(blurOf(tester, 'error').enabled, isFalse);
    expect(opacityOf(tester, 'error'), 1);
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('success'), findsNothing);
  });

  testWidgets('08 state switcher: rapid switches keep one outgoing and one '
      'incoming state', (tester) async {
    await tester.pumpWidget(g1Host(_switcher('success')));
    for (final s in ['loading', 'empty', 'error']) {
      await tester.pumpWidget(g1Host(_switcher(s)));
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byType(Text).evaluate().length, lessThanOrEqualTo(2));
    }
    expect(find.text('error'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets('08 state switcher: reduced motion only fades — no offset, '
      'scale or blur', (tester) async {
    await tester.pumpWidget(g1Host(_switcher('success'), reduceMotion: true));
    final rest = rectOf(tester, 'success');
    await tester.pumpWidget(g1Host(_switcher('empty'), reduceMotion: true));
    await tester.pump(const Duration(milliseconds: 50));
    expect(rectOf(tester, 'empty'), rest);
    expect(find.byType(ImageFiltered), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('08 state switcher: existing effects keep every outgoing child '
      '(default unchanged)', (tester) async {
    Widget plain(String s) =>
        g1Host(FxSwitcher(child: Text(s, key: ValueKey(s))));
    await tester.pumpWidget(plain('a'));
    await tester.pumpWidget(plain('b'));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpWidget(plain('c'));
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(Text), findsNWidgets(3));
    await tester.pumpAndSettle();
  });
}
