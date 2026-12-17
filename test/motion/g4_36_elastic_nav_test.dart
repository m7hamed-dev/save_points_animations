import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g4_support.dart';

const _labels = ['Offers', 'Favorites list', 'Wallet'];

class _Bar {
  int index = 0;
  late StateSetter set;

  void select(int i) => set(() => index = i);
}

Future<_Bar> _pump(
  WidgetTester tester, {
  TextDirection dir = TextDirection.ltr,
  bool reduce = false,
  double width = 390,
}) async {
  final bar = _Bar();
  await tester.pumpWidget(
    g4Host(
      StatefulBuilder(
        builder: (context, set) {
          bar.set = set;
          return SizedBox(
            width: width,
            child: FxElasticNavBar(
              items: [
                for (var i = 0; i < _labels.length; i++)
                  FxNavItem(
                    icon: SizedBox(
                      key: ValueKey('icon-$i'),
                      width: 18,
                      height: 18,
                    ),
                    label: _labels[i],
                  ),
              ],
              currentIndex: bar.index,
              onTap: (i) => set(() => bar.index = i),
            ),
          );
        },
      ),
      dir: dir,
      reduce: reduce,
    ),
  );
  return bar;
}

/// The tab showing [label], in global coordinates.
Rect _tab(WidgetTester tester, String label) => tester.getRect(
  find.ancestor(of: find.text(label), matching: find.byType(Padding)).first,
);

/// The highlight's left and right edges, in global coordinates.
(double, double) _indicator(WidgetTester tester) {
  final paint = tester
      .widgetList<CustomPaint>(
        find.descendant(
          of: find.byType(FxElasticNavBar),
          matching: find.byType(CustomPaint),
        ),
      )
      .firstWhere(
        (c) => c.painter?.runtimeType.toString() == '_ElasticPainter',
      );
  final finder = find.byWidget(paint);
  final origin = tester.getTopLeft(finder);
  RRect? rrect;
  expect(
    tester.renderObject(finder),
    paints..something((method, args) {
      if (method != #drawRRect) return false;
      rrect = args[0] as RRect;
      return true;
    }),
  );
  return (origin.dx + rrect!.left, origin.dx + rrect!.right);
}

double _pulse(WidgetTester tester, int i) => tester
    .widget<ScaleTransition>(
      find
          .ancestor(
            of: find.byKey(ValueKey('icon-$i')),
            matching: find.byType(ScaleTransition),
          )
          .first,
    )
    .scale
    .value;

void main() {
  testWidgets('36 elastic nav: tabs are as wide as their labels and the '
      'highlight sits on the first', (tester) async {
    await _pump(tester);
    final offers = _tab(tester, 'Offers');
    final favorites = _tab(tester, 'Favorites list');
    expect(favorites.width, greaterThan(offers.width + 20));
    final (l, r) = _indicator(tester);
    expect(l, closeTo(offers.left, 1));
    expect(r, closeTo(offers.right, 1));
  });

  testWidgets('36 elastic nav: at 150ms the highlight is wider than both '
      'tabs; at 480ms it fits the new tab; the icon pulses', (tester) async {
    final bar = await _pump(tester);
    final offers = _tab(tester, 'Offers');
    final wallet = _tab(tester, 'Wallet');
    await tester.tap(find.text('Wallet'));
    expect(bar.index, 2);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final (l, r) = _indicator(tester);
    expect(r - l, greaterThan(offers.width));
    expect(r - l, greaterThan(wallet.width));
    // The leading (right) edge is ahead of the trailing one.
    final leadDone = (r - offers.right) / (wallet.right - offers.right);
    final trailDone = (l - offers.left) / (wallet.left - offers.left);
    expect(leadDone, greaterThan(trailDone));

    await tester.pump(const Duration(milliseconds: 59));
    expect(_pulse(tester, 2), closeTo(1.13, 0.01));
    expect(_pulse(tester, 0), 1);

    await tester.pump(const Duration(milliseconds: 271));
    final (l2, r2) = _indicator(tester);
    expect(l2, closeTo(wallet.left, 1));
    expect(r2, closeTo(wallet.right, 1));
    expect(_pulse(tester, 2), closeTo(1, 0.001));
    // A controller finishes on the first tick past its duration.
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('36 elastic nav: choosing again at 200ms sets off from the '
      'current edges and lands on the last choice', (tester) async {
    final bar = await _pump(tester);
    bar.select(2);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final before = _indicator(tester);
    bar.select(1);
    await tester.pump();
    final after = _indicator(tester);
    expect(after.$1, closeTo(before.$1, 1));
    expect(after.$2, closeTo(before.$2, 1));
    await tester.pumpAndSettle();
    final favorites = _tab(tester, 'Favorites list');
    final (l, r) = _indicator(tester);
    expect(l, closeTo(favorites.left, 1));
    expect(r, closeTo(favorites.right, 1));
  });

  testWidgets('36 elastic nav: in RTL the first tab is on the right', (
    tester,
  ) async {
    final bar = await _pump(tester, dir: TextDirection.rtl);
    final offers = _tab(tester, 'Offers');
    final wallet = _tab(tester, 'Wallet');
    expect(offers.left, greaterThan(wallet.right));
    expect(_indicator(tester).$2, closeTo(offers.right, 1));
    bar.select(2);
    await tester.pumpAndSettle();
    expect(_indicator(tester).$1, closeTo(wallet.left, 1));
  });

  testWidgets('36 elastic nav: reduced motion jumps without a pulse', (
    tester,
  ) async {
    final bar = await _pump(tester, reduce: true);
    bar.select(2);
    await tester.pump();
    final wallet = _tab(tester, 'Wallet');
    expect(_indicator(tester).$1, closeTo(wallet.left, 1));
    expect(_pulse(tester, 2), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('36 elastic nav: tabs are selectable buttons for screen '
      'readers and keyboards', (tester) async {
    final handle = tester.ensureSemantics();
    final bar = await _pump(tester);
    expect(
      tester.getSemantics(find.text('Offers')),
      isSemantics(label: 'Offers', isSelected: true, isButton: true),
    );
    Focus.of(tester.element(find.text('Wallet'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(bar.index, 2);
    handle.dispose();
  });

  testWidgets('36 elastic nav: no overflow at 320px with large text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 600),
          textScaler: TextScaler.linear(1.3),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: SizedBox(
              width: 320,
              child: FxElasticNavBar(
                items: const [
                  FxNavItem(
                    icon: SizedBox.square(dimension: 18),
                    label: 'العروض',
                  ),
                  FxNavItem(
                    icon: SizedBox.square(dimension: 18),
                    label: 'المفضّلة',
                  ),
                  FxNavItem(
                    icon: SizedBox.square(dimension: 18),
                    label: 'المحفظة',
                  ),
                ],
                currentIndex: 0,
                onTap: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
