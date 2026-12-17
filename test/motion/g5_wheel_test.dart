import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const List<String> _slots = [
  '09:00',
  '10:30',
  '12:00',
  '13:30',
  '15:00',
  '16:30',
  '18:00',
  '19:30',
  '21:00',
];

const double _extent = 48;

class _Host extends StatefulWidget {
  const _Host({
    this.start = 2,
    this.reduceMotion = false,
    this.direction = TextDirection.rtl,
    this.log,
  });

  final int start;
  final bool reduceMotion;
  final TextDirection direction;
  final List<int>? log;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late int slot = widget.start;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQueryData(disableAnimations: widget.reduceMotion),
      child: Directionality(
        textDirection: widget.direction,
        child: Center(
          child: SizedBox(
            width: 240,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FxWheelPicker(
                  items: _slots,
                  selectedIndex: slot,
                  onChanged: (i) {
                    widget.log?.add(i);
                    setState(() => slot = i);
                  },
                  height: 232,
                  itemExtent: _extent,
                  cylinderRadius: 116,
                  farRowOpacity: 0.25,
                  maxGlideItems: 2.5,
                  focusable: true,
                  selectOnTap: true,
                  semanticLabel: 'Pickup time',
                ),
                Text('Pickup: ${_slots[slot]}'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(FxWheelPicker),
        matching: find.byWidgetPredicate((w) => w is Scrollable),
      ),
    )
    .position;

double _items(WidgetTester tester) => _position(tester).pixels / _extent;

/// Pumps 1 ms frames until the wheel stops; returns the elapsed ms.
Future<int> _settle(WidgetTester tester) async {
  var ms = 0;
  while (_position(tester).isScrollingNotifier.value && ms < 3000) {
    await tester.pump(const Duration(milliseconds: 1));
    ms++;
  }
  return ms;
}

void main() {
  testWidgets('45 wheel: a slow 96 px drag up from 12:00 settles on 15:00 in '
      'about 335 ms, and the label matches', (tester) async {
    final log = <int>[];
    await tester.pumpWidget(_Host(log: log));
    expect(find.text('Pickup: 12:00'), findsOneWidget);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(FxWheelPicker)),
    );
    var time = Duration.zero;
    // Win the drag slop first: the scroll starts where it is won.
    await gesture.moveBy(const Offset(0, -20), timeStamp: time);
    final from = _items(tester);
    for (var i = 0; i < 12; i++) {
      time += const Duration(milliseconds: 40);
      await gesture.moveBy(const Offset(0, -8), timeStamp: time);
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(_items(tester) - from, closeTo(2, 0.01));
    // Nudge it off the slot so a settle is needed, then hold still.
    await gesture.moveBy(const Offset(0, -6), timeStamp: time);
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up(timeStamp: time + const Duration(milliseconds: 200));
    final remaining = (_items(tester) - _items(tester).round()).abs();
    final ms = await _settle(tester);
    expect(ms, closeTo(335 + 75 * remaining, 20));
    expect(_items(tester), closeTo(4, 1e-6));
    await tester.pump();
    expect(find.text('Pickup: 15:00'), findsOneWidget);
    expect(log, [4], reason: 'reported once, on settle');
  });

  testWidgets('45 wheel: a 5000 px/s fling glides at most 2.5 slots and '
      'settles in 335 + 75·n ms', (tester) async {
    await tester.pumpWidget(const _Host(start: 1));
    await tester.fling(find.byType(FxWheelPicker), const Offset(0, -60), 5000);
    final released = _items(tester);
    final ms = await _settle(tester);
    final landed = _items(tester);
    expect(landed, closeTo(landed.roundToDouble(), 1e-6));
    final travelled = (landed - released).abs();
    // round(position + 2.5) can be at most 3 slots away.
    expect(travelled, lessThanOrEqualTo(3));
    expect(landed, (released + 2.5).round());
    expect(ms, closeTo(335 + 75 * travelled, 20));
  });

  testWidgets('45 wheel: a hard fling past 21:00 settles on 21:00, with one '
      'time in the middle', (tester) async {
    final log = <int>[];
    await tester.pumpWidget(_Host(start: 7, log: log));
    await tester.fling(find.byType(FxWheelPicker), const Offset(0, -80), 8000);
    await _settle(tester);
    await tester.pump();
    expect(_items(tester), 8);
    expect(find.text('Pickup: 21:00'), findsOneWidget);
    expect(log, [8]);
  });

  testWidgets('45 wheel: dragging past the ends meets resistance', (
    tester,
  ) async {
    await tester.pumpWidget(const _Host(start: 0));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(FxWheelPicker)),
    );
    await gesture.moveBy(const Offset(0, 20)); // slop
    await gesture.moveBy(const Offset(0, 100));
    await tester.pump();
    expect(_position(tester).pixels, closeTo(-30, 1));
    await gesture.up();
    await _settle(tester);
    expect(_items(tester), 0);
  });

