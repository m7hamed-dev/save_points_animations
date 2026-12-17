import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const Key _copy = ValueKey('copy');
final GlobalKey _product = GlobalKey();
final GlobalKey _cart = GlobalKey();

const Offset _productCenter = Offset(100, 300);
const Offset _cartCenter = Offset(500, 300);

/// Where the cart is, and whether the shop is on screen. The overlay keeps
/// its first entries, so the scene inside it listens to these instead.
final ValueNotifier<Offset> _cartAt = ValueNotifier(_cartCenter);
final ValueNotifier<bool> _shown = ValueNotifier(true);

Widget _shop() => ValueListenableBuilder<bool>(
  valueListenable: _shown,
  builder: (context, show, _) => !show
      ? const SizedBox()
      : FxFlyToTarget(
          child: ValueListenableBuilder<Offset>(
            valueListenable: _cartAt,
            builder: (context, cart, _) => Stack(
              children: [
                Positioned(
                  left: _productCenter.dx - 20,
                  top: _productCenter.dy - 20,
                  child: SizedBox(key: _product, width: 40, height: 40),
                ),
                Positioned(
                  left: cart.dx - 12,
                  top: cart.dy - 12,
                  child: SizedBox(key: _cart, width: 24, height: 24),
                ),
              ],
            ),
          ),
        ),
);

Widget _screen({bool reduce = false}) {
  _cartAt.value = _cartCenter;
  _shown.value = true;
  return MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Directionality(
      textDirection: TextDirection.rtl,
      child: Overlay(initialEntries: [OverlayEntry(builder: (_) => _shop())]),
    ),
  );
}

FxFlyToTargetState _fly(WidgetTester tester) =>
    tester.state<FxFlyToTargetState>(find.byType(FxFlyToTarget));

Future<void> _add(WidgetTester tester, {VoidCallback? onArrive}) async {
  unawaited(
    _fly(tester).fly(
      from: _product,
      to: _cart,
      child: const ColoredBox(color: Color(0xFF795548), key: _copy),
      onArrive: onArrive,
    ),
  );
}

Matrix4 _matrix(WidgetTester tester) => tester
    .widget<Transform>(
      find.ancestor(of: find.byKey(_copy), matching: find.byType(Transform)),
    )
    .transform;

double _opacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: find.byKey(_copy), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  testWidgets('17 add to cart: the product stays, a copy arcs 69px above the '
      'chord and lands on the cart at 0.2 scale, faded and turned 26° '
      'counter-clockwise', (tester) async {
    await tester.pumpWidget(_screen());
    var count = 0;
    await _add(tester, onArrive: () => count++);
    await tester.pump();
    expect(find.byKey(_copy), findsOneWidget);
    expect(tester.getCenter(find.byKey(_copy)), _productCenter);
    expect(tester.getCenter(find.byKey(_product)), _productCenter);

    var highest = double.infinity;
    for (var t = 0; t < 716; t += 4) {
      await tester.pump(const Duration(milliseconds: 4));
      highest = math.min(highest, tester.getCenter(find.byKey(_copy)).dy);
      expect(tester.getCenter(find.byKey(_product)), _productCenter);
      if (t + 4 == 600) expect(count, 1, reason: 'counted near arrival');
    }
    expect(highest, closeTo(_productCenter.dy - 69, 1));

    await tester.pump(const Duration(milliseconds: 3)); // 719ms
    final end = tester.getCenter(find.byKey(_copy));
    expect(end.dx, closeTo(_cartCenter.dx, 1));
    expect(end.dy, closeTo(_cartCenter.dy, 1));
    final m = _matrix(tester).storage;
    expect(math.sqrt(m[0] * m[0] + m[1] * m[1]), closeTo(0.2, 0.01));
    expect(math.atan2(m[1], m[0]) * 180 / math.pi, closeTo(-26, 0.5));
    expect(_opacity(tester), closeTo(0, 0.01));

    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byKey(_copy), findsNothing);
    expect(count, 1);
  });

  testWidgets('17 add to cart: opaque for four fifths, then fading', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    await _add(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 570));
    expect(_opacity(tester), 1);
    await tester.pump(const Duration(milliseconds: 78)); // 648ms
    expect(_opacity(tester), closeTo(0.5, 0.01));
  });

  testWidgets('17 add to cart: two adds 150ms apart count twice, both land, '
      'and no copy is left', (tester) async {
    await tester.pumpWidget(_screen());
    var count = 0;
    final done = <Future<void>>[];
    done.add(
      _fly(tester).fly(
        from: _product,
        to: _cart,
        child: const SizedBox(key: _copy),
        onArrive: () => count++,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    done.add(
      _fly(tester).fly(
        from: _product,
        to: _cart,
        child: const SizedBox(key: _copy),
        onArrive: () => count++,
      ),
    );
    await tester.pump();
    expect(find.byKey(_copy), findsNWidgets(2));
    await tester.pump(const Duration(milliseconds: 560)); // first at 710ms
    final centers = tester
        .widgetList(find.byKey(_copy))
        .map((w) => tester.getCenter(find.byWidget(w)))
        .toList();
    expect(centers.first.dx, closeTo(_cartCenter.dx, 3));
    await tester.pump(const Duration(milliseconds: 165)); // second at 725ms
    expect(count, 2);
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byKey(_copy), findsNothing);
    var finished = 0;
    for (final f in done) {
      unawaited(f.then((_) => finished++));
    }
    await tester.pump();
    expect(finished, 2);
  });

  testWidgets('17 add to cart: the arc follows a target that moves', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    await _add(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    const moved = Offset(600, 100);
    _cartAt.value = moved;
    for (var i = 0; i < 26; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 3)); // 719ms
    final end = tester.getCenter(find.byKey(_copy));
    expect(end.dx, closeTo(moved.dx, 1));
    expect(end.dy, closeTo(moved.dy, 1));
  });

  testWidgets('17 add to cart: leaving the screen removes copies at once', (
    tester,
  ) async {
    await tester.pumpWidget(_screen());
    var arrived = 0;
    var finished = false;
    unawaited(
      _fly(tester)
          .fly(
            from: _product,
            to: _cart,
            child: const SizedBox(key: _copy),
            onArrive: () => arrived++,
          )
          .then((_) => finished = true),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    _shown.value = false;
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_copy), findsNothing);
    expect(finished, isTrue);
    await tester.pump(const Duration(seconds: 1));
    expect(arrived, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('17 add to cart: reduced motion flies nothing and arrives at '
      'once', (tester) async {
    await tester.pumpWidget(_screen(reduce: true));
    var count = 0;
    await _add(tester, onArrive: () => count++);
    expect(count, 1);
    await tester.pump();
    expect(find.byKey(_copy), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
