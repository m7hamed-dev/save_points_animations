import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;
import 'package:save_points_animations/widgets.dart';

class _Host extends StatefulWidget {
  const _Host({required this.log, required this.completions, this.cardKey});

  final List<int> log;
  final List<int> completions;
  final GlobalKey<FxStampCardState>? cardKey;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Set<int> stamped = {0, 1, 2};

  void reset() => setState(() => stamped = {0, 1, 2});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FxStampCard(
            key: widget.cardKey,
            stamped: stamped,
            onStamp: (i) {
              widget.log.add(i);
              if (mounted) setState(() => stamped = {...stamped, i});
            },
            onCompleted: () => widget.completions.add(stamped.length),
          ),
          Text('${stamped.length} / 6', textDirection: TextDirection.ltr),
        ],
      ),
    );
  }
}

Widget _wrap(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  bool reduce = false,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(textDirection: direction, child: child),
);

Finder _slot(int n) => find.bySemanticsLabel('Stamp slot $n');

double _cardDip(WidgetTester tester) {
  final t = find.ancestor(
    of: find.byType(Stack).first,
    matching: find.byType(Transform),
  );
  if (t.evaluate().isEmpty) return 0;
  return tester.widget<Transform>(t.first).transform.getTranslation().y;
}

void main() {
  test('47 stamp card: ink tilt is fixed per slot, within ±10°', () {
    final tilts = [for (var i = 0; i < 12; i++) FxStampCard.inkTiltDegrees(i)];
    for (final t in tilts) {
      expect(t, inInclusiveRange(-10, 10));
    }
    expect(tilts.toSet().length, greaterThan(3), reason: 'varies by slot');
    expect(FxStampCard.inkTiltDegrees(4), FxStampCard.inkTiltDegrees(4));
  });

  testWidgets(
    '47 stamp card: the count changes once, at impact (382 ms), not at the '
    'tap; the card dips 2 px; the stamp is gone at 800 ms',
    (tester) async {
      final log = <int>[], done = <int>[];
      await tester.pumpWidget(_wrap(_Host(log: log, completions: done)));
      expect(find.text('3 / 6'), findsOneWidget);

      await tester.tap(_slot(5));
      await tester.pump(); // the stamp's first frame
      expect(find.text('3 / 6'), findsOneWidget, reason: 'not at the tap');
      await tester.pump(const Duration(milliseconds: 381));
      expect(find.text('3 / 6'), findsOneWidget);
      expect(log, isEmpty);
      await tester.pump(const Duration(milliseconds: 2));
      expect(find.text('4 / 6'), findsOneWidget);
      expect(log, [4]);

      // The paper dips by up to 2 px right after impact.
      var maxDip = 0.0;
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 10));
        final dip = _cardDip(tester);
        if (dip > maxDip) maxDip = dip;
      }
      expect(maxDip, greaterThan(1.5));
      expect(maxDip, lessThanOrEqualTo(2.0));

      // Gone at 800 ms: no more frames scheduled.
      await tester.pump(const Duration(milliseconds: 340));
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(_cardDip(tester), 0);
      expect(log, [4], reason: 'once per slot');
    },
  );

  testWidgets(
    '47 stamp card: a stamped or busy slot ignores taps (repeated taps)',
    (tester) async {
      final log = <int>[], done = <int>[];
      await tester.pumpWidget(_wrap(_Host(log: log, completions: done)));
      await tester.tap(_slot(5));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // Mid-flight: the slot is disabled.
      await tester.tap(_slot(5));
      await tester.pump(const Duration(milliseconds: 800));
      expect(log, [4]);
      // Stamped: now labelled «Stamped» and inert.
      expect(_slot(5), findsNothing);
      await tester.tap(find.bySemanticsLabel('Stamped').at(3));
      await tester.pump(const Duration(milliseconds: 800));
      expect(log, [4]);
      expect(find.text('4 / 6'), findsOneWidget);
    },
  );

  testWidgets(
    '47 stamp card: two slots stamp in parallel; completion fires only '
    'after the sixth',
    (tester) async {
      final log = <int>[], done = <int>[];
      await tester.pumpWidget(_wrap(_Host(log: log, completions: done)));
      await tester.tap(_slot(6));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(_slot(4));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(log, [5]);
      expect(done, isEmpty);
      await tester.pump(const Duration(milliseconds: 100));
      expect(log, [5, 3]);
      expect(done, isEmpty, reason: 'five of six');
      await tester.pump(const Duration(milliseconds: 800));
      await tester.tap(_slot(5));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 381));
      expect(done, isEmpty);
      await tester.pump(const Duration(milliseconds: 2));
      expect(done, hasLength(1));
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('6 / 6'), findsOneWidget);
    },
  );

  testWidgets(
    '47 stamp card: leaving before impact still stamps, after the tree is '
    'unlocked',
    (tester) async {
      final log = <int>[];
      var stamped = <int>{0, 1, 2};
      await tester.pumpWidget(
        _wrap(
          FxStampCard(
            stamped: stamped,
            onStamp: (i) => stamped = {...stamped, i},
          ),
        ),
      );
      await tester.tap(_slot(5));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpWidget(_wrap(const SizedBox()));
      await tester.pump();
      log.addAll(stamped);
      expect(tester.takeException(), isNull);
      expect(log, contains(4));
    },
  );

  testWidgets(
    '47 stamp card: reduced motion stamps at once with a fade, no stamp',
    (tester) async {
      final log = <int>[], done = <int>[];
      await tester.pumpWidget(
        _wrap(_Host(log: log, completions: done), reduce: true),
      );
      await tester.tap(_slot(5));
      await tester.pump();
      expect(log, [4]);
      expect(find.text('4 / 6'), findsOneWidget);
      // Only the 150 ms fade runs.
      await tester.pump(const Duration(milliseconds: 160));
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  testWidgets('47 stamp card: slots follow the reading direction (RTL)', (
    tester,
  ) async {
    final log = <int>[], done = <int>[];
    await tester.pumpWidget(
      _wrap(
        _Host(log: log, completions: done),
        direction: TextDirection.rtl,
      ),
    );
    final first = tester.getCenter(find.bySemanticsLabel('Stamped').first);
    final fourth = tester.getCenter(_slot(4));
    final sixth = tester.getCenter(_slot(6));
    expect(sixth.dx, lessThan(fourth.dx), reason: 'right to left');
    expect(
      first.dx,
      greaterThan(tester.getCenter(find.byType(FxStampCard)).dx),
    );
  });

  testWidgets('47 stamp card: stamp() and Enter stamp like a tap', (
    tester,
  ) async {
    final log = <int>[], done = <int>[];
    final key = GlobalKey<FxStampCardState>();
    await tester.pumpWidget(
      MaterialApp(
        home: _Host(log: log, completions: done, cardKey: key),
      ),
    );
    key.currentState!.stamp(3);
    key.currentState!.stamp(3);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(log, [3]);
    await tester.pump(const Duration(milliseconds: 500));
    // Tab to the first empty slot, Enter.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(log, [3, 4]);
    await tester.pump(const Duration(milliseconds: 500));
  });
}
