import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g1_support.dart';

class _LayoutHost extends StatefulWidget {
  const _LayoutHost();

  @override
  State<_LayoutHost> createState() => _LayoutHostState();
}

class _LayoutHostState extends State<_LayoutHost> {
  bool grid = false;

  void toggle(bool value) => setState(() => grid = value);

  Widget _card(String id) => FxLayoutMorphItem(
    id: id,
    child: Container(
      key: ValueKey('card-$id'),
      padding: const EdgeInsets.all(8),
      color: const Color(0xFFEEEEEE),
      child: Text('Coupon $id saves you money'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const ids = ['1', '2', '3', '4'];
    return SingleChildScrollView(
      child: FxLayoutMorph(
        layoutKey: grid,
        child: grid
            ? Column(
                spacing: 8,
                children: [
                  for (var r = 0; r < 2; r++)
                    Row(
                      spacing: 8,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _card(ids[r * 2])),
                        Expanded(child: _card(ids[r * 2 + 1])),
                      ],
                    ),
                ],
              )
            : Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final id in ids) _card(id)],
              ),
      ),
    );
  }
}

void main() {
  Rect cardRect(WidgetTester tester, String id) =>
      tester.getRect(find.byKey(ValueKey('card-$id')));

  // The drawn (clipped) box of an item.
  Rect drawn(WidgetTester tester, String id) {
    final render = tester.renderObject<RenderBox>(
      find.ancestor(
        of: find.byKey(ValueKey('card-$id')),
        matching: find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == 'FxFlipItem',
        ),
      ),
    );
    final child = tester.renderObject<RenderBox>(
      find.byKey(ValueKey('card-$id')),
    );
    final topLeft = child.localToGlobal(Offset.zero);
    return topLeft & render.size;
  }

  testWidgets('05 layout morph: list → grid settles at 520ms in two columns, '
      'first card top-right in RTL; 4 cards in every frame', (tester) async {
    await tester.pumpWidget(g1Host(const _LayoutHost()));
    final host = tester.state<_LayoutHostState>(find.byType(_LayoutHost));
    final listRect = cardRect(tester, '1');
    expect(listRect.width, 400);
    host.toggle(true);
    await pumpFrames(
      tester,
      const Duration(milliseconds: 520),
      each: (_) => expect(find.byType(FxLayoutMorphItem), findsNWidgets(4)),
    );
    final one = cardRect(tester, '1');
    final two = cardRect(tester, '2');
    expect(one.width, moreOrLessEquals(196, epsilon: 0.5));
    expect(one.right, moreOrLessEquals(400, epsilon: 0.5));
    expect(two.left, moreOrLessEquals(0, epsilon: 0.5));
    expect(one.top, moreOrLessEquals(two.top, epsilon: 0.5));
    expect(cardRect(tester, '3').top, greaterThan(one.bottom));
  });

  testWidgets('05 layout morph: the card box moves and resizes together; '
      'the text keeps its size', (tester) async {
    await tester.pumpWidget(g1Host(const _LayoutHost()));
    final host = tester.state<_LayoutHostState>(find.byType(_LayoutHost));
    final textHeight = tester.getSize(find.text('Coupon 4 saves you money'));
    final before = cardRect(tester, '4');
    host.toggle(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    final mid = cardRect(tester, '4');
    expect(mid.width, lessThan(before.width));
    expect(mid.width, greaterThan(196));
    expect(mid.top, isNot(moreOrLessEquals(before.top, epsilon: 0.5)));
    // Text is laid out again, not scaled: a line keeps its height.
    expect(
      tester.getSize(find.text('Coupon 4 saves you money')).height,
      greaterThanOrEqualTo(textHeight.height - 0.01),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('05 layout morph: list at 260ms then grid at 400ms ends in the '
      'grid without any card jumping between frames', (tester) async {
    await tester.pumpWidget(g1Host(const _LayoutHost()));
    final host = tester.state<_LayoutHostState>(find.byType(_LayoutHost));
    host.toggle(true);
    await tester.pump();
    final last = <String, Offset>{
      for (final id in ['1', '2', '3', '4']) id: cardRect(tester, id).topLeft,
    };
    var elapsed = 0;
    while (elapsed < 1000) {
      if (elapsed == 256) host.toggle(false);
      if (elapsed == 400) host.toggle(true);
      await tester.pump(const Duration(milliseconds: 16));
      elapsed += 16;
      for (final id in last.keys) {
        final now = cardRect(tester, id).topLeft;
        // 16ms at the steepest part of the curve covers well under 40px.
        expect(
          (now - last[id]!).distance,
          lessThan(40),
          reason: 'card $id @$elapsed',
        );
        last[id] = now;
      }
    }
    expect(cardRect(tester, '1').right, moreOrLessEquals(400, epsilon: 0.5));
    expect(cardRect(tester, '2').left, moreOrLessEquals(0, epsilon: 0.5));
    expect(drawn(tester, '1').width, moreOrLessEquals(196, epsilon: 0.5));
  });

  testWidgets('05 layout morph: LTR puts the first card top-left', (
    tester,
  ) async {
    await tester.pumpWidget(
      g1Host(const _LayoutHost(), direction: TextDirection.ltr),
    );
    tester.state<_LayoutHostState>(find.byType(_LayoutHost)).toggle(true);
    await tester.pumpAndSettle();
    expect(cardRect(tester, '1').left, moreOrLessEquals(0, epsilon: 0.5));
  });

  testWidgets('05 layout morph: text at 2.0 never overflows', (tester) async {
    await tester.pumpWidget(g1Host(const _LayoutHost(), textScale: 2));
    final host = tester.state<_LayoutHostState>(find.byType(_LayoutHost));
    host.toggle(true);
    await pumpFrames(tester, const Duration(milliseconds: 600));
    host.toggle(false);
    await pumpFrames(tester, const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('05 layout morph: reduced motion switches at once', (
    tester,
  ) async {
    await tester.pumpWidget(g1Host(const _LayoutHost(), reduceMotion: true));
    tester.state<_LayoutHostState>(find.byType(_LayoutHost)).toggle(true);
    await tester.pump();
    expect(cardRect(tester, '1').right, moreOrLessEquals(400, epsilon: 0.5));
    expect(cardRect(tester, '2').left, moreOrLessEquals(0, epsilon: 0.5));
    await tester.pumpAndSettle();
  });
}
