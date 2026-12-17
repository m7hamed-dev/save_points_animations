import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g1_support.dart';

class _StaggerHost extends StatefulWidget {
  const _StaggerHost();

  @override
  State<_StaggerHost> createState() => _StaggerHostState();
}

class _StaggerHostState extends State<_StaggerHost> {
  int replays = 0;

  void replay() => setState(() => replays++);

  @override
  Widget build(BuildContext context) => Column(
    children:
        [
              for (final id in ['1', '2', '3'])
                SizedBox(
                  key: ValueKey(id),
                  height: 80,
                  width: 200,
                  child: Text('Offer $id'),
                ),
            ]
            .animateList()
            .fade()
            // Moves before the scale, so the offsets stay exact pixels.
            .moveY(16)
            .effect(const MoveEffect(beginX: -36, directional: true))
            .scale(begin: 0.94)
            .interval(const Duration(milliseconds: 145))
            .duration(const Duration(milliseconds: 600))
            .curve(FxCurves.glide)
            .replay(replays)
            .build(),
  );
}

void main() {
  // Offset of a card from its resting place, and its scale.
  (Offset, double) pose(WidgetTester tester, String id, Rect rest) {
    final r = tester.getRect(find.byKey(ValueKey(id)));
    return (r.center - rest.center, r.width / rest.width);
  }

  Future<Map<String, Rect>> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    return {
      for (final id in ['1', '2', '3'])
        id: tester.getRect(find.byKey(ValueKey(id))),
    };
  }

  for (final direction in TextDirection.values) {
    testWidgets('07 staggered entrance (${direction.name}): cards start at '
        '0, 145 and 290ms from +36px toward the reading start, +16px, 0.94', (
      tester,
    ) async {
      await tester.pumpWidget(
        g1Host(const _StaggerHost(), direction: direction),
      );
      final rest = await settle(tester);
      tester.state<_StaggerHostState>(find.byType(_StaggerHost)).replay();
      await tester.pump();
      // Next frame: all three back at their start pose.
      final fromStart = direction == TextDirection.rtl ? 36.0 : -36.0;
      for (final id in ['1', '2', '3']) {
        final (offset, scale) = pose(tester, id, rest[id]!);
        expect(offset.dx, moreOrLessEquals(fromStart, epsilon: 1));
        expect(offset.dy, moreOrLessEquals(16, epsilon: 1));
        expect(scale, moreOrLessEquals(0.94, epsilon: 0.01));
      }
      // Real frames (16ms): each item starts within a frame of its slot.
      await pumpFrames(tester, const Duration(milliseconds: 128));
      expect(pose(tester, '1', rest['1']!).$1.dx.abs(), lessThan(35));
      expect(
        pose(tester, '2', rest['2']!).$1.dx,
        moreOrLessEquals(fromStart, epsilon: 1),
      );
      await pumpFrames(tester, const Duration(milliseconds: 144)); // 272ms
      expect(pose(tester, '2', rest['2']!).$1.dx.abs(), lessThan(35));
      expect(
        pose(tester, '3', rest['3']!).$1.dx,
        moreOrLessEquals(fromStart, epsilon: 1),
      );
      // Card 1 lands at 600ms, card 3 at 890ms.
      await pumpFrames(tester, const Duration(milliseconds: 352)); // 624ms
      expect(pose(tester, '1', rest['1']!).$1.distance, lessThan(0.5));
      expect(pose(tester, '3', rest['3']!).$1.distance, greaterThan(0.5));
      await pumpFrames(tester, const Duration(milliseconds: 288)); // 912ms
      for (final id in ['1', '2', '3']) {
        expect(pose(tester, id, rest[id]!).$1.distance, lessThan(0.5));
      }
    });
  }

  testWidgets('07 staggered entrance: replaying at 500ms resets all three in '
      'the next frame and completes 890ms later, same count and order', (
    tester,
  ) async {
    await tester.pumpWidget(g1Host(const _StaggerHost()));
    final rest = await settle(tester);
    final host = tester.state<_StaggerHostState>(find.byType(_StaggerHost));
    host.replay();
    await tester.pump();
    await pumpFrames(tester, const Duration(milliseconds: 496));
    host.replay();
    await tester.pump();
    for (final id in ['1', '2', '3']) {
      expect(
        pose(tester, id, rest[id]!).$1.dx,
        moreOrLessEquals(36, epsilon: 1),
      );
    }
    await pumpFrames(tester, const Duration(milliseconds: 890 + 32));
    for (final id in ['1', '2', '3']) {
      expect(pose(tester, id, rest[id]!).$1.distance, lessThan(0.5));
    }
    final tops = [
      '1',
      '2',
      '3',
    ].map((id) => tester.getTopLeft(find.byKey(ValueKey(id))).dy).toList();
    expect(tops, orderedEquals([...tops]..sort()));
    expect(find.textContaining('Offer'), findsNWidgets(3));
  });

  testWidgets('07 staggered entrance: without replay the items keep their '
      'own keys (default unchanged)', (tester) async {
    final items = [
      const SizedBox(key: ValueKey('a'), height: 10),
    ].animateList().fade().build();
    expect(items.single.key, isNot(const ValueKey('a')));
    expect(items.single.key, isA<ValueKey<Key>>());
  });
}
