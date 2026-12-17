import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g4_support.dart';

class _Card {
  _Card(this.controller);

  final FxScratchCardController controller;
  int revealed = 0;
}

Future<_Card> _pump(
  WidgetTester tester, {
  double? threshold = 0.46,
  bool reduce = false,
  TextDirection dir = TextDirection.ltr,
}) async {
  final card = _Card(FxScratchCardController());
  await tester.pumpWidget(
    g4Host(
      SizedBox(
        width: 200,
        height: 110,
        child: FxScratchCard(
          controller: card.controller,
          revealThreshold: threshold,
          // fadeDuration (280ms) and autoScratchDuration (1240ms) are the
          // defaults.
          semanticsLabel: 'Scratch card, use the reveal button',
          onRevealed: () => card.revealed++,
          child: const Center(child: Text('OUD25')),
        ),
      ),
      reduce: reduce,
      dir: dir,
    ),
  );
  return card;
}

/// A mouse stroke (tiny drag slop) across the card at height [y], from [x0]
/// to [x1] in card coordinates.
Future<void> _stroke(
  WidgetTester tester,
  double y, {
  double x0 = 1,
  double x1 = 199,
}) async {
  final origin = tester.getTopLeft(find.byType(FxScratchCard));
  final g = await tester.startGesture(
    origin + Offset(x0, y),
    kind: PointerDeviceKind.mouse,
  );
  const steps = 20;
  for (var i = 1; i <= steps; i++) {
    await g.moveTo(origin + Offset(x0 + (x1 - x0) * i / steps, y));
  }
  await g.up();
  await tester.pump();
}

void main() {
  testWidgets('35 scratch to reveal: scratching the same spot 10 times '
      'counts once', (tester) async {
    final card = await _pump(tester);
    await _stroke(tester, 20, x0: 20, x1: 120);
    final once = card.controller.clearedFraction;
    expect(once, greaterThan(0.05));
    for (var i = 0; i < 9; i++) {
      await _stroke(tester, 20, x0: 20, x1: 120);
    }
    expect(card.controller.clearedFraction, once);
  });

  testWidgets('35 scratch to reveal: lifting past 46% fades the rest in '
      '280ms and reveals once', (tester) async {
    final handle = tester.ensureSemantics();
    final card = await _pump(tester);
    expect(find.semantics.byLabel('OUD25'), findsNothing);
    await _stroke(tester, 14);
    expect(card.controller.clearedFraction, lessThan(0.46));
    expect(card.revealed, 0);
    await _stroke(tester, 42);
    expect(card.controller.clearedFraction, greaterThan(0.46));
    expect(card.revealed, 1);
    await tester.pump(const Duration(milliseconds: 278));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 3));
    expect(tester.hasRunningAnimations, isFalse);
    expect(card.controller.isRevealed, isTrue);
    expect(find.semantics.byLabel('OUD25'), findsOneWidget);

    // Revealed: more scratching changes nothing.
    await _stroke(tester, 90);
    expect(card.revealed, 1);
    handle.dispose();
  });

  testWidgets('35 scratch to reveal: lifting at about 40% keeps the cover', (
    tester,
  ) async {
    final card = await _pump(tester);
    await _stroke(tester, 14);
    await _stroke(tester, 30);
    expect(card.controller.clearedFraction, inExclusiveRange(0.3, 0.46));
    await tester.pumpAndSettle();
    expect(card.revealed, 0);
    expect(card.controller.isRevealed, isFalse);
  });

  testWidgets('35 scratch to reveal: the threshold is checked on lift only', (
    tester,
  ) async {
    final card = await _pump(tester);
    final origin = tester.getTopLeft(find.byType(FxScratchCard));
    final g = await tester.startGesture(
      origin + const Offset(1, 14),
      kind: PointerDeviceKind.mouse,
    );
    for (final y in [14.0, 42.0, 70.0]) {
      for (var i = 1; i <= 20; i++) {
        await g.moveTo(origin + Offset(1 + 198.0 * i / 20, y));
      }
      await g.moveTo(origin + Offset(1, y + 28));
    }
    await tester.pump();
    expect(card.controller.clearedFraction, greaterThan(0.46));
    expect(card.revealed, 0);
    await g.up();
    await tester.pump();
    expect(card.revealed, 1);
  });

  testWidgets('35 scratch to reveal: reset restores the full cover at 0% and '
      'the next scratch starts from zero', (tester) async {
    final card = await _pump(tester);
    await _stroke(tester, 14);
    final single = card.controller.clearedFraction;
    await _stroke(tester, 42);
    expect(card.controller.isRevealed, isTrue);
    await tester.pump(const Duration(milliseconds: 100));

    // Reset mid-fade: the fade stops and the cover is whole again.
    card.controller.reset();
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(card.controller.clearedFraction, 0);
    expect(card.controller.isRevealed, isFalse);

    await _stroke(tester, 14);
    expect(card.controller.clearedFraction, single);
    expect(card.revealed, 1);
  });

  testWidgets('35 scratch to reveal: reveal draws a zigzag over 1240ms, then '
      'reveals everything', (tester) async {
    final card = await _pump(tester);
    card.controller.reveal();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 620));
    expect(card.controller.clearedFraction, inExclusiveRange(0.2, 0.8));
    expect(card.revealed, 0);
    await tester.pump(const Duration(milliseconds: 619));
    expect(card.revealed, 0);
    await tester.pump(const Duration(milliseconds: 2));
    expect(card.revealed, 1);
    expect(card.controller.clearedFraction, greaterThan(0.9));
    await tester.pump(const Duration(milliseconds: 281));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('35 scratch to reveal: a touch during the zigzag adds to the '
      'same mask', (tester) async {
    final card = await _pump(tester, threshold: null);
    card.controller.reveal();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final before = card.controller.clearedFraction;
    await _stroke(tester, 100);
    final after = card.controller.clearedFraction;
    expect(after, greaterThan(before));
    await tester.pumpAndSettle();
    expect(card.revealed, 1);
    expect(card.controller.clearedFraction, greaterThan(0.9));
  });

  testWidgets('35 scratch to reveal: under reduced motion reveal fades the '
      'cover without a zigzag', (tester) async {
    final card = await _pump(tester, reduce: true);
    card.controller.reveal();
    await tester.pump();
    expect(card.revealed, 1);
    expect(card.controller.clearedFraction, 0);
    await tester.pump(const Duration(milliseconds: 151));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('35 scratch to reveal: without a threshold the cover never '
      'clears on its own', (tester) async {
    final card = await _pump(tester, threshold: null);
    for (final y in [14.0, 42.0, 70.0, 98.0]) {
      await _stroke(tester, y);
    }
    expect(card.controller.clearedFraction, greaterThan(0.9));
    await tester.pumpAndSettle();
    expect(card.revealed, 0);
  });

  testWidgets('35 scratch to reveal: the cover is announced, the code is not', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    expect(
      find.semantics.byLabel('Scratch card, use the reveal button'),
      findsOneWidget,
    );
    expect(find.semantics.byLabel('OUD25'), findsNothing);
    handle.dispose();
  });

  testWidgets('35 scratch to reveal: leaving mid-zigzag is clean', (
    tester,
  ) async {
    final card = await _pump(tester, dir: TextDirection.rtl);
    card.controller.reveal();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(card.revealed, 0);
    expect(card.controller.clearedFraction, 0);
  });
}
