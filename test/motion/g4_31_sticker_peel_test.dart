import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g4_support.dart';

const Size _card = Size(300, 180);
final double _diag = math.sqrt(300 * 300 + 180 * 180);

/// From the top-right corner toward the bottom-left one.
final Offset _u = const Offset(-300, 180) / _diag;

class _Counts {
  int revealed = 0;
  int covered = 0;
}

Future<_Counts> _pump(
  WidgetTester tester, {
  FxStickerPeelController? controller,
  TextDirection dir = TextDirection.ltr,
  bool reduce = false,
}) async {
  final counts = _Counts();
  await tester.pumpWidget(
    g4Host(
      SizedBox.fromSize(
        size: _card,
        child: FxStickerPeel(
          controller: controller,
          onRevealed: () => counts.revealed++,
          onCovered: () => counts.covered++,
          cover: g4Box('cover', color: const Color(0xFFFFC857)),
          child: const Center(child: Text('PICK30')),
        ),
      ),
      dir: dir,
      reduce: reduce,
    ),
  );
  return counts;
}

Offset _topLeft(WidgetTester tester) =>
    tester.getTopLeft(find.byType(FxStickerPeel));

/// Whether the sticker still lies flat at [s] pixels along the diagonal.
bool _flatAt(WidgetTester tester, double s) {
  final clip = tester.widget<ClipPath>(
    find.descendant(
      of: find.byType(FxStickerPeel),
      matching: find.byType(ClipPath),
    ),
  );
  final path = clip.clipper!.getClip(_card);
  return path.contains(const Offset(300, 0) + _u * s);
}

/// The peel 0–1, read back from where the fold cuts the diagonal (the
/// corner tip of 28 px is lifted at rest).
double _peel(WidgetTester tester) {
  var lo = 0.0;
  var hi = _diag;
  if (_flatAt(tester, 0.5)) return -1;
  if (!_flatAt(tester, _diag - 0.5)) return 1;
  for (var i = 0; i < 40; i++) {
    final mid = (lo + hi) / 2;
    if (_flatAt(tester, mid)) {
      hi = mid;
    } else {
      lo = mid;
    }
  }
  const tip = 28.0;
  return ((lo - tip) / (_diag - tip)).clamp(0.0, 1.0);
}

/// Drags from near the corner by [p] of the diagonal along it.
Future<TestGesture> _peelBy(
  WidgetTester tester,
  double p, {
  Offset from = const Offset(290, 10),
}) async {
  final g = await tester.startGesture(_topLeft(tester) + from);
  for (var i = 0; i < 4; i++) {
    await g.moveBy(_u * (p * _diag / 4));
    await tester.pump();
  }
  return g;
}

