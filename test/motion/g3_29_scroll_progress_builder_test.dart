import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g3_probe.dart';

Widget _page(ScrollController controller, {int items = 16}) => g3Host(
  size: const Size(400, 700),
  Column(
    children: [
      FxScrollProgressBuilder(
        controller: controller,
        builder: (context, p) => SizedBox(
          height: 100,
          child: Text(
            '${(p * 100).round()}%',
            textDirection: TextDirection.ltr,
          ),
        ),
      ),
      Expanded(
        child: ListView.builder(
          controller: controller,
          itemExtent: 100,
          itemCount: items,
          itemBuilder: (context, i) => Text('offer $i'),
        ),
      ),
    ],
  ),
);

void _view(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('29 scroll progress: offsets 0 / 500 / 1000 of 1000 give 0%, '
      '50%, 100%, and back to 500 gives 50% again', (tester) async {
    _view(tester, const Size(400, 700));
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_page(controller));
    await tester.pump();
    expect(controller.position.maxScrollExtent, 1000);
    expect(find.text('0%'), findsOneWidget);
    controller.jumpTo(500);
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);
    controller.jumpTo(1000);
    await tester.pump();
    expect(find.text('100%'), findsOneWidget);
    controller.jumpTo(500);
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);
  });

  testWidgets('29 scroll progress: zero extent gives 0, no division by zero', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_page(controller, items: 2));
    await tester.pump();
    expect(controller.position.maxScrollExtent, 0);
    expect(find.text('0%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('29 scroll progress: recomputes when the window grows until the '
      'content fits', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Widget sized(double h) => MediaQuery(
      data: MediaQueryData(size: Size(400, h)),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            height: h,
            child: Column(
              children: [
                FxScrollProgressBuilder(
                  controller: controller,
                  builder: (context, p) => Text('p=${p.toStringAsFixed(2)}'),
                ),
                Expanded(
                  child: ListView(
                    controller: controller,
                    children: const [SizedBox(height: 1200)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    _view(tester, const Size(400, 700));
    await tester.pumpWidget(sized(700));
    await tester.pump();
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(find.text('p=1.00'), findsOneWidget);
    _view(tester, const Size(400, 1600));
    await tester.pumpWidget(sized(1600));
    await tester.pump();
    expect(controller.position.maxScrollExtent, 0);
    expect(find.text('p=0.00'), findsOneWidget);
  });

  testWidgets('29 scroll progress: 0 until a scroll view attaches', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      g3Host(
        FxScrollProgressBuilder(
          controller: controller,
          builder: (context, p) => Text('$p', textDirection: TextDirection.ltr),
        ),
      ),
    );
    expect(find.text('0.0'), findsOneWidget);
    expect(FxScrollProgressBuilder.progressOf(null), 0);
  });

  testWidgets('29 FxScrollProgress: the bar fills from the reading start '
      '(right in RTL) and is empty with nothing to scroll', (tester) async {
    Future<Rect> fill(TextDirection d, int items) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        g3Host(
          key: ValueKey((d, items)),
          direction: d,
          Column(
            children: [
              FxScrollProgress(controller: controller, height: 4),
              Expanded(
                child: ListView.builder(
                  controller: controller,
                  itemExtent: 100,
                  itemCount: items,
                  itemBuilder: (context, i) => const SizedBox(),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      if (controller.position.maxScrollExtent > 0) {
        controller.jumpTo(controller.position.maxScrollExtent / 2);
        await tester.pump();
      }
      return tester.getRect(find.byType(FractionallySizedBox));
    }

    final rtl = await fill(TextDirection.rtl, 20);
    expect(rtl.right, 400);
    expect(rtl.width, closeTo(200, 0.5));
    final ltr = await fill(TextDirection.ltr, 20);
    expect(ltr.left, 0);
    final empty = await fill(TextDirection.rtl, 1);
    expect(empty.width, 0);
  });
}