  testWidgets('45 wheel: End goes to 21:00, Home to 09:00, the arrows move '
      'one slot', (tester) async {
    await tester.pumpWidget(const _Host());
    Focus.of(tester.element(find.byType(ListWheelScrollView))).requestFocus();
    await tester.pump();
    Future<void> press(LogicalKeyboardKey key, String expected) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(find.text('Pickup: $expected'), findsOneWidget, reason: '$key');
    }

    await press(LogicalKeyboardKey.end, '21:00');
    await press(LogicalKeyboardKey.home, '09:00');
    await press(LogicalKeyboardKey.arrowDown, '10:30');
    await press(LogicalKeyboardKey.arrowUp, '09:00');
    await press(LogicalKeyboardKey.arrowUp, '09:00');
  });

  testWidgets('45 wheel: tapping a row brings it to the middle', (
    tester,
  ) async {
    await tester.pumpWidget(const _Host());
    await tester.tapAt(
      tester.getCenter(find.byType(FxWheelPicker)) + const Offset(0, _extent),
    );
    final ms = await _settle(tester);
    expect(ms, closeTo(335 + 75, 20));
    await tester.pump();
    expect(find.text('Pickup: 13:30'), findsOneWidget);
  });

  testWidgets('45 wheel: rows fade and the reader gets an adjustable value', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const _Host());
    double opacityOf(String slot) => tester
        .widget<Opacity>(
          find.ancestor(of: find.text(slot), matching: find.byType(Opacity)),
        )
        .opacity;
    expect(opacityOf('12:00'), closeTo(1, 1e-9));
    expect(opacityOf('13:30'), lessThan(1));
    expect(opacityOf('15:00'), lessThan(opacityOf('13:30')));
    expect(opacityOf('15:00'), greaterThanOrEqualTo(0.25));

    final node = tester.getSemantics(find.byType(FxWheelPicker));
    expect(node.value, '12:00');
    expect(node.label, 'Pickup time');
    tester.semantics.performAction(
      find.semantics.byLabel('Pickup time'),
      SemanticsAction.increase,
    );
    await tester.pumpAndSettle();
    expect(find.text('Pickup: 13:30'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('45 wheel: under reduced motion it lands on the nearest slot at '
      'once, with no glide', (tester) async {
    await tester.pumpWidget(const _Host(reduceMotion: true));
    await tester.fling(find.byType(FxWheelPicker), const Offset(0, -60), 5000);
    final released = _items(tester);
    await tester.pump();
    await tester.pump();
    expect(_items(tester), released.roundToDouble());
    expect(_position(tester).isScrollingNotifier.value, isFalse);
  });

  testWidgets('45 wheel: grabbing it mid-glide stops it where it is', (
    tester,
  ) async {
    await tester.pumpWidget(const _Host());
    await tester.fling(find.byType(FxWheelPicker), const Offset(0, -60), 5000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final before = _items(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(FxWheelPicker)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(_items(tester), closeTo(before, 1e-6));
    await gesture.up();
    await _settle(tester);
    expect(_items(tester), closeTo(_items(tester).roundToDouble(), 1e-6));
  });

  testWidgets('45 wheel: works the same in LTR', (tester) async {
    await tester.pumpWidget(const _Host(direction: TextDirection.ltr));
    await tester.drag(find.byType(FxWheelPicker), const Offset(0, -48));
    await _settle(tester);
    await tester.pump();
    expect(find.text('Pickup: 13:30'), findsOneWidget);
  });

  testWidgets('45 wheel: the plain FxWheelPicker keeps its defaults', (
    tester,
  ) async {
    final log = <int>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 200,
            child: FxWheelPicker(
              items: _slots,
              selectedIndex: 2,
              onChanged: log.add,
            ),
          ),
        ),
      ),
    );
    final wheel = tester.widget<ListWheelScrollView>(
      find.byType(ListWheelScrollView),
    );
    expect(wheel.physics, isA<FixedExtentScrollPhysics>());
    expect(wheel.diameterRatio, 1.4);
    expect(wheel.itemExtent, 40);
    expect(tester.getSize(find.byType(FxWheelPicker)).height, 160);
    expect(
      find.descendant(
        of: find.byType(FxWheelPicker),
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(FxWheelPicker),
        matching: find.byType(FocusableActionDetector),
      ),
      findsNothing,
    );
    // Still reports as items pass the centre, not only on settle.
    await tester.drag(find.byType(FxWheelPicker), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(log.length, greaterThan(1));
  });
}
