import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/src/widgets/fx_particle_morph.dart';

const Key _key = ValueKey('morph');

class _Host extends StatefulWidget {
  const _Host({required this.changes});

  final List<bool> changes;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool morphed = false;

  void set(bool v) => setState(() => morphed = v);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FxParticleMorph(
        key: _key,
        from: '20%',
        to: 'SAVE20',
        morphed: morphed,
        semanticsFrom: 'خصم 20%',
        semanticsTo: 'الرمز SAVE20',
        onChanged: (v) {
          widget.changes.add(v);
          set(v);
        },
      ),
    );
  }
}

Widget _wrap(
  Widget child, {
  double width = 390,
  bool reduce = false,
  TextDirection direction = TextDirection.rtl,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(
    textDirection: direction,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: width, height: 400, child: child),
    ),
  ),
);

FxParticleMorphPainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.byKey(const ValueKey('fx-particle-morph-paint')),
            )
            .painter!
        as FxParticleMorphPainter;

/// Pumps until the off-screen sampling has landed.
Future<FxMorphParticles> _sampled(WidgetTester tester) async {
  for (var i = 0; i < 50 && _painter(tester).particles == null; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  final p = _painter(tester).particles;
  expect(p, isNotNull, reason: 'samples ready');
  return p!;
}

void main() {
  test('50 particle morph: alpha-mask sampling keeps inked cells only', () {
    // A 6×4 image whose left half is opaque.
    final rgba = Uint8List(6 * 4 * 4);
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 3; x++) {
        rgba[(y * 6 + x) * 4 + 3] = 255;
      }
    }
    final pts = fxSampleAlphaMask(rgba, 6, 4, 1);
    expect(pts, hasLength(12));
    expect(pts.every((p) => p.dx < 3), isTrue);
  });

  test(
    '50 particle morph: counts are balanced and mapped in x-then-y order',
    () {
      final a = [for (var i = 0; i < 7; i++) Offset(i.toDouble(), 0)];
      final b = [for (var i = 0; i < 20; i++) Offset(19 - i.toDouble(), 1)];
      final (from, to) = fxBalanceParticles(a, b);
      expect(from, hasLength(20));
      expect(to, hasLength(20));
      // Every source point is still used, evenly.
      expect(from.toSet(), a.toSet());
      for (var i = 1; i < 20; i++) {
        expect(from[i].dx, greaterThanOrEqualTo(from[i - 1].dx));
        expect(to[i].dx, greaterThan(to[i - 1].dx));
      }
    },
  );

  test('50 particle morph: delays fall in the first 16 %, paths are '
      'reversible and spiral only mid-way', () {
    final from = [for (var i = 0; i < 50; i++) Offset(i * 2.0, 10)];
    final to = [for (var i = 0; i < 50; i++) Offset(i * 2.0, 90)];
    final p = FxMorphParticles(
      from,
      to,
      size: const Size(100, 100),
      dot: 2,
      staggerWindow: 0.16,
    );
    const touch = Offset(50, 50);
    for (var i = 0; i < p.length; i++) {
      expect(p.delays[i], inInclusiveRange(0, 0.16));
      expect(p.positionAt(i, 0, touch, 1), from[i]);
      expect(p.positionAt(i, 1, touch, 1), to[i]);
      // Started by 254 ms of 1590.
      expect(p.localProgress(i, 254 / 1590), greaterThan(0));
    }
    // Mid-way the swirl moves particles off the straight line.
    final offLine = [
      for (var i = 0; i < p.length; i++)
        (p.positionAt(i, 0.5, touch, 1).dx - from[i].dx).abs(),
    ];
    expect(offLine.reduce((a, b) => a > b ? a : b), greaterThan(10));
    // Same mapping both ways: the position is a function of progress only.
    expect(p.positionAt(7, 0.4, touch, 1), p.positionAt(7, 0.4, touch, 1));
  });

  testWidgets(
    '50 particle morph: samples are balanced, stable between frames, and '
    'dense enough to read at rest',
    (tester) async {
      final changes = <bool>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes)));
      final p = await _sampled(tester);
      expect(p.from.length, p.to.length);
      expect(p.length, greaterThan(100));
      // ≥ 3 dots across the thinnest stroke: the grid step is ≤ 4 % of the
      // font size, and the font is large.
      expect(p.dot, lessThanOrEqualTo(4));
      // The rest state draws exactly the start samples.
      expect(p.positionAt(0, 0, Offset.zero, 1), p.from[0]);

      await tester.tap(find.byKey(_key));
      expect(changes, [true]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(identical(_painter(tester).particles, p), isTrue);
      await tester.pump(const Duration(milliseconds: 400));
      expect(identical(_painter(tester).particles, p), isTrue);
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.binding.hasScheduledFrame, isFalse, reason: 'at rest');
      expect(_painter(tester).progress.value, 1);
    },
  );

  testWidgets('50 particle morph: at 320 px both texts fit and stay sampled', (
    tester,
  ) async {
    final changes = <bool>[];
    await tester.pumpWidget(_wrap(_Host(changes: changes), width: 320));
    final p = await _sampled(tester);
    for (final pt in [...p.from, ...p.to]) {
      // Within the side margins, give or take one sample cell.
      expect(pt.dx, inInclusiveRange(16 - p.dot, 320 - 16 + p.dot));
    }
    expect(tester.getSize(find.byKey(_key)).width, lessThanOrEqualTo(320));
  });

  testWidgets(
    '50 particle morph: tapping the code at 800 ms reverses from the current '
    'progress to the same start points',
    (tester) async {
      final changes = <bool>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes)));
      final p = await _sampled(tester);
      await tester.tap(find.byKey(_key));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      final at800 = _painter(tester).progress.value;
      expect(at800, closeTo(800 / 1590, 0.02));
      await tester.tap(find.byKey(_key));
      expect(changes, [true, false]);
      await tester.pump();
      expect(_painter(tester).progress.value, closeTo(at800, 0.02));
      await tester.pump(const Duration(milliseconds: 820));
      expect(_painter(tester).progress.value, 0);
      expect(identical(_painter(tester).particles, p), isTrue);
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  testWidgets(
    '50 particle morph: screen readers get the text, not the particles',
    (tester) async {
      final changes = <bool>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes)));
      expect(find.bySemanticsLabel('خصم 20%'), findsOneWidget);
      await tester.tap(find.byKey(_key));
      await tester.pump();
      expect(find.bySemanticsLabel('الرمز SAVE20'), findsOneWidget);
      expect(find.bySemanticsLabel('خصم 20%'), findsNothing);
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets(
    '50 particle morph: before sampling, plain glyphs keep both rest states '
    'readable',
    (tester) async {
      final changes = <bool>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes)));
      final painter = _painter(tester);
      expect(painter.particles, isNull);
      expect(painter.fallback, isNotNull);
      expect((painter.fallback!.$1.text! as TextSpan).text, '20%');
    },
  );

  testWidgets(
    '50 particle morph: reduced motion cross-fades with no moving particles',
    (tester) async {
      final changes = <bool>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes), reduce: true));
      await _sampled(tester);
      await tester.tap(find.byKey(_key));
      await tester.pump();
      expect(_painter(tester).crossFade, isTrue);
      expect(_painter(tester).progress.value, 1, reason: 'no travel');
      await tester.pump(const Duration(milliseconds: 75));
      expect(_painter(tester).fade.value, inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 80));
      expect(_painter(tester).fade.value, 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  testWidgets('50 particle morph: leaving mid-morph is clean', (tester) async {
    final changes = <bool>[];
    await tester.pumpWidget(_wrap(_Host(changes: changes)));
    await tester.tap(find.byKey(_key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(_wrap(const SizedBox()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
