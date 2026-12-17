import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

class _Offers extends StatefulWidget {
  const _Offers();

  @override
  State<_Offers> createState() => _OffersState();
}

class _OffersState extends State<_Offers> {
  int taps = 0;
  final ScrollController scroll = ScrollController();

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('offers'),
    body: Column(
      children: [
        TextButton(
          key: const Key('tap-me'),
          onPressed: () => setState(() => taps++),
          child: const Text('OFFERS'),
        ),
        TextButton(
          key: const Key('wallet'),
          onPressed: () => Navigator.of(
            context,
          ).push(FxPageRoute<void>.fluid(builder: (_) => const _Wallet())),
          child: const Text('WALLET'),
        ),
        Expanded(
          child: ListView.builder(
            controller: scroll,
            itemCount: 50,
            itemBuilder: (_, i) => SizedBox(height: 60, child: Text('row $i')),
          ),
        ),
      ],
    ),
  );
}

class _Wallet extends StatelessWidget {
  const _Wallet();

  @override
  Widget build(BuildContext context) => const Scaffold(
    key: Key('wallet-page'),
    body: Center(child: Text('MY WALLET')),
  );
}

Widget _app({
  TextDirection direction = TextDirection.rtl,
  bool reduce = false,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
    child: Directionality(textDirection: direction, child: child!),
  ),
  home: const _Offers(),
);

void main() {
  const width = 800.0;

  Rect page(WidgetTester tester, String key) =>
      tester.getRect(find.byKey(Key(key)));

  double opacityAbove(WidgetTester tester, String key) => tester
      .widgetList<Opacity>(
        find.ancestor(of: find.byKey(Key(key)), matching: find.byType(Opacity)),
      )
      .fold(1.0, (o, w) => o * w.opacity);

  for (final direction in TextDirection.values) {
    final rtl = direction == TextDirection.rtl;
    testWidgets('10 fluid transition (${direction.name}): the wallet starts '
        'fully off the ${rtl ? 'left' : 'right'}, lands at 545ms; the offers '
        'page is pushed 38% ${rtl ? 'right' : 'left'}, 0.85, 0.15 at 520ms', (
      tester,
    ) async {
      await tester.pumpWidget(_app(direction: direction));
      await tester.tap(find.byKey(const Key('wallet')));
      await tester.pump();
      // The app's hero controller keeps the first frame offstage; the page
      // shows from the next frame, still at 0ms.
      await tester.pump();
      final start = page(tester, 'wallet-page');
      if (rtl) {
        expect(start.right, lessThanOrEqualTo(-0.03 * width + 0.5));
      } else {
        expect(start.left, greaterThanOrEqualTo(width * 1.03 - 0.5));
      }
      await tester.pump(const Duration(milliseconds: 520));
      final offers = page(tester, 'offers');
      expect(offers.width, moreOrLessEquals(width * 0.85, epsilon: 0.5));
      expect(
        offers.center.dx - width / 2,
        moreOrLessEquals((rtl ? 1 : -1) * 0.38 * width, epsilon: 0.5),
      );
      expect(
        opacityAbove(tester, 'offers'),
        moreOrLessEquals(0.15, epsilon: 0.01),
      );
      expect(page(tester, 'wallet-page').left, isNot(0));
      await tester.pump(const Duration(milliseconds: 25)); // 545ms
      expect(
        page(tester, 'wallet-page').left,
        moreOrLessEquals(0, epsilon: 0.5),
      );
      await tester.pumpAndSettle();
      expect(find.text('MY WALLET'), findsOneWidget);
    });
  }

  testWidgets('10 fluid transition: corners ease from 54 to 20px and are '
      'square once the page lands', (tester) async {
    await tester.pumpWidget(_app());
    await tester.tap(find.byKey(const Key('wallet')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    ClipRRect clip() => tester.widget<ClipRRect>(
      find
          .ancestor(
            of: find.byKey(const Key('wallet-page')),
            matching: find.byType(ClipRRect),
          )
          .first,
    );
    final mid = (clip().borderRadius as BorderRadius).topLeft.x;
    expect(mid, inInclusiveRange(20, 54));
    await tester.pumpAndSettle();
    expect(clip().clipBehavior, Clip.none);
  });

  testWidgets('10 fluid transition: back at 270ms reverses from where it is '
      'and the offers page keeps its scroll position', (tester) async {
    await tester.pumpWidget(_app());
    final offers = tester.state<_OffersState>(find.byType(_Offers));
    offers.scroll.jumpTo(300);
    await tester.pump();
    await tester.tap(find.byKey(const Key('wallet')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 270));
    final at270 = page(tester, 'wallet-page').left;
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(
      page(tester, 'wallet-page').left,
      moreOrLessEquals(at270, epsilon: 25),
    );
    await tester.pump(const Duration(milliseconds: 16));
    // Now heading back out (to the left in RTL).
    expect(page(tester, 'wallet-page').left, lessThan(at270));
    await tester.pumpAndSettle();
    expect(find.text('MY WALLET'), findsNothing);
    expect(tester.state<_OffersState>(find.byType(_Offers)), same(offers));
    expect(offers.scroll.offset, 300);
  });

  testWidgets('10 fluid transition: taps on the page below are ignored while '
      'it moves', (tester) async {
    await tester.pumpWidget(_app(direction: TextDirection.ltr));
    final offers = tester.state<_OffersState>(find.byType(_Offers));
    final button = tester.getCenter(find.byKey(const Key('tap-me')));
    await tester.tap(find.byKey(const Key('wallet')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(tester.getCenter(find.byKey(const Key('tap-me'))));
    await tester.tapAt(button);
    await tester.pump(const Duration(milliseconds: 60));
    expect(offers.taps, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('10 fluid transition: reduced motion cross-fades with no '
      'slide or scale', (tester) async {
    await tester.pumpWidget(_app(reduce: true));
    await tester.tap(find.byKey(const Key('wallet')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(page(tester, 'wallet-page').left, 0);
    expect(page(tester, 'offers').width, width);
    await tester.pumpAndSettle();
    expect(find.text('MY WALLET'), findsOneWidget);
  });
}
