import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const List<String> _codes = ['HELLO10', 'SAVE20', 'BREW15', 'WEEK40', 'OUD25'];

class _Host extends StatefulWidget {
  const _Host({this.reduceMotion = false, this.textScale = 1, this.log});

  final bool reduceMotion;
  final double textScale;
  final List<int>? log;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final List<GlobalKey> keys = [for (final _ in _codes) GlobalKey()];
  int selected = 1;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQueryData(
        disableAnimations: widget.reduceMotion,
        textScaler: TextScaler.linear(widget.textScale),
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: FxLoupe(
              targets: keys,
              selected: selected,
              onTargetChanged: (i) {
                widget.log?.add(i);
                setState(() => selected = i);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < _codes.length; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => selected = i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            const Expanded(child: Text('خصم')),
                            Text(
                              _codes[i],
                              key: keys[i],
                              textDirection: TextDirection.ltr,
                            ),
                            const Expanded(child: SizedBox()),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Finder get _lens => find.byType(RawMagnifier);

Offset _code(WidgetTester tester, int i) =>
    tester.getCenter(find.text(_codes[i]).first);

Future<void> _setWidth(WidgetTester tester, double width) async {
  tester.view
    ..physicalSize = Size(width, 700)
    ..devicePixelRatio = 1;
  await tester.pump();
}

void main() {
  testWidgets('44 loupe: it starts on SAVE20, magnifies 1.78× around its own '
      'centre, and is 121 px across', (tester) async {
    await _setWidth(tester, 390);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const _Host());
    await tester.pump();
    final lens = tester.widget<RawMagnifier>(_lens);
    expect(lens.magnificationScale, 1.78);
    // The sampling point is the lens centre itself.
    expect(lens.focalPointOffset, Offset.zero);
    expect(tester.getSize(_lens), const Size(121, 121));
    expect((tester.getCenter(_lens) - _code(tester, 1)).distance, lessThan(1));
  });

  testWidgets('44 loupe: tapping HELLO10, then OUD25, glides the lens onto '
      'that code in 370 ms', (tester) async {
    await _setWidth(tester, 390);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const _Host());
    await tester.pump();
    for (final row in [0, 4]) {
      final start = tester.getCenter(_lens);
      await tester.tap(find.text('خصم').at(row));
      await tester.pump(); // the move starts on this frame
      await tester.pump(const Duration(milliseconds: 185));
      final mid = tester.getCenter(_lens);
      final target = _code(tester, row);
      expect((mid - start).distance, greaterThan(1));
      expect((mid - target).distance, greaterThan(1));
      await tester.pump(const Duration(milliseconds: 185));
      expect((tester.getCenter(_lens) - target).distance, lessThan(1));
      // The table itself has not moved or resized.
      expect(tester.getSize(find.text(_codes[row]).first).height, 14);
    }
  });

  testWidgets('44 loupe: a new tap mid-move starts from where the lens is', (
    tester,
  ) async {
    await _setWidth(tester, 390);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const _Host());
    await tester.pump();
    await tester.tap(find.text('خصم').at(4));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final before = tester.getCenter(_lens);
    await tester.tap(find.text('خصم').at(0));
    await tester.pump();
    expect((tester.getCenter(_lens) - before).distance, lessThan(4));
    await tester.pump(const Duration(milliseconds: 370));
    expect((tester.getCenter(_lens) - _code(tester, 0)).distance, lessThan(1));
  });

  testWidgets('44 loupe: dragging moves the lens with the finger in every '
      'frame and reports the code it lands on', (tester) async {
    await _setWidth(tester, 390);
    addTearDown(tester.view.reset);
    final log = <int>[];
    await tester.pumpWidget(_Host(log: log));
    await tester.pump();
    final gesture = await tester.startGesture(tester.getCenter(_lens));
    await gesture.moveBy(const Offset(0, 30)); // win the pan slop
    await tester.pump();
    var expected = tester.getCenter(_lens);
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(-3, 12));
      await tester.pump();
      expected += const Offset(-3, 12);
      final lens = tester.getCenter(_lens);
      expect((lens - expected).distance, lessThan(0.01));
      // Still sampling at its centre.
      expect(tester.widget<RawMagnifier>(_lens).focalPointOffset, Offset.zero);
    }
    await gesture.up();
    expect(log, isNotEmpty);
    expect(log.last, greaterThan(1));
  });

  testWidgets('44 loupe: after the width changes from 390 to 320 it stays on '
      'the selected code, and the text keeps its size', (tester) async {
    await _setWidth(tester, 390);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const _Host());
    await tester.pump();
    await tester.tap(find.text('خصم').at(3));
    await tester.pumpAndSettle();
    final size = tester.getSize(find.text('WEEK40'));
    final before = _code(tester, 3);

    await _setWidth(tester, 320);
    await tester.pump();
    final after = _code(tester, 3);
    expect((after - before).distance, greaterThan(10), reason: 'it moved');
    expect((tester.getCenter(_lens) - after).distance, lessThan(1));
    expect(tester.getSize(find.text('WEEK40')), size);
  });

  testWidgets('44 loupe: under reduced motion a tap moves the lens at once', (
    tester,
  ) async {
    await _setWidth(tester, 390);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const _Host(reduceMotion: true));
    await tester.pump();
    await tester.tap(find.text('خصم').at(0));
    await tester.pump();
    await tester.pump();
    expect((tester.getCenter(_lens) - _code(tester, 0)).distance, lessThan(1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('44 loupe: with large text the lens grows to fit the code', (
    tester,
  ) async {
    await _setWidth(tester, 736);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const _Host(textScale: 4));
    await tester.pump();
    await tester.pump();
    final codeHeight = tester.getSize(find.text('SAVE20')).height;
    expect(
      tester.getSize(_lens).width,
      greaterThanOrEqualTo(1.4 * codeHeight * 1.78 - 0.01),
    );
    expect(tester.getSize(_lens).width, greaterThan(121));
  });

  testWidgets('44 loupe: the lens is hidden from screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const _Host());
    await tester.pump();
    // The table reads as usual, once; the lens adds nothing.
    expect(find.bySemanticsLabel(RegExp('SAVE20')), findsOneWidget);
    expect(
      find.ancestor(of: _lens, matching: find.byType(ExcludeSemantics)),
      findsWidgets,
    );
    handle.dispose();
  });
}
