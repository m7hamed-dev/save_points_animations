import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g1_support.dart';

class _Coupon {
  const _Coupon(this.code, this.saving);
  final String code;
  final int saving;
}

class _Card extends StatefulWidget {
  const _Card({required this.coupon, required this.onDelete});
  final _Coupon coupon;
  final VoidCallback onDelete;

  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 60,
    child: Row(
      children: [
        Expanded(child: Text(widget.coupon.code)),
        GestureDetector(
          key: ValueKey('del-${widget.coupon.code}'),
          behavior: HitTestBehavior.opaque,
          onTap: widget.onDelete,
          child: const SizedBox(width: 40, height: 40),
        ),
      ],
    ),
  );
}

class _ListHost extends StatefulWidget {
  const _ListHost({required this.coupons, required this.deletes});
  final List<_Coupon> coupons;
  final List<String> deletes;

  @override
  State<_ListHost> createState() => _ListHostState();
}

class _ListHostState extends State<_ListHost> {
  late List<_Coupon> coupons = List.of(widget.coupons);

  void insert(_Coupon c) => setState(() => coupons = [c, ...coupons]);
  void sortBySaving() => setState(
    () =>
        coupons = List.of(coupons)
          ..sort((a, b) => b.saving.compareTo(a.saving)),
  );
  void remove(String code) {
    if (!coupons.any((c) => c.code == code)) return;
    widget.deletes.add(code);
    setState(() => coupons = coupons.where((c) => c.code != code).toList());
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: FxSmartList<_Coupon>(
      items: coupons,
      idOf: (c) => c.code,
      itemBuilder: (context, c, _) =>
          _Card(coupon: c, onDelete: () => remove(c.code)),
      emptyBuilder: (context) => const Text('EMPTY'),
    ),
  );
}

const _three = [_Coupon('A', 50), _Coupon('B', 25), _Coupon('C', 35)];

