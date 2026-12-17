import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g3_probe.dart';

// Card 21 is built from the existing `.animate(target: …)` chain: these tests
// pin the chain configuration the gallery scene uses.
Widget _code(bool revealed, {bool reduce = false}) => g3Host(
  reduceMotion: reduce,
  Center(
    child: const Text('SAVE20', textDirection: TextDirection.ltr)
        .animate(
          target: revealed ? 1 : 0,
          duration: const Duration(milliseconds: 630),
          curve: FxCurves.glide,
        )
        .blur(begin: 9, end: 0)
        .fade(begin: 0.65, end: 1)
        .scale(begin: 1.12, end: 1),
  ),
);

void main() {
  final code = find.text('SAVE20');

  testWidgets('21 blur reveal: hidden state is blurred, 0.65 opacity, 1.12', (
    tester,
  ) async {
    await tester.pumpWidget(_code(false));
    expect(g3Blurred(tester, code), isTrue);
    expect(g3Opacity(tester, code), closeTo(0.65, 0.01));
    expect(g3ScaleX(g3Transform(tester, code)), closeTo(1.12, 0.01));
  });

  testWidgets('21 blur reveal: at 630ms blur 0, opacity 1, scale 1', (
    tester,
  ) async {
    await tester.pumpWidget(_code(false));
    await tester.pumpWidget(_code(true));
    await tester.pump(const Duration(milliseconds: 315));
    expect(g3Blurred(tester, code), isTrue, reason: 'still mid-reveal');
    await tester.pump(const Duration(milliseconds: 316));
    expect(g3Blurred(tester, code), isFalse);
    expect(g3Opacity(tester, code), closeTo(1, 0.01));
    expect(g3ScaleX(g3Transform(tester, code)), closeTo(1, 0.01));
  });

  testWidgets('21 blur reveal: hiding at 315ms reverses from the mid value', (
    tester,
  ) async {
    await tester.pumpWidget(_code(false));
    await tester.pumpWidget(_code(true));
    await tester.pump(const Duration(milliseconds: 315));
    final mid = g3Opacity(tester, code);
    expect(mid, greaterThan(0.66));
    expect(mid, lessThan(0.99));
    await tester.pumpWidget(_code(false));
    await tester.pump(const Duration(milliseconds: 16));
    final next = g3Opacity(tester, code);
    expect((next - mid).abs(), lessThan(0.05), reason: 'no jump');
    expect(next, lessThanOrEqualTo(mid), reason: 'now heading back');
    expect(g3Blurred(tester, code), isTrue);
    // Returning takes time proportional to the distance left (< 630ms).
    await tester.pump(const Duration(milliseconds: 630));
    expect(g3Opacity(tester, code), closeTo(0.65, 0.01));
  });

  testWidgets('21 blur reveal: reduced motion shows the end state at once', (
    tester,
  ) async {
    Widget host(bool r) => _code(r, reduce: true);
    await tester.pumpWidget(host(false));
    await tester.pumpWidget(host(true));
    await tester.pump();
    expect(g3Blurred(tester, code), isFalse);
    expect(g3Opacity(tester, code), closeTo(1, 0.01));
  });
}
