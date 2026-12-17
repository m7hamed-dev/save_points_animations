import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g1_support.dart';

Widget _odometer(int value) => Center(
  child: FxOdometer(
    value: value,
    textStyle: const TextStyle(fontSize: 20),
    duration: const Duration(milliseconds: 465),
    curve: FxCurves.glide,
    digitStagger: const Duration(milliseconds: 30),
    directionFromTotal: true,
  ),
);

void main() {
  // Every visible glyph with its top-left, left to right.
  List<(String, Offset)> glyphs(WidgetTester tester) {
    final list = <(String, Offset)>[];
    for (final e in find.byType(Text).evaluate()) {
      final text = (e.widget as Text).data!;
      final box = e.renderObject! as RenderBox;
      list.add((text, box.localToGlobal(Offset.zero)));
    }
    return list;
  }

  // The glyphs of the column whose window starts at [x].
  List<(String, double)> column(WidgetTester tester, double x) => [
    for (final (text, at) in glyphs(tester))
      if ((at.dx - x).abs() < 0.5) (text, at.dy),
  ];

  testWidgets('06 rolling digits: 250→200 rolls only the tens digit, down, '
      'starting at 30ms and settling at 495ms', (tester) async {
    await tester.pumpWidget(g1Host(_odometer(250)));
    final start = glyphs(tester);
    final hundreds = start[0];
    final tens = start[1];
    final ones = start[2];
    expect([hundreds.$1, tens.$1, ones.$1], ['2', '5', '0']);

    await tester.pumpWidget(g1Host(_odometer(200)));
    await pumpFrames(
      tester,
      const Duration(milliseconds: 495),
      step: const Duration(milliseconds: 15),
      each: (elapsed) {
        // Hundreds and ones never move.
        expect(column(tester, hundreds.$2.dx), [('2', hundreds.$2.dy)]);
        expect(column(tester, ones.$2.dx), [('0', ones.$2.dy)]);
        final t = column(tester, tens.$2.dx);
        if (elapsed.inMilliseconds <= 30) {
          expect(t, [('5', tens.$2.dy)], reason: '@$elapsed');
        } else if (elapsed.inMilliseconds < 495) {
          // The old 5 goes down, the new 0 comes from above.
          final five = t.firstWhere((g) => g.$1 == '5');
          final zero = t.firstWhere((g) => g.$1 == '0');
          expect(five.$2, greaterThan(tens.$2.dy));
          expect(zero.$2, lessThan(tens.$2.dy));
        }
      },
    );
    expect(column(tester, tens.$2.dx), [('0', tens.$2.dy)]);
  });

  testWidgets('06 rolling digits: 200→225 rolls tens and ones up, 30ms apart', (
    tester,
  ) async {
    await tester.pumpWidget(g1Host(_odometer(200)));
    final start = glyphs(tester);
    final tens = start[1].$2;
    final ones = start[2].$2;
    await tester.pumpWidget(g1Host(_odometer(225)));
    await tester.pump(const Duration(milliseconds: 30));
    // Ones started at 0ms; tens only now.
    final onesOld = column(tester, ones.dx).firstWhere((g) => g.$1 == '0');
    expect(onesOld.$2, lessThan(ones.dy - 0.5));
    expect(column(tester, tens.dx), [('0', tens.dy)]);
    await tester.pump(const Duration(milliseconds: 100));
    final tensOld = column(tester, tens.dx).firstWhere((g) => g.$1 == '0');
    final tensNew = column(tester, tens.dx).firstWhere((g) => g.$1 == '2');
    expect(tensOld.$2, lessThan(tens.dy));
    expect(tensNew.$2, greaterThan(tens.dy));
    await tester.pump(const Duration(milliseconds: 400));
    expect(column(tester, tens.dx), [('2', tens.dy)]);
    expect(column(tester, ones.dx), [('5', ones.dy)]);
  });

  testWidgets('06 rolling digits: 225 then 215 before settling ends at 215 '
      'from the drawn position, labelled once', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(g1Host(_odometer(200)));
    final tens = glyphs(tester)[1].$2;
    await tester.pumpWidget(g1Host(_odometer(225)));
    await tester.pump(const Duration(milliseconds: 200));
    final before = column(tester, tens.dx);
    await tester.pumpWidget(g1Host(_odometer(215)));
    // The frame that takes the change still draws what was there.
    for (final (text, y) in before) {
      final now = column(tester, tens.dx).where((g) => g.$1 == text);
      expect(now, isNotEmpty);
      expect(now.first.$2, moreOrLessEquals(y, epsilon: 1));
    }
    await tester.pumpAndSettle();
    expect(column(tester, tens.dx), [('1', tens.dy)]);
    expect(find.bySemanticsLabel('215'), findsOneWidget);
    expect(find.bySemanticsLabel('225'), findsNothing);
    semantics.dispose();
  });

  testWidgets('06 rolling digits: digits read left to right under RTL', (
    tester,
  ) async {
    await tester.pumpWidget(g1Host(_odometer(250)));
    final xs = glyphs(tester).map((g) => g.$2.dx).toList();
    expect(xs[0], lessThan(xs[1]));
    expect(xs[1], lessThan(xs[2]));
  });

  testWidgets('06 rolling digits: the window follows scaled text', (
    tester,
  ) async {
    await tester.pumpWidget(g1Host(_odometer(250), textScale: 2));
    final size = tester.getSize(find.text('5'));
    expect(size.height, greaterThanOrEqualTo(40)); // 20px × 2
    expect(tester.takeException(), isNull);
  });

  testWidgets('06 rolling digits: reduced motion cross-fades without '
      'sliding', (tester) async {
    await tester.pumpWidget(g1Host(_odometer(250), reduceMotion: true));
    final tens = glyphs(tester)[1].$2;
    await tester.pumpWidget(g1Host(_odometer(200), reduceMotion: true));
    await tester.pump(const Duration(milliseconds: 75));
    for (final (_, y) in column(tester, tens.dx)) {
      expect(y, moreOrLessEquals(tens.dy, epsilon: 0.01));
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(column(tester, tens.dx), [('0', tens.dy)]);
  });

  testWidgets('06 odometer: digitStagger also delays higher places in the '
      'classic roll', (tester) async {
    Widget classic(int v) => Center(
      child: FxOdometer(
        value: v,
        duration: const Duration(milliseconds: 300),
        curve: Curves.linear,
        digitStagger: const Duration(milliseconds: 100),
      ),
    );
    await tester.pumpWidget(g1Host(classic(11), direction: TextDirection.ltr));
    Offset strip(int place) => tester.getTopLeft(
      find.descendant(
        of: find.byKey(ValueKey<int>(place)),
        matching: find.text('0'),
      ),
    );
    final tensBefore = strip(2);
    final onesBefore = strip(1);
    await tester.pumpWidget(g1Host(classic(22), direction: TextDirection.ltr));
    await tester.pump(const Duration(milliseconds: 90));
    expect(strip(1).dy, lessThan(onesBefore.dy));
    expect(strip(2).dy, tensBefore.dy);
    await tester.pumpAndSettle();
  });
}
