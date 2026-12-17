import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

class _Log {
  final List<int> commits = [];
  int ends = 0;
  int insufficient = 0;
}

/// A parent that owns the balance, as an app would.
class _Host extends StatefulWidget {
  const _Host({
    required this.log,
    this.reduceMotion = false,
    this.direction = TextDirection.rtl,
  });

  final _Log log;
  final bool reduceMotion;
  final TextDirection direction;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int gifts = 200;

  void setGifts(int value) => setState(() => gifts = value);

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQueryData(disableAnimations: widget.reduceMotion),
      child: Directionality(
        textDirection: widget.direction,
        child: Center(
          child: SizedBox(
            width: 360,
            child: FxConnectedVessels(
              value: gifts,
              labels: const ['Gifts', 'Purchases'],
              onChanged: (v) {
                widget.log.commits.add(v);
                setState(() => gifts = v);
              },
              onAnimationEnd: () => widget.log.ends++,
              onInsufficient: () => widget.log.insufficient++,
            ),
          ),
        ),
      ),
    );
  }
}

/// The two numbers shown, first vessel then second.
(int, int) _shown(WidgetTester tester) {
  final numbers = tester
      .widgetList<Text>(
        find.descendant(
          of: find.byType(FxConnectedVessels),
          matching: find.byType(Text),
        ),
      )
      .map((t) => int.tryParse(t.data ?? ''))
      .whereType<int>()
      .toList();
  expect(numbers, hasLength(2));
  return (numbers[0], numbers[1]);
}

Finder _vessel(String name) => find.bySemanticsLabel('Move 100 to $name');

void main() {
  testWidgets('43 vessels: tapping Gifts keeps 200/400 at 100 ms and shows '
      '300/300 at 1117 ms; the shown total is 600 and never negative in every '
      'frame', (tester) async {
    final log = _Log();
    await tester.pumpWidget(_Host(log: log));
    expect(_shown(tester), (200, 400));

    await tester.tap(_vessel('Gifts'));
    // The commit happens at once, before any animation.
    expect(log.commits, [300]);
    await tester.pump(); // the transfer starts on this frame
    await tester.pump(const Duration(milliseconds: 100));
    expect(_shown(tester), (200, 400));

    var elapsed = 100;
    while (elapsed < 1117) {
      final step = 1117 - elapsed < 4 ? 1117 - elapsed : 4;
      await tester.pump(Duration(milliseconds: step));
      elapsed += step;
      final (a, b) = _shown(tester);
      expect(a + b, 600);
      expect(a, greaterThanOrEqualTo(0));
      expect(b, greaterThanOrEqualTo(0));
    }
    expect(_shown(tester), (300, 300));
    expect(log.ends, 0, reason: 'the surfaces are still settling');
    await tester.pump(const Duration(milliseconds: 360));
    expect(log.ends, 1);
    expect(_shown(tester), (300, 300));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('43 vessels: Purchases three times in a row goes 100/500, '
      '0/600, then shows the notice and stays 0/600 with no flow', (
    tester,
  ) async {
    final log = _Log();
    await tester.pumpWidget(_Host(log: log));
    await tester.tap(_vessel('Purchases'));
    await tester.pumpAndSettle();
    expect(_shown(tester), (100, 500));
    await tester.tap(_vessel('Purchases'));
    await tester.pumpAndSettle();
    expect(_shown(tester), (0, 600));

    await tester.tap(_vessel('Purchases'));
    await tester.pump();
    expect(log.insufficient, 1);
    expect(log.commits, [100, 0]);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'no flow');
    expect(_shown(tester), (0, 600));
  });

  testWidgets('43 vessels: taps during a transfer are ignored (one commit)', (
    tester,
  ) async {
    final log = _Log();
    await tester.pumpWidget(_Host(log: log));
    await tester.tap(_vessel('Gifts'));
    await tester.tap(_vessel('Gifts'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(_vessel('Purchases'));
    await tester.tap(_vessel('Gifts'));
    await tester.pumpAndSettle();
    expect(log.commits, [300]);
    expect(_shown(tester), (300, 300));
  });

  testWidgets('43 vessels: an external change mid-transfer continues from '
      'what is on screen', (tester) async {
    final log = _Log();
    await tester.pumpWidget(_Host(log: log));
    await tester.tap(_vessel('Gifts'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final (midA, _) = _shown(tester);
    expect(midA, inExclusiveRange(200, 300));
    // The app reverts the balance (e.g. the server refused).
    tester.state<_HostState>(find.byType(_Host)).setGifts(200);
    await tester.pump();
    final (a, b) = _shown(tester);
    expect((a - midA).abs(), lessThanOrEqualTo(1));
    expect(a + b, 600);
    await tester.pumpAndSettle();
    expect(_shown(tester), (200, 400));
  });

  testWidgets('43 vessels: under reduced motion the balances change at once', (
    tester,
  ) async {
    final log = _Log();
    await tester.pumpWidget(_Host(log: log, reduceMotion: true));
    await tester.tap(_vessel('Gifts'));
    await tester.pump();
    expect(_shown(tester), (300, 300));
    expect(log.ends, 1);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('43 vessels: the first vessel sits at the start of the reading '
      'direction', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(_Host(log: _Log(), direction: direction));
      final gifts = tester.getCenter(_vessel('Gifts')).dx;
      final purchases = tester.getCenter(_vessel('Purchases')).dx;
      expect(
        gifts > purchases,
        direction == TextDirection.rtl,
        reason: '$direction',
      );
    }
  });

  testWidgets('43 vessels: leaving the screen mid-transfer keeps the commit '
      'and is clean', (tester) async {
    final log = _Log();
    await tester.pumpWidget(_Host(log: log));
    await tester.tap(_vessel('Gifts'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(log.commits, [300]);
    expect(log.ends, 0);
    expect(tester.takeException(), isNull);
  });
}
