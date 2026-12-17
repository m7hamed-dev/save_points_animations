import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const double _size = 40;

Widget _host(Widget child, {bool reduce = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(
    textDirection: TextDirection.rtl,
    child: Center(child: child),
  ),
);

Widget _icon(bool open, {VoidCallback? onTap}) => FxMorphIcon(
  isOpen: open,
  size: _size,
  duration: const Duration(milliseconds: 470),
  curve: FxCurves.glide,
  middleBarDuration: const Duration(milliseconds: 200),
  staggeredCross: true,
  onTap: onTap,
);

Finder get _paint => find.descendant(
  of: find.byType(FxMorphIcon),
  matching: find.byType(CustomPaint),
);

/// The rotations (radians) and translations of the two outer bars, and the
/// number of lines drawn.
({List<double> angles, List<Offset> moves, int lines}) _bars(
  WidgetTester tester,
) {
  final angles = <double>[];
  final moves = <Offset>[];
  var lines = 0;
  expect(
    tester.renderObject(_paint),
    paints..everything((method, args) {
      if (method == #rotate) angles.add(args[0] as double);
      if (method == #translate) {
        moves.add(Offset(args[0] as double, args[1] as double));
      }
      if (method == #drawLine) lines++;
      return true;
    }),
  );
  return (angles: angles, moves: moves, lines: lines);
}

/// A menu whose icon follows its open state, like the scene.
class _Menu extends StatefulWidget {
  const _Menu();

  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  bool open = false;

  @override
  Widget build(BuildContext context) =>
      _icon(open, onTap: () => setState(() => open = !open));
}

void main() {
  testWidgets('14 icon morph: the middle bar is gone at 200ms and the bars '
      'cross at ±45° in the center at 470ms; the button never moves', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const _Menu()));
    final rect = tester.getRect(find.byType(FxMorphIcon));
    expect(_bars(tester).lines, 3);

    await tester.tap(find.byType(FxMorphIcon));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_bars(tester).lines, 3, reason: 'still fading at 100ms');
    await tester.pump(const Duration(milliseconds: 100)); // 200ms
    expect(_bars(tester).lines, 2);

    await tester.pump(const Duration(milliseconds: 270)); // 470ms
    final bars = _bars(tester);
    expect(bars.angles[0], closeTo(math.pi / 4, 0.01));
    expect(bars.angles[1], closeTo(-math.pi / 4, 0.01));
    for (final m in bars.moves) {
      expect(m.dx, closeTo(_size / 2, 0.5));
      expect(m.dy, closeTo(_size / 2, 0.5));
    }
    expect(tester.getRect(find.byType(FxMorphIcon)), rect);
  });

  testWidgets('14 icon morph: the bars meet before they finish turning', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_icon(false)));
    await tester.pumpWidget(_host(_icon(true)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 282)); // 60%
    final bars = _bars(tester);
    expect(bars.moves[0].dy, closeTo(_size / 2, 0.5));
    expect(bars.angles[0], lessThan(math.pi / 4 - 0.01));
  });

  testWidgets('14 icon morph: closing brings the middle bar back in the '
      'last 200ms', (tester) async {
    await tester.pumpWidget(_host(_icon(true)));
    await tester.pumpWidget(_host(_icon(false)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(_bars(tester).lines, 2);
    await tester.pump(const Duration(milliseconds: 30)); // 290ms
    expect(_bars(tester).lines, 3);
    await tester.pump(const Duration(milliseconds: 200));
    final bars = _bars(tester);
    expect(bars.angles, [0, 0]);
  });

  testWidgets('14 icon morph: four quick taps end closed with three bars', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const _Menu()));
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byType(FxMorphIcon));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(tester.state<_MenuState>(find.byType(_Menu)).open, isFalse);
    await tester.pump(const Duration(milliseconds: 600));
    final bars = _bars(tester);
    expect(bars.lines, 3);
    expect(bars.angles, [0, 0]);
  });

  testWidgets('14 icon morph: a reversal continues from the current shape', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_icon(false)));
    await tester.pumpWidget(_host(_icon(true)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final before = _bars(tester).angles[0];
    await tester.pumpWidget(_host(_icon(false)));
    await tester.pump();
    expect(_bars(tester).angles[0], closeTo(before, 0.02));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_bars(tester).angles[0], lessThan(before));
  });

  testWidgets('14 icon morph: reduced motion switches at once', (tester) async {
    await tester.pumpWidget(_host(_icon(false), reduce: true));
    await tester.pumpWidget(_host(_icon(true), reduce: true));
    await tester.pump();
    final bars = _bars(tester);
    expect(bars.lines, 2);
    expect(bars.angles[0], closeTo(math.pi / 4, 0.001));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('14 icon morph: the default morph is unchanged', (tester) async {
    await tester.pumpWidget(
      _host(const FxMorphIcon(isOpen: false, size: _size)),
    );
    await tester.pumpWidget(
      _host(const FxMorphIcon(isOpen: true, size: _size)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    // Half-way through 300ms the middle bar is still drawn, half faded.
    final bars = _bars(tester);
    expect(bars.lines, 3);
    expect(bars.angles[0], closeTo(math.pi / 8, 0.01));
  });
}
