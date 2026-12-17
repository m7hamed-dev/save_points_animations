import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const Color _red = Color(0xFFE53935);
const Color _grey = Color(0xFFBDBDBD);
const double _size = 24;

Widget _host(Widget child, {bool reduce = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(
    textDirection: TextDirection.rtl,
    child: Center(child: child),
  ),
);

/// A favourite toggle wired like the scene: the label follows the state.
class _Fav extends StatefulWidget {
  const _Fav({this.initial = false});

  final bool initial;

  @override
  State<_Fav> createState() => _FavState();
}

class _FavState extends State<_Fav> {
  late bool liked = widget.initial;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FxHeartButton(
          isLiked: liked,
          onChanged: (v) => setState(() => liked = v),
          size: _size,
          burstCount: 14,
          burstDistances: const [67, 83],
          burstDuration: const Duration(milliseconds: 650),
          popScale: FxMotionSpecs.pulseScale,
          popDuration: FxMotionSpecs.pulseDuration,
          pulseOnUnlike: true,
        ),
        Text(liked ? 'في المفضّلة' : 'أضف إلى المفضّلة'),
      ],
    );
  }
}

Finder get _heart => find.byType(FxHeartButton);

double _scale(WidgetTester tester) {
  final t = tester.widget<Transform>(
    find.descendant(of: _heart, matching: find.byType(Transform)),
  );
  return t.transform.storage[0];
}

/// Centers of the particles painted right now, relative to the heart.
List<Offset> _particles(WidgetTester tester) {
  final centers = <Offset>[];
  final box = tester.renderObject<RenderBox>(_heart);
  expect(
    box,
    paints..everything((method, args) {
      if (method == #drawCircle) centers.add(args[0] as Offset);
      return true;
    }),
  );
  final c = box.size.center(Offset.zero);
  return [for (final p in centers) p - c];
}

void main() {
  testWidgets('11 heart burst: like fills, pulses through 1.13 and emits '
      '14 particles that land 67–83px out, then vanish', (tester) async {
    await tester.pumpWidget(_host(const _Fav()));
    expect(_heart, paints..path(color: _grey));

    await tester.tap(_heart);
    await tester.pump(); // first frame: the heart is already filled
    expect(_heart, paints..path(color: _red));
    expect(find.text('في المفضّلة'), findsOneWidget);
    expect(_scale(tester), closeTo(0.72, 0.01));

    await tester.pump(const Duration(milliseconds: 100));
    expect(_particles(tester), hasLength(14));
    // Evenly spread: 360° / 14 between neighbours.
    final angles = [for (final p in _particles(tester)) math.atan2(p.dy, p.dx)]
      ..sort();
    expect(angles[1] - angles[0], closeTo(2 * math.pi / 14, 0.01));

    await tester.pump(const Duration(milliseconds: 109)); // 209ms
    expect(_scale(tester), closeTo(1.13, 0.01));

    await tester.pump(const Duration(milliseconds: 151)); // 360ms
    expect(_scale(tester), closeTo(1.0, 0.01));

    await tester.pump(const Duration(milliseconds: 280)); // 640ms
    final late = _particles(tester);
    expect(late, hasLength(14));
    for (final p in late) {
      expect(p.distance, inInclusiveRange(66, 84));
    }
    expect(
      late.map((p) => p.distance.round()).toSet(),
      containsAll(<int>[67, 83]),
    );

    await tester.pump(const Duration(milliseconds: 16)); // past 650ms
    expect(_particles(tester), isEmpty);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('11 heart burst: two taps 100ms apart end un-liked and empty', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const _Fav()));
    await tester.tap(_heart);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(_heart);
    await tester.pump();
    // The heart and label follow the last tap at once…
    expect(_heart, paints..path(color: _grey));
    expect(find.text('أضف إلى المفضّلة'), findsOneWidget);
    expect(
      tester.getSemantics(_heart),
      isSemantics(isButton: true, hasToggledState: true, isToggled: false),
    );
    // …while the particles in flight finish their path.
    await tester.pump(const Duration(milliseconds: 100));
    expect(_particles(tester), hasLength(14));
    await tester.pump(const Duration(milliseconds: 500));
    expect(_particles(tester), isEmpty);
    expect(_heart, paints..path(color: _grey));
  });

  testWidgets('11 heart burst: un-liking pulses without particles', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const _Fav(initial: true)));
    await tester.tap(_heart);
    await tester.pump();
    var minScale = _scale(tester);
    var maxScale = _scale(tester);
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_particles(tester), isEmpty);
      minScale = math.min(minScale, _scale(tester));
      maxScale = math.max(maxScale, _scale(tester));
    }
    expect(minScale, closeTo(0.72, 0.01));
    expect(maxScale, greaterThan(1.1));
    expect(_scale(tester), closeTo(1.0, 0.01));
    expect(_heart, paints..path(color: _grey));
  });

  testWidgets('11 heart burst: rapid likes keep at most two bursts', (
    tester,
  ) async {
    var liked = false;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => FxHeartButton(
            isLiked: liked,
            onChanged: (v) => setState(() => liked = v),
            burstCount: 14,
            burstDistances: const [67, 83],
            burstDuration: const Duration(milliseconds: 650),
          ),
        ),
      ),
    );
    // like, unlike, like, unlike, like: three bursts started.
    for (var i = 0; i < 5; i++) {
      await tester.tap(_heart);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(_particles(tester).length, lessThanOrEqualTo(28));
    expect(_particles(tester).length, 28);
    await tester.pump(const Duration(milliseconds: 700));
    expect(_particles(tester), isEmpty);
  });

  testWidgets('11 heart burst: reduced motion fills at once, no pulse or '
      'particles', (tester) async {
    await tester.pumpWidget(_host(const _Fav(), reduce: true));
    await tester.tap(_heart);
    await tester.pump();
    expect(_heart, paints..path(color: _red));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(_scale(tester), 1.0);
      expect(_particles(tester), isEmpty);
    }
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('11 heart burst: leaving the screen mid-burst is clean', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const _Fav()));
    await tester.tap(_heart);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpWidget(_host(const SizedBox()));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('11 heart burst: the default burst is unchanged (8 dots)', (
    tester,
  ) async {
    var liked = false;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => FxHeartButton(
            isLiked: liked,
            onChanged: (v) => setState(() => liked = v),
          ),
        ),
      ),
    );
    await tester.tap(_heart);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final dots = _particles(tester);
    expect(dots, hasLength(8));
    // Half-way through 600ms, half-way to the button's edge (57.6 / 2 / 2).
    for (final p in dots) {
      expect(p.distance, closeTo(32 * 1.8 / 2 * 0.5, 0.5));
    }
    // Un-liking does not pop by default.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(_heart);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_scale(tester), 1.0);
  });
}