void main() {
  testWidgets('31 sticker peel: release at p = 0.20 falls back in 392ms and '
      'the reward never moves', (tester) async {
    final counts = await _pump(tester);
    final reward = tester.getRect(find.text('PICK30'));
    expect(_peel(tester), closeTo(0, 0.001));

    final g = await _peelBy(tester, 0.2);
    expect(_peel(tester), closeTo(0.2, 0.005));
    expect(tester.getRect(find.text('PICK30')), reward);

    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 391));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
    expect(_peel(tester), closeTo(0, 0.001));
    expect(tester.getRect(find.text('PICK30')), reward);
    expect(counts.revealed, 0);
  });

  testWidgets('31 sticker peel: release at p = 0.40 completes in 616ms and '
      'reveals once; the fold follows the finger', (tester) async {
    final counts = await _pump(tester);
    final g = await tester.startGesture(
      _topLeft(tester) + const Offset(290, 10),
    );
    await g.moveBy(_u * (0.3 * _diag));
    await tester.pump();
    expect(_peel(tester), closeTo(0.3, 0.005));
    await g.moveBy(_u * (0.2 * _diag));
    await tester.pump();
    expect(_peel(tester), closeTo(0.5, 0.005));
    // Reversing pulls the fold back with the finger.
    await g.moveBy(_u * (-0.1 * _diag));
    await tester.pump();
    expect(_peel(tester), closeTo(0.4, 0.005));

    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 615));
    expect(counts.revealed, 0);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
    expect(counts.revealed, 1);
    expect(_peel(tester), 1);
  });

  testWidgets('31 sticker peel: a revealed sticker dragged back to 0.80 stays '
      'revealed, to 0.70 it covers', (tester) async {
    final controller = FxStickerPeelController();
    final counts = await _pump(tester, controller: controller);
    controller.reveal();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 841));
    expect(controller.isRevealed, isTrue);
    expect(counts.revealed, 1);

    var g = await _peelBy(tester, -0.2, from: const Offset(150, 90));
    expect(_peel(tester), closeTo(0.8, 0.005));
    await g.up();
    await tester.pumpAndSettle();
    expect(controller.isRevealed, isTrue);
    expect(counts.covered, 0);

    g = await _peelBy(tester, -0.3, from: const Offset(150, 90));
    expect(_peel(tester), closeTo(0.7, 0.005));
    await g.up();
    await tester.pumpAndSettle();
    expect(controller.isRevealed, isFalse);
    expect(counts.covered, 1);
    expect(_peel(tester), closeTo(0, 0.001));
  });

  testWidgets('31 sticker peel: a tap on the revealed card covers it in '
      '840ms', (tester) async {
    final controller = FxStickerPeelController();
    final counts = await _pump(tester, controller: controller);
    controller.reveal();
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FxStickerPeel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 839));
    expect(counts.covered, 0);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2));
    expect(counts.covered, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('31 sticker peel: a touch mid-settle holds the fold; the '
      'threshold follows the state it settled from', (tester) async {
    final counts = await _pump(tester);
    final g = await _peelBy(tester, 0.4);
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final moving = _peel(tester);
    expect(moving, greaterThan(0.4));

    // Touch: the fold stops where it is.
    final hold = await tester.startGesture(
      _topLeft(tester) + const Offset(200, 60),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(_peel(tester), closeTo(moving, 0.001));

    // Push it back to ~0.2: from the covered state that falls back.
    for (var i = 0; i < 4; i++) {
      await hold.moveBy(_u * (-(moving - 0.2) * _diag / 4));
      await tester.pump();
    }
    expect(_peel(tester), closeTo(0.2, 0.01));
    await hold.up();
    await tester.pumpAndSettle();
    expect(_peel(tester), closeTo(0, 0.001));
    expect(counts.revealed, 0);
  });

  testWidgets('31 sticker peel: reduced motion keeps the thresholds and '
      'fades instead of folding', (tester) async {
    final counts = await _pump(tester, reduce: true);
    var g = await _peelBy(tester, 0.2);
    // Tracking the finger is not motion: the fold still follows it.
    expect(_peel(tester), closeTo(0.2, 0.005));
    await g.up();
    await tester.pump();
    expect(_peel(tester), closeTo(0, 0.001));
    await tester.pump(const Duration(milliseconds: 151));
    expect(counts.revealed, 0);

    g = await _peelBy(tester, 0.3);
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 151));
    await tester.pump();
    expect(counts.revealed, 1);
    expect(_peel(tester), 1);
  });

  testWidgets('31 sticker peel: the reward is hidden from screen readers '
      'until revealed, and Enter reveals it', (tester) async {
    final handle = tester.ensureSemantics();
    final counts = await _pump(tester);
    expect(find.semantics.byLabel('PICK30'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Reveal')), findsOneWidget);

    Focus.of(tester.element(find.text('cover'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(counts.revealed, 1);
    expect(find.semantics.byLabel('PICK30'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Cover again')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('31 sticker peel: RTL keeps the corner at the top right', (
    tester,
  ) async {
    final counts = await _pump(tester, dir: TextDirection.rtl);
    expect(_flatAt(tester, 10), isFalse, reason: 'tip lifted at top right');
    final g = await _peelBy(tester, 0.4);
    await g.up();
    await tester.pumpAndSettle();
    expect(counts.revealed, 1);
  });

  testWidgets('31 sticker peel: leaving mid-settle is clean', (tester) async {
    final counts = await _pump(tester);
    final g = await _peelBy(tester, 0.4);
    await g.up();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(counts.revealed, 0);
  });
}
