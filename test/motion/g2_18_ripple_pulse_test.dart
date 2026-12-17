import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const double _pin = 40;
const Color _accent = Color(0xFF00897B);

Widget _host(int trigger, {bool reduce = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(
    textDirection: TextDirection.rtl,
    child: Center(
      child: FxRippleBurst(
        trigger: trigger,
        color: _accent,
        child: const SizedBox(width: _pin, height: _pin),
      ),
    ),
  ),
);

/// The rings painted right now: (diameter as a multiple of the pin, alpha).
List<(double, double)> _rings(WidgetTester tester) {
  final rings = <(double, double)>[];
  final paint = find.descendant(
    of: find.byType(FxRippleBurst),
    matching: find.byType(CustomPaint),
  );
  expect(
    tester.renderObject(paint),
    paints..everything((method, args) {
      if (method == #drawCircle) {
        final radius = args[1] as double;
        final p = args[2] as Paint;
        rings.add((radius * 2 / _pin, p.color.a));
      }
      return true;
    }),
  );
  return rings;
}

/// Exactly one ring, just started: 0.94 × the pin at 85% opacity.
void _expectFreshRing(WidgetTester tester) {
  final rings = _rings(tester);
  expect(rings, hasLength(1));
  expect(rings.single.$1, closeTo(0.94, 0.001));
  expect(rings.single.$2, closeTo(0.85, 0.001));
}

void main() {
  testWidgets('18 ripple pulse: three rings start at 0, 195 and 390ms; the '
      'first reaches 2.38 and fades out at 1080ms; none are left at 1470ms', (
    tester,
  ) async {
    await tester.pumpWidget(_host(0));
    expect(_rings(tester), isEmpty);
    await tester.pumpWidget(_host(1));
    await tester.pump();
    _expectFreshRing(tester);
    await tester.pump(const Duration(milliseconds: 194));
    expect(_rings(tester), hasLength(1));
    await tester.pump(const Duration(milliseconds: 1)); // 195ms
    expect(_rings(tester), hasLength(2));
    await tester.pump(const Duration(milliseconds: 194)); // 389ms
    expect(_rings(tester), hasLength(2));
    await tester.pump(const Duration(milliseconds: 1)); // 390ms
    expect(_rings(tester), hasLength(3));

    await tester.pump(const Duration(milliseconds: 689)); // 1079ms
    final first = _rings(tester).first;
    expect(first.$1, closeTo(2.38, 0.01));
    expect(first.$2, closeTo(0, 0.01));
    await tester.pump(const Duration(milliseconds: 1)); // 1080ms
    expect(_rings(tester), hasLength(2));

    await tester.pump(const Duration(milliseconds: 389)); // 1469ms
    expect(_rings(tester), hasLength(1));
    await tester.pump(const Duration(milliseconds: 1)); // 1470ms
    expect(_rings(tester), isEmpty);
  });

  testWidgets('18 ripple pulse: opacity fades linearly', (tester) async {
    await tester.pumpWidget(_host(0));
    await tester.pumpWidget(_host(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 540));
    expect(_rings(tester).first.$2, closeTo(0.85 / 2, 0.005));
  });

  testWidgets('18 ripple pulse: selecting again at 300ms clears the rings '
      'and starts one new set', (tester) async {
    await tester.pumpWidget(_host(0));
    await tester.pumpWidget(_host(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_rings(tester), hasLength(2));
    await tester.pumpWidget(_host(2));
    await tester.pump();
    _expectFreshRing(tester);
    for (var t = 0; t < 1470; t += 30) {
      expect(_rings(tester).length, lessThanOrEqualTo(3));
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(_rings(tester), isEmpty);
  });

  testWidgets('18 ripple pulse: reduced motion draws no rings', (tester) async {
    await tester.pumpWidget(_host(0, reduce: true));
    await tester.pumpWidget(_host(1, reduce: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_rings(tester), isEmpty);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('18 ripple pulse: leaving mid-burst is clean', (tester) async {
    await tester.pumpWidget(_host(0));
    await tester.pumpWidget(_host(1));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
