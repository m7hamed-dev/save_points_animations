import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g3_probe.dart';

const _codes = ['HELLO10', 'SAVE20'];
const _labels = ['10%', '20%'];
const _palettes = [
  [Color(0xFFC2185B), Color(0xFFD84315)],
  [Color(0xFF283593), Color(0xFF00695C)],
];

Widget _morph(int index, {bool reduce = false}) => g3Host(
  reduceMotion: reduce,
  Center(
    child: FxLiquidMorph(
      index: index,
      palettes: _palettes,
      childBuilder: (context, i) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [Text(_codes[i]), Text(_labels[i])],
      ),
    ),
  ),
);

Matrix4 _blob(WidgetTester tester) => tester
    .widget<Transform>(
      find
          .descendant(
            of: find.byType(FxLiquidMorph),
            matching: find.byType(Transform),
          )
          .first,
    )
    .transform;

Object _painter(WidgetTester tester) => tester
    .widget<CustomPaint>(
      find
          .descendant(
            of: find.byType(FxLiquidMorph),
            matching: find.byType(CustomPaint),
          )
          .first,
    )
    .painter!;

double _skewDeg(Matrix4 m) =>
    math.atan(m.entry(0, 1) / m.entry(0, 0)) * 180 / math.pi;

void main() {
  testWidgets('24 liquid morph: passes 0.87×1.14, 1.20×0.80, 0.95×1.08 in '
      'order and settles at 1050ms', (tester) async {
    await tester.pumpWidget(_morph(0));
    await tester.pumpWidget(_morph(1));
    expect(_blob(tester).entry(0, 0), closeTo(1, 0.01), reason: 'starts flat');
    await tester.pump(const Duration(milliseconds: 210));
    var m = _blob(tester);
    expect(m.entry(0, 0), closeTo(0.87, 0.01));
    expect(m.entry(1, 1), closeTo(1.14, 0.01));
    expect(_skewDeg(m), closeTo(-9, 0.5));
    await tester.pump(const Duration(milliseconds: 260)); // 470
    m = _blob(tester);
    expect(m.entry(0, 0), closeTo(1.20, 0.01));
    expect(m.entry(1, 1), closeTo(0.80, 0.01));
    expect(_skewDeg(m), closeTo(7, 0.5));
    await tester.pump(const Duration(milliseconds: 260)); // 730
    m = _blob(tester);
    expect(m.entry(0, 0), closeTo(0.95, 0.01));
    expect(m.entry(1, 1), closeTo(1.08, 0.01));
    expect(_skewDeg(m), closeTo(0, 0.5));
    await tester.pump(const Duration(milliseconds: 320)); // 1050
    m = _blob(tester);
    expect(m.entry(0, 0), closeTo(1, 0.01));
    expect(m.entry(1, 1), closeTo(1, 0.01));
    expect(_skewDeg(m), closeTo(0, 0.5));
    await tester.pumpAndSettle();
  });

  testWidgets('24 liquid morph: new content starts at 230ms, the color is '
      'done at 870ms', (tester) async {
    await tester.pumpWidget(_morph(0));
    await tester.pumpWidget(_morph(1));
    await tester.pump(const Duration(milliseconds: 220));
    expect(g3Opacity(tester, find.text('SAVE20')), closeTo(0, 0.01));
    expect(g3Opacity(tester, find.text('HELLO10')), lessThan(0.1));
    await tester.pump(const Duration(milliseconds: 80)); // 300
    expect(g3Opacity(tester, find.text('SAVE20')), greaterThan(0.05));
    expect(find.text('HELLO10'), findsNothing, reason: 'old text is gone');
    await tester.pump(const Duration(milliseconds: 560)); // 860
    final colors = (_painter(tester) as dynamic).colors as List<Color>;
    expect(colors.first, isNot(_palettes[1].first));
    await tester.pump(const Duration(milliseconds: 10)); // 870
    final done = (_painter(tester) as dynamic).colors as List<Color>;
    expect(done.first, _palettes[1].first);
    expect(done.last, _palettes[1].last);
    await tester.pumpAndSettle();
    expect(find.text('20%'), findsOneWidget);
    expect(g3Opacity(tester, find.text('20%')), 1);
  });

  testWidgets('24 liquid morph: content stays centered, outside the stretch', (
    tester,
  ) async {
    await tester.pumpWidget(_morph(0));
    final center = tester.getCenter(find.byType(FxLiquidMorph));
    await tester.pumpWidget(_morph(1));
    for (var t = 0; t < 1100; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      final text = find.text('SAVE20');
      final m = g3Transform(tester, text);
      expect(m.entry(0, 1), 0, reason: 'no skew on the content');
    }
    expect(
      tester.getCenter(find.byType(FxLiquidMorph)).dx,
      closeTo(center.dx, 0.5),
    );
  });

  testWidgets('24 liquid morph: five switches 300ms apart keep the outline '
      'closed and end on SAVE20 at 20%', (tester) async {
    var index = 0;
    await tester.pumpWidget(_morph(index));
    for (var i = 0; i < 5; i++) {
      index = 1 - index;
      await tester.pumpWidget(_morph(index));
      for (var t = 0; t < 300; t += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        final radii = (_painter(tester) as dynamic).radii as List<double>;
        expect(radii.length, greaterThanOrEqualTo(6));
        expect(radii.every((r) => r > 0.5 && r.isFinite), isTrue);
        final m = _blob(tester);
        expect(m.entry(0, 0), inInclusiveRange(0.8, 1.25));
        expect(m.entry(1, 1), inInclusiveRange(0.75, 1.2));
      }
    }
    await tester.pumpAndSettle();
    expect(index, 1);
    expect(find.text('SAVE20'), findsOneWidget);
    expect(find.text('20%'), findsOneWidget);
    expect(find.text('HELLO10'), findsNothing);
    expect(_blob(tester).entry(0, 0), closeTo(1, 0.001));
  });

  testWidgets('24 liquid morph: reduced motion has no stretch or skew, only '
      'a 150ms fade', (tester) async {
    await tester.pumpWidget(_morph(0, reduce: true));
    await tester.pumpWidget(_morph(1, reduce: true));
    for (var t = 0; t < 160; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      final m = _blob(tester);
      expect(m.entry(0, 0), 1);
      expect(m.entry(1, 1), 1);
      expect(m.entry(0, 1), 0);
    }
    expect(g3Opacity(tester, find.text('SAVE20')), 1);
    expect(tester.binding.transientCallbackCount, 0);
  });

  test('24 liquid morph: every outline has ≥6 positive control points', () {
    for (var i = 0; i < 10; i++) {
      final r = FxLiquidMorph.contourFor(i);
      expect(r.length, greaterThanOrEqualTo(6));
      expect(r.every((v) => v >= 0.9 && v <= 1.0), isTrue);
    }
    expect(FxLiquidMorph.contourFor(0), isNot(FxLiquidMorph.contourFor(1)));
  });

  testWidgets('24 liquid morph: leaving mid-morph disposes cleanly', (
    tester,
  ) async {
    await tester.pumpWidget(_morph(0));
    await tester.pumpWidget(_morph(1));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