void main() {
  late List<String> deletes;

  setUp(() => deletes = <String>[]);

  Future<_ListHostState> pumpList(
    WidgetTester tester, {
    List<_Coupon> coupons = _three,
    TextDirection direction = TextDirection.rtl,
    bool reduceMotion = false,
  }) async {
    await tester.pumpWidget(
      g1Host(
        _ListHost(coupons: coupons, deletes: deletes),
        direction: direction,
        reduceMotion: reduceMotion,
      ),
    );
    return tester.state<_ListHostState>(find.byType(_ListHost));
  }

  double top(WidgetTester tester, String code) =>
      tester.getTopLeft(find.text(code)).dy;

  testWidgets('01 smart list: insert adds on top, others slide down and '
      'settle at 520ms without swapping content', (tester) async {
    final host = await pumpList(tester);
    final stateA = tester.state(find.widgetWithText(_Card, 'A'));
    final aBefore = top(tester, 'A');

    host.insert(const _Coupon('D', 40));
    await tester.pump();
    expect(find.byType(_Card), findsNWidgets(4));
    // Same frame: the old cards still drawn where they were.
    expect(top(tester, 'A'), moreOrLessEquals(aBefore, epsilon: 1));

    await tester.pump(const Duration(milliseconds: 260));
    final mid = top(tester, 'A');
    expect(mid, greaterThan(aBefore + 1));
    expect(mid, lessThan(aBefore + 72 - 1));

    await tester.pump(const Duration(milliseconds: 260));
    expect(top(tester, 'A'), moreOrLessEquals(aBefore + 72, epsilon: 1));
    // The new card is on top.
    expect(top(tester, 'D'), lessThan(top(tester, 'A')));
    // Identity kept: A's state object is the same one.
    expect(tester.state(find.widgetWithText(_Card, 'A')), same(stateA));
    await tester.pumpAndSettle();
  });

  testWidgets('01 smart list: sort orders by saving, and each delete '
      'button removes the coupon drawn in its own card', (tester) async {
    final host = await pumpList(
      tester,
      coupons: const [
        _Coupon('A', 50),
        _Coupon('B', 25),
        _Coupon('C', 35),
        _Coupon('D', 40),
      ],
    );
    host.sortBySaving();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 520));
    final tops = ['A', 'D', 'C', 'B'].map((c) => top(tester, c)).toList();
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i], greaterThan(tops[i - 1]));
    }
    await tester.tap(find.byKey(const ValueKey('del-C')));
    await tester.pump();
    expect(deletes, ['C']);
    await tester.pumpAndSettle();
    expect(find.text('C'), findsNothing);
  });

  for (final direction in TextDirection.values) {
    testWidgets('01 smart list: deleting the last coupon slides it 42% '
        'toward the end edge (${direction.name}), to 0.91 and transparent '
        'in 260ms, then the empty state rises', (tester) async {
      await pumpList(
        tester,
        coupons: const [_Coupon('A', 50)],
        direction: direction,
      );
      final before = tester.getRect(find.byType(_Card));
      await tester.tap(find.byKey(const ValueKey('del-A')));
      await tester.pump();

      await tester.pump(const Duration(milliseconds: 130));
      final t = FxCurves.glide.transform(0.5);
      final mid = tester.getRect(find.byType(_Card));
      final toward = direction == TextDirection.rtl ? -1 : 1;
      expect(
        mid.center.dx - before.center.dx,
        moreOrLessEquals(toward * 0.42 * before.width * t, epsilon: 1),
      );
      expect(
        mid.width / before.width,
        moreOrLessEquals(1 - 0.09 * t, epsilon: 0.01),
      );
      final opacity = tester
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.byType(_Card),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;
      expect(opacity, moreOrLessEquals(1 - t, epsilon: 0.01));

      // The exit ends at 260ms; the card leaves the tree on the next frame.
      await tester.pump(const Duration(milliseconds: 130));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(_Card), findsNothing);
      expect(find.text('EMPTY'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(deletes, ['A']);
    });
  }

  testWidgets('01 smart list: tapping delete again on a leaving card keeps '
      'one deletion', (tester) async {
    await pumpList(tester);
    await tester.tap(find.byKey(const ValueKey('del-B')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const ValueKey('del-B')), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const ValueKey('del-B')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(deletes, ['B']);
  });

  testWidgets('01 smart list: the gap closes after the exit, over 520ms', (
    tester,
  ) async {
    await pumpList(tester);
    final aTop = top(tester, 'A');
    final bTop = top(tester, 'B');
    await tester.tap(find.byKey(const ValueKey('del-A')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(top(tester, 'B'), moreOrLessEquals(bTop, epsilon: 0.5));
    await tester.pump(const Duration(milliseconds: 60));
    // The exit has run its 260ms; the gap starts closing on the next frame.
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('A'), findsNothing);
    expect(top(tester, 'B'), moreOrLessEquals(bTop, epsilon: 0.5));
    await tester.pump(const Duration(milliseconds: 260));
    final mid = top(tester, 'B');
    expect(mid, lessThan(bTop - 1));
    expect(mid, greaterThan(aTop + 1));
    await tester.pump(const Duration(milliseconds: 260));
    expect(top(tester, 'B'), moreOrLessEquals(aTop, epsilon: 1));
  });

  testWidgets('01 smart list: sorting mid-insert starts each card from '
      'where it is drawn', (tester) async {
    final host = await pumpList(tester);
    host.insert(const _Coupon('D', 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final drawn = top(tester, 'B');
    host.sortBySaving();
    await tester.pump();
    expect(top(tester, 'B'), moreOrLessEquals(drawn, epsilon: 1));
    await tester.pumpAndSettle();
    // Sorted: A(50) C(35) B(25) D(10).
    expect(top(tester, 'C'), lessThan(top(tester, 'B')));
    expect(top(tester, 'B'), lessThan(top(tester, 'D')));
  });

  testWidgets('01 smart list: reduced motion — sort jumps, removal fades '
      'without sliding', (tester) async {
    final host = await pumpList(tester, reduceMotion: true);
    final aTop = top(tester, 'A');
    host.sortBySaving();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    // A stays first; C moves to second immediately.
    expect(top(tester, 'A'), aTop);
    expect(top(tester, 'C'), lessThan(top(tester, 'B')));

    final before = tester.getRect(find.widgetWithText(_Card, 'B'));
    await tester.tap(find.byKey(const ValueKey('del-B')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(tester.getRect(find.widgetWithText(_Card, 'B')), before);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('B'), findsNothing);
  });

  testWidgets('01 smart list: leaving the screen mid-animation is clean', (
    tester,
  ) async {
    final host = await pumpList(tester);
    host.insert(const _Coupon('D', 10));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const ValueKey('del-A')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
