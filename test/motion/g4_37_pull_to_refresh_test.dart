import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g4_support.dart';

class _List {
  int calls = 0;
  Completer<void> request = Completer<void>();
  final List<FxRefreshStatus?> statuses = [];
  final ScrollController scroll = ScrollController();
  bool fail = false;
}

Future<_List> _pump(WidgetTester tester, {bool reduce = false}) async {
  final list = _List();
  addTearDown(list.scroll.dispose);
  await tester.pumpWidget(
    g4Host(
      SizedBox(
        width: 390,
        height: 500,
        child: FxRefreshIndicator(
          elasticPull: const FxRefreshPull(),
          onStatusChange: list.statuses.add,
          onRefresh: () {
            list.calls++;
            return list.fail
                ? Future<void>.error(StateError('offline'))
                : list.request.future;
          },
          child: ListView(
            controller: list.scroll,
            dragStartBehavior: DragStartBehavior.down,
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 50, child: Text('Item $i')),
            ],
          ),
        ),
      ),
      reduce: reduce,
    ),
  );
  return list;
}

/// How far down the list is shown.
double _offset(WidgetTester tester) =>
    tester.getTopLeft(find.text('Item 0')).dy -
    tester.getTopLeft(find.byType(FxRefreshIndicator)).dy;

/// Pulls the list down by [d] and keeps the finger there.
Future<TestGesture> _pull(WidgetTester tester, double d) async {
  final g = await tester.startGesture(
    tester.getCenter(find.byType(FxRefreshIndicator)),
  );
  const steps = 8;
  for (var i = 0; i < steps; i++) {
    await g.moveBy(Offset(0, d / steps));
    await tester.pump();
  }
  return g;
}

void main() {
  test('37 pull to refresh: y = 85(1 − e^(−d/72)); the trigger (58px) falls '
      'at d ≈ 82.5; 85 is never reached', () {
    const pull = FxRefreshPull();
    expect(pull.offsetFor(72), closeTo(53.73, 0.01));
    expect(pull.offsetFor(100), closeTo(63.8, 0.05));
    expect(pull.offsetFor(82.3), lessThan(58));
    expect(pull.offsetFor(82.7), greaterThan(58));
    expect(pull.offsetFor(1000), lessThan(85));
    expect(pull.offsetFor(-10), 0);
    expect(pull.offsetFor(0), 0);
  });

  testWidgets('37 pull to refresh: a 72px pull shows 53.7px and lets go '
      'without a request', (tester) async {
    final list = await _pump(tester);
    final g = await _pull(tester, 72);
    expect(_offset(tester), closeTo(53.73, 0.05));
    expect(list.statuses.last, FxRefreshStatus.drag);
    await g.up();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 391));
    expect(_offset(tester), closeTo(0, 0.01));
    await tester.pumpAndSettle();
    expect(list.calls, 0);
    expect(list.statuses, isNot(contains(FxRefreshStatus.refresh)));
    expect(list.statuses.last, isNull);
  });

  testWidgets('37 pull to refresh: a 100px pull holds at 54px and refreshes '
      'once; pulling again while loading does nothing', (tester) async {
    final list = await _pump(tester);
    final g = await _pull(tester, 100);
    expect(_offset(tester), closeTo(63.8, 0.1));
    expect(list.statuses.last, FxRefreshStatus.armed);
    await g.up();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 201));
    expect(_offset(tester), closeTo(54, 0.01));
    expect(list.calls, 1);
    expect(list.statuses.last, FxRefreshStatus.refresh);

    final again = await _pull(tester, 120);
    await again.up();
    await tester.pump(const Duration(milliseconds: 500));
    expect(list.calls, 1);
    expect(_offset(tester), closeTo(54, 0.01));
  });

  testWidgets('37 pull to refresh: on success it finishes, waits 270ms, then '
      'returns in 390ms', (tester) async {
    final list = await _pump(tester);
    final g = await _pull(tester, 100);
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(list.calls, 1);

    list.request.complete();
    await tester.pump();
    expect(list.statuses.last, FxRefreshStatus.done);
    await tester.pump(const Duration(milliseconds: 269));
    expect(_offset(tester), closeTo(54, 0.01));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 195));
    expect(_offset(tester), inExclusiveRange(0.5, 54));
    await tester.pump(const Duration(milliseconds: 196));
    expect(_offset(tester), closeTo(0, 0.01));
    await tester.pumpAndSettle();
    expect(list.statuses.last, isNull);
  });

  testWidgets('37 pull to refresh: on failure it returns to 0 too, without '
      'the finish', (tester) async {
    final list = await _pump(tester)
      ..fail = true;
    final g = await _pull(tester, 100);
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(list.calls, 1);
    await tester.pump();
    expect(list.statuses.last, FxRefreshStatus.canceled);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_offset(tester), closeTo(0, 0.01));
    await tester.pumpAndSettle();
    expect(list.statuses, isNot(contains(FxRefreshStatus.done)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('37 pull to refresh: mid-list, a pull down only scrolls', (
    tester,
  ) async {
    final list = await _pump(tester);
    list.scroll.jumpTo(200);
    await tester.pump();
    final g = await _pull(tester, 100);
    await g.up();
    await tester.pumpAndSettle();
    expect(list.scroll.offset, closeTo(100, 0.5));
    expect(list.statuses, isEmpty);
    expect(list.calls, 0);
  });

  testWidgets('37 pull to refresh: reduced motion keeps the threshold and '
      'holds at once', (tester) async {
    final list = await _pump(tester, reduce: true);
    var g = await _pull(tester, 72);
    await g.up();
    await tester.pump();
    await tester.pump();
    expect(_offset(tester), 0);
    expect(list.calls, 0);

    g = await _pull(tester, 100);
    await g.up();
    await tester.pump();
    await tester.pump();
    expect(_offset(tester), closeTo(54, 0.01));
    expect(list.calls, 1);
  });

  testWidgets('37 pull to refresh: leaving mid-refresh or mid-wait is clean', (
    tester,
  ) async {
    final list = await _pump(tester);
    final g = await _pull(tester, 100);
    await g.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    list.request.complete();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
