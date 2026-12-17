import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g1_support.dart';

class _HeroHost extends StatefulWidget {
  const _HeroHost({required this.dismissals});
  final List<int> dismissals;

  @override
  State<_HeroHost> createState() => _HeroHostState();
}

class _HeroHostState extends State<_HeroHost> {
  final GlobalKey card = GlobalKey();
  bool open = false;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned(
        left: 20,
        top: 100,
        width: 200,
        height: 100,
        child: GestureDetector(
          key: card,
          onTap: () => setState(() => open = true),
          child: const ColoredBox(color: Color(0xFF00AA00)),
        ),
      ),
      Positioned.fill(
        child: FxDragDismissHero(
          open: open,
          originKey: card,
          onDismissed: () {
            widget.dismissals.add(1);
            setState(() => open = false);
          },
          child: const ColoredBox(
            key: Key('details'),
            color: Color(0xFFFFFFFF),
            child: Center(child: Text('SAR 150')),
          ),
        ),
      ),
    ],
  );
}

const _full = Rect.fromLTWH(0, 0, 400, 600);
const _origin = Rect.fromLTWH(20, 100, 200, 100);

void main() {
  late List<int> dismissals;

  setUp(() => dismissals = <int>[]);

  Future<_HeroHostState> pumpOpen(
    WidgetTester tester, {
    bool reduce = false,
    bool app = false,
  }) async {
    await tester.pumpWidget(
      g1Host(
        _HeroHost(dismissals: dismissals),
        reduceMotion: reduce,
        app: app,
      ),
    );
    final host = tester.state<_HeroHostState>(find.byType(_HeroHost));
    await tester.tapAt(_origin.center);
    await tester.pump();
    return host;
  }

  // The drawn rect of the details view (it is scaled to fit its box).
  Rect view(WidgetTester tester) =>
      tester.getRect(find.byKey(const Key('details')));

  testWidgets('09 drag hero: opens from the card to the whole area in 475ms', (
    tester,
  ) async {
    await pumpOpen(tester);
    expect(view(tester).left, moreOrLessEquals(_origin.left, epsilon: 1));
    expect(view(tester).width, moreOrLessEquals(_origin.width, epsilon: 1));
    await tester.pump(const Duration(milliseconds: 240));
    expect(view(tester).width, inExclusiveRange(_origin.width, _full.width));
    await tester.pump(const Duration(milliseconds: 235));
    expect(view(tester), _full);
  });

  testWidgets('09 drag hero: while dragging 100 down and 50 across, the view '
      'is offset by (9.5, 78)', (tester) async {
    await pumpOpen(tester);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(_full.center);
    await gesture.moveBy(const Offset(25, 50));
    await tester.pump();
    await gesture.moveBy(const Offset(25, 50));
    await tester.pump();
    final r = view(tester);
    expect(r.center.dx - _full.center.dx, moreOrLessEquals(9.5, epsilon: 0.5));
    expect(r.center.dy - _full.center.dy, moreOrLessEquals(78, epsilon: 0.5));
    // 100 / (0.5 × 600) → scale 1 − 0.25 × 1/3.
    expect(
      r.width / _full.width,
      moreOrLessEquals(1 - 0.25 / 3, epsilon: 0.01),
    );
    await gesture.moveBy(const Offset(0, -300));
    await tester.pump();
    // Pulling up never shrinks it.
    expect(view(tester).width, moreOrLessEquals(_full.width, epsilon: 0.01));
    await gesture.moveBy(const Offset(0, 200));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('09 drag hero: a slow 40px drag springs back to full in 460ms '
      'and stays open', (tester) async {
    await pumpOpen(tester);
    await tester.pumpAndSettle();
    await tester.timedDrag(
      find.byKey(const Key('details')),
      const Offset(0, 40),
      const Duration(milliseconds: 600),
    );
    await tester.pump();
    expect(dismissals, isEmpty);
    expect(view(tester), isNot(_full));
    await tester.pump(const Duration(milliseconds: 460));
    expect(view(tester), _full);
    await tester.pumpAndSettle();
    expect(find.text('SAR 150'), findsOneWidget);
  });

  testWidgets('09 drag hero: a fast 40px drag (>520px/s) flies back into the '
      'card in 370ms and closes', (tester) async {
    await pumpOpen(tester);
    await tester.pumpAndSettle();
    await tester.fling(
      find.byKey(const Key('details')),
      const Offset(0, 40),
      1000,
    );
    await tester.pump();
    expect(dismissals, [1]);
    await tester.pump(const Duration(milliseconds: 360));
    expect(view(tester).left, moreOrLessEquals(_origin.left, epsilon: 1));
    expect(view(tester).width, moreOrLessEquals(_origin.width, epsilon: 1));
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.text('SAR 150'), findsNothing);
  });

  testWidgets('09 drag hero: a slow 100px drag closes', (tester) async {
    await pumpOpen(tester);
    await tester.pumpAndSettle();
    await tester.timedDrag(
      find.byKey(const Key('details')),
      const Offset(0, 100),
      const Duration(milliseconds: 800),
    );
    await tester.pumpAndSettle();
    expect(dismissals, [1]);
    expect(find.text('SAR 150'), findsNothing);
  });

  testWidgets('09 drag hero: touching it while it springs back catches it '
      'where it is', (tester) async {
    await pumpOpen(tester);
    await tester.pumpAndSettle();
    await tester.timedDrag(
      find.byKey(const Key('details')),
      const Offset(0, 50),
      const Duration(milliseconds: 600),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final caught = view(tester);
    final gesture = await tester.startGesture(caught.center);
    await tester.pump(const Duration(milliseconds: 100));
    expect((view(tester).center - caught.center).distance, lessThan(0.5));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('09 drag hero: Escape and the back button dismiss it', (
    tester,
  ) async {
    await pumpOpen(tester, app: true);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(dismissals, [1]);
    expect(find.text('SAR 150'), findsNothing);

    await tester.tapAt(_origin.center);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(dismissals, [1, 1]);
    expect(find.text('SAR 150'), findsNothing);
  });

  testWidgets('09 drag hero: reduced motion opens with a light fade and the '
      'same thresholds', (tester) async {
    await pumpOpen(tester, reduce: true);
    await tester.pump(const Duration(milliseconds: 16));
    expect(view(tester), _full);
    await tester.pumpAndSettle();
    await tester.timedDrag(
      find.byKey(const Key('details')),
      const Offset(0, 40),
      const Duration(milliseconds: 600),
    );
    await tester.pump();
    expect(view(tester), _full); // instant return
    expect(dismissals, isEmpty);
    await tester.timedDrag(
      find.byKey(const Key('details')),
      const Offset(0, 100),
      const Duration(milliseconds: 800),
    );
    await tester.pumpAndSettle();
    expect(dismissals, [1]);
  });

  testWidgets('09 drag hero: leaving mid-flight is clean', (tester) async {
    await pumpOpen(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
