import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g3_probe.dart';

const _sun = Key('sun');
const _far = Key('far');
const _near = Key('near');
const _title = Key('title');

Widget _dot(Key key) => Align(
  alignment: Alignment.topCenter,
  child: SizedBox(key: key, width: 10, height: 10),
);

Widget _list(ScrollController controller, {bool reduce = false}) => g3Host(
  reduceMotion: reduce,
  ListView(
    controller: controller,
    children: [
      FxScrollParallaxHeader(
        controller: controller,
        height: 400,
        layers: [
          FxScrollLayer(ratio: 0.75, child: _dot(_sun)),
          FxScrollLayer(ratio: 0.43, child: _dot(_far)),
          FxScrollLayer(ratio: 0.09, child: _dot(_near)),
          const FxScrollLayer(
            ratio: 0.52,
            fade: true,
            decorative: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: Text('Offers', key: _title),
            ),
          ),
        ],
      ),
      const SizedBox(height: 3000),
    ],
  ),
);

void main() {
  double y(WidgetTester tester, Key key) =>
      tester.getTopLeft(find.byKey(key)).dy;

  testWidgets('22 parallax: s=100 → sun −25, near hills −91, title −48 '
      'at ≈0.33 opacity', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_list(controller));
    final sun0 = y(tester, _sun);
    final near0 = y(tester, _near);
    final title0 = y(tester, _title);
    controller.jumpTo(100);
    await tester.pump();
    expect(y(tester, _sun) - sun0, closeTo(-25, 1));
    expect(y(tester, _near) - near0, closeTo(-91, 1));
    expect(y(tester, _title) - title0, closeTo(-48, 1));
    expect(g3Opacity(tester, find.byKey(_title)), closeTo(1 / 3, 0.01));
  });

  testWidgets('22 parallax: s=300 → sun at −139.5, title invisible', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_list(controller));
    final sun0 = y(tester, _sun);
    controller.jumpTo(300);
    await tester.pump();
    expect(y(tester, _sun) - sun0, closeTo(-139.5, 1));
    expect(g3Opacity(tester, find.byKey(_title)), 0);
  });

  testWidgets('22 parallax: 10 slow round trips return every layer to 0px', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_list(controller));
    final start = {
      for (final k in [_sun, _far, _near, _title]) k: y(tester, k),
    };
    for (var trip = 0; trip < 10; trip++) {
      for (var s = 0.0; s <= 230; s += 23) {
        controller.jumpTo(s);
        await tester.pump();
      }
      for (var s = 230.0; s >= 0; s -= 23) {
        controller.jumpTo(s);
        await tester.pump();
      }
    }
    for (final entry in start.entries) {
      expect(y(tester, entry.key), entry.value);
    }
    expect(g3Opacity(tester, find.byKey(_title)), 1);
  });

  testWidgets('22 parallax: reduced motion keeps scrolling, layers move as '
      'one with the header', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_list(controller, reduce: true));
    final sun0 = y(tester, _sun);
    final title0 = y(tester, _title);
    controller.jumpTo(100);
    await tester.pump();
    expect(controller.offset, 100);
    expect(y(tester, _sun) - sun0, closeTo(-100, 0.5));
    expect(y(tester, _title) - title0, closeTo(-100, 0.5));
    expect(g3Opacity(tester, find.byKey(_title)), 1);
  });

  test('22 parallax: pure shift — overscroll counts as 0, clamped at 214', () {
    expect(FxScrollParallaxHeader.layerShift(-40, 0.75), 0);
    expect(FxScrollParallaxHeader.layerShift(100, 0.75), 75);
    expect(FxScrollParallaxHeader.layerShift(214, 0.5), 107);
    expect(FxScrollParallaxHeader.layerShift(900, 0.5), 107);
    expect(FxScrollParallaxHeader.fadeOpacity(0), 1);
    expect(FxScrollParallaxHeader.fadeOpacity(75), 0.5);
    expect(FxScrollParallaxHeader.fadeOpacity(150), 0);
    expect(FxScrollParallaxHeader.fadeOpacity(-20), 1);
  });

  testWidgets('22 parallax: decorative layers are excluded from semantics, '
      'the title is read once', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      g3Host(
        ListView(
          controller: controller,
          children: [
            FxScrollParallaxHeader(
              controller: controller,
              layers: const [
                FxScrollLayer(ratio: 0.75, child: Text('sun-deco')),
                FxScrollLayer(
                  ratio: 0.52,
                  decorative: false,
                  child: Text('Offers'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('sun-deco'), findsNothing);
    expect(find.bySemanticsLabel('Offers'), findsOneWidget);
    handle.dispose();
  });
}
