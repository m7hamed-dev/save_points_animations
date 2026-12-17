import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

final Animatable<double> _pop = TweenSequence<double>([
  TweenSequenceItem(tween: Tween(begin: 0.35, end: 1.38), weight: 40),
  TweenSequenceItem(tween: Tween(begin: 1.38, end: 0.89), weight: 30),
  TweenSequenceItem(tween: Tween(begin: 0.89, end: 1.0), weight: 30),
]);

const Key _bellKey = ValueKey('bell');

Widget _host(
  Widget child, {
  TextDirection dir = TextDirection.rtl,
  bool reduce = false,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(
    textDirection: dir,
    child: Center(child: child),
  ),
);

Widget _bell(int count, {int swings = 0}) => FxBellSwing(
  trigger: swings,
  child: FxBadge(
    count: count,
    popScale: _pop,
    popDuration: const Duration(milliseconds: 435),
    directionalAlignment: AlignmentDirectional.topEnd,
    hideDuration: const Duration(milliseconds: 200),
    child: const SizedBox(key: _bellKey, width: 40, height: 40),
  ),
);

/// The badge's pop scale right now.
double _badgeScale(WidgetTester tester) {
  final t = tester.widget<Transform>(
    find
        .descendant(of: find.byType(FxBadge), matching: find.byType(Transform))
        .last,
  );
  return t.transform.storage[0];
}

/// The bell's rotation right now, in degrees.
double _bellDegrees(WidgetTester tester) {
  final t = tester.widget<Transform>(
    find
        .descendant(
          of: find.byType(FxBellSwing),
          matching: find.byType(Transform),
        )
        .first,
  );
  final m = t.transform.storage;
  return math.atan2(m[1], m[0]) * 180 / math.pi;
}

void main() {
  testWidgets('16 badge pop: 2 → 3 pops through 0.35, 1.38 and 0.89 and '
      'rests at 1.00 at 435ms; the number changes in the first frame', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_bell(2)));
    expect(find.text('2'), findsOneWidget);
    await tester.pumpWidget(_host(_bell(3, swings: 1)));
    expect(find.text('3'), findsOneWidget);
    expect(find.text('2'), findsNothing);
    await tester.pump();
    expect(_badgeScale(tester), closeTo(0.35, 0.01));
    await tester.pump(const Duration(milliseconds: 174)); // 40%
    expect(_badgeScale(tester), closeTo(1.38, 0.01));
    await tester.pump(const Duration(milliseconds: 131)); // 70%
    expect(_badgeScale(tester), closeTo(0.89, 0.01));
    await tester.pump(const Duration(milliseconds: 130)); // 435ms
    expect(_badgeScale(tester), closeTo(1.0, 0.001));
  });

  testWidgets('16 bell swing: 17° at 98ms, 0° at 490ms, and the hanging '
      'point never moves', (tester) async {
    await tester.pumpWidget(_host(_bell(2)));
    Offset hangingPoint() {
      final box = tester.renderObject<RenderBox>(find.byKey(_bellKey));
      return box.localToGlobal(Offset(box.size.width / 2, 0));
    }

    final pivot = hangingPoint();
    await tester.pumpWidget(_host(_bell(3, swings: 1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 98));
    expect(_bellDegrees(tester), closeTo(17, 0.5));
    expect(hangingPoint().dx, closeTo(pivot.dx, 0.01));
    expect(hangingPoint().dy, closeTo(pivot.dy, 0.01));
    await tester.pump(const Duration(milliseconds: 98)); // 196ms
    expect(_bellDegrees(tester), closeTo(-12, 0.5));
    expect(hangingPoint().dx, closeTo(pivot.dx, 0.01));
    await tester.pump(const Duration(milliseconds: 294)); // 490ms
    expect(_bellDegrees(tester), closeTo(0, 0.5));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('16 bell swing: notifications mid-swing neither restart nor '
      'stack the swing', (tester) async {
    await tester.pumpWidget(_host(_bell(2)));
    await tester.pumpWidget(_host(_bell(3, swings: 1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 98));
    await tester.pumpWidget(_host(_bell(4, swings: 2)));
    expect(find.text('4'), findsOneWidget);
    await tester.pump();
    // Still the first swing, not restarted at 0°.
    expect(_bellDegrees(tester), closeTo(17, 0.5));
    await tester.pump(const Duration(milliseconds: 392)); // 490ms
    expect(_bellDegrees(tester), closeTo(0, 0.5));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_bellDegrees(tester), 0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('16 badge pop: 99 → 100 shows 99+', (tester) async {
    await tester.pumpWidget(_host(_bell(99)));
    await tester.pumpWidget(_host(_bell(100, swings: 1)));
    expect(find.text('99+'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('99+'), findsOneWidget);
  });

  testWidgets('16 badge pop: "read all" mid-pop then a new notification '
      'shows 1 and never 3 or 0', (tester) async {
    await tester.pumpWidget(_host(_bell(2)));
    await tester.pumpWidget(_host(_bell(3, swings: 1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(_host(_bell(0, swings: 1)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('0'), findsNothing);
    await tester.pumpWidget(_host(_bell(1, swings: 2)));
    expect(find.text('1'), findsOneWidget);
    await tester.pump();
    expect(_badgeScale(tester), closeTo(0.35, 0.01));
    for (var i = 0; i < 30; i++) {
      expect(find.text('3'), findsNothing);
      expect(find.text('0'), findsNothing);
      expect(find.text('1'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 16));
    }
  });

  testWidgets('16 badge pop: "read all" shrinks the badge away in 200ms', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_bell(3)));
    await tester.pumpWidget(_host(_bell(0)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final fade = tester.widget<Opacity>(
      find.descendant(of: find.byType(FxBadge), matching: find.byType(Opacity)),
    );
    expect(fade.opacity, closeTo(0.5, 0.05));
    await tester.pump(const Duration(milliseconds: 110));
    await tester.pump();
    expect(find.text('3'), findsNothing);
    expect(find.text('0'), findsNothing);
    expect(_bellDegrees(tester), 0, reason: 'the bell does not move');
  });

  testWidgets('16 badge pop: the badge sits at the top-end corner, mirrored '
      'with the direction', (tester) async {
    await tester.pumpWidget(_host(_bell(2)));
    final bell = tester.getRect(find.byKey(_bellKey));
    expect(tester.getCenter(find.text('2')).dx, lessThan(bell.center.dx));
    await tester.pumpWidget(_host(_bell(2), dir: TextDirection.ltr));
    expect(tester.getCenter(find.text('2')).dx, greaterThan(bell.center.dx));
  });

  testWidgets('16 badge pop: reduced motion changes the number without a pop '
      'or swing', (tester) async {
    await tester.pumpWidget(_host(_bell(2), reduce: true));
    await tester.pumpWidget(_host(_bell(3, swings: 1), reduce: true));
    await tester.pump();
    expect(find.text('3'), findsOneWidget);
    expect(_badgeScale(tester), 1.0);
    expect(_bellDegrees(tester), 0);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(_host(_bell(0, swings: 1), reduce: true));
    await tester.pump();
    expect(find.text('3'), findsNothing);
  });

  testWidgets('16 badge pop: the default pop is unchanged', (tester) async {
    await tester.pumpWidget(
      _host(const FxBadge(count: 1, child: SizedBox(width: 40, height: 40))),
    );
    expect(_badgeScale(tester), closeTo(1.0, 1e-9));
    await tester.pumpWidget(
      _host(const FxBadge(count: 2, child: SizedBox(width: 40, height: 40))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    expect(_badgeScale(tester), closeTo(1.35, 0.01));
    // Removed at once when cleared.
    await tester.pumpWidget(
      _host(const FxBadge(count: 0, child: SizedBox(width: 40, height: 40))),
    );
    expect(find.text('2'), findsNothing);
  });
}
