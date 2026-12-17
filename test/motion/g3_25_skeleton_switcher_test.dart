import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g3_probe.dart';

Widget _switcher({
  required bool loading,
  Object? error,
  bool reduce = false,
  VoidCallback? onRevealEnd,
  int batch = 0,
}) => g3Host(
  reduceMotion: reduce,
  SingleChildScrollView(
    child: FxSkeletonSwitcher(
      loading: loading,
      error: error,
      itemCount: 3,
      loadingLabel: 'Loading offers',
      onRevealEnd: onRevealEnd,
      itemBuilder: (context, i) =>
          SizedBox(height: 60, child: Text('offer $batch-$i')),
      skeletonBuilder: (context, i) => const FxSkeleton(
        height: 60,
        shimmerDuration: Duration(milliseconds: 1100),
        directional: true,
      ),
      errorBuilder: (context, e) => const Text('failed'),
    ),
  ),
);

void main() {
  final skeleton = find.byType(FxSkeleton);

  testWidgets('25 skeleton: an instant response (≤150ms) never shows a '
      'skeleton, rows refresh with a light fade', (tester) async {
    await tester.pumpWidget(_switcher(loading: false));
    await tester.pumpWidget(_switcher(loading: true));
    for (var t = 0; t < 140; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
      expect(skeleton, findsNothing);
    }
    await tester.pumpWidget(_switcher(loading: false, batch: 1));
    expect(g3Opacity(tester, find.text('offer 1-0')), lessThan(0.05));
    for (var t = 0; t < 400; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(skeleton, findsNothing);
    }
    expect(g3Opacity(tester, find.text('offer 1-0')), 1);
  });

  testWidgets('25 skeleton: after the guard, skeletons of the same size; '
      'the shimmer repeats every 1100ms', (tester) async {
    await tester.pumpWidget(_switcher(loading: false));
    final rowSize = tester.getSize(find.text('offer 0-0').first);
    await tester.pumpWidget(_switcher(loading: true));
    await tester.pump(const Duration(milliseconds: 149));
    expect(skeleton, findsNothing);
    await tester.pump(const Duration(milliseconds: 2));
    expect(skeleton, findsNWidgets(3));
    expect(tester.getSize(skeleton.first).height, rowSize.height);
    // The loop starts on the next frame; the band is off the block exactly
    // at each 1100ms boundary and on it in between.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(find.byType(ShaderMask), findsNWidgets(3), reason: 'mid-sweep');
    await tester.pump(const Duration(milliseconds: 550)); // 1100
    expect(find.byType(ShaderMask), findsNothing, reason: 'cycle boundary');
    await tester.pump(const Duration(milliseconds: 550)); // 1650
    expect(find.byType(ShaderMask), findsNWidgets(3));
    await tester.pump(const Duration(milliseconds: 550)); // 2200
    expect(find.byType(ShaderMask), findsNothing, reason: 'cycle boundary');
    await tester.pumpWidget(_switcher(loading: false));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('25 skeleton: rows reveal at 0, 75 and 150ms, each settles '
      '450ms later; no ticker runs after 600ms', (tester) async {
    var ended = 0;
    await tester.pumpWidget(_switcher(loading: true));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpWidget(
      _switcher(loading: false, batch: 1, onRevealEnd: () => ended++),
    );
    double row(int i) => g3Opacity(tester, find.text('offer 1-$i'));
    expect(row(0), closeTo(0.3, 0.01));
    expect(g3Blurred(tester, find.text('offer 1-0')), isTrue);
    await tester.pump(const Duration(milliseconds: 70));
    expect(row(0), greaterThan(0.3));
    expect(row(1), closeTo(0.3, 0.01), reason: 'row 2 waits until 75ms');
    await tester.pump(const Duration(milliseconds: 10)); // 80
    expect(row(1), greaterThan(0.3));
    expect(row(2), closeTo(0.3, 0.01), reason: 'row 3 waits until 150ms');
    await tester.pump(const Duration(milliseconds: 75)); // 155
    expect(row(2), greaterThan(0.3));
    await tester.pump(const Duration(milliseconds: 296)); // 451
    expect(row(0), 1, reason: 'row 1 settled at 450ms');
    expect(row(2), lessThan(1));
    await tester.pump(const Duration(milliseconds: 150)); // 601
    expect(row(2), 1);
    expect(skeleton, findsNothing);
    expect(ended, 1);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('25 skeleton: a shown skeleton stays at least 300ms', (
    tester,
  ) async {
    await tester.pumpWidget(_switcher(loading: false));
    await tester.pumpWidget(_switcher(loading: true));
    await tester.pump(const Duration(milliseconds: 160)); // shown at 150
    await tester.pumpWidget(_switcher(loading: false, batch: 1));
    await tester.pump(const Duration(milliseconds: 200)); // 360 < 450
    expect(skeleton, findsNWidgets(3));
    expect(find.text('offer 1-0'), findsNothing);
    await tester.pump(const Duration(milliseconds: 100)); // 460
    expect(find.text('offer 1-0'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(skeleton, findsNothing);
  });

  testWidgets('25 skeleton: a failure stops the shimmer in the same frame '
      'and shows the error', (tester) async {
    await tester.pumpWidget(_switcher(loading: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ShaderMask), findsWidgets);
    await tester.pumpWidget(_switcher(loading: false, error: 'boom'));
    expect(skeleton, findsNothing);
    expect(find.byType(ShaderMask), findsNothing);
    expect(find.text('failed'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('25 skeleton: one live region while loading, skeletons are '
      'hidden from screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_switcher(loading: true));
    expect(find.bySemanticsLabel('Loading offers'), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel('Loading offers'));
    expect(node.flagsCollection.isLiveRegion, isTrue);
    await tester.pumpWidget(_switcher(loading: false));
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Loading offers'), findsNothing);
    handle.dispose();
  });

  testWidgets('25 skeleton: reduced motion — static skeleton, all rows fade '
      'in together', (tester) async {
    await tester.pumpWidget(_switcher(loading: true, reduce: true));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ShaderMask), findsNothing, reason: 'no shimmer');
    await tester.pumpWidget(_switcher(loading: false, reduce: true));
    await tester.pump(const Duration(milliseconds: 75));
    final a = g3Opacity(tester, find.text('offer 0-0'));
    final c = g3Opacity(tester, find.text('offer 0-2'));
    expect(a, greaterThan(0));
    expect(a, lessThan(1));
    expect(c, closeTo(a, 0.001), reason: 'no stagger');
    expect(g3Blurred(tester, find.text('offer 0-0')), isFalse);
    await tester.pump(const Duration(milliseconds: 80));
    expect(g3Opacity(tester, find.text('offer 0-2')), 1);
  });

  testWidgets('25 skeleton: leaving mid-load leaves no timer or ticker', (
    tester,
  ) async {
    await tester.pumpWidget(_switcher(loading: false));
    await tester.pumpWidget(_switcher(loading: true));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('25 FxSkeleton: default shimmer is unchanged (no duration, '
      'left-to-right)', (tester) async {
    await tester.pumpWidget(
      g3Host(const Center(child: FxSkeleton(width: 100))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(FxSkeleton), findsOneWidget);
    final s = tester.widget<FxSkeleton>(find.byType(FxSkeleton));
    expect(s.shimmerDuration, isNull);
    expect(s.directional, isFalse);
  });
}
