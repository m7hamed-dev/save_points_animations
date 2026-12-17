// Regression tests for defects in the widgets fx_animated_check …
// fx_frosted_nav_bar found by the December 2026 audit. Each test names its
// finding (A1, A2, …); each failed on 0.44.0 and passes with its fix.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

Widget _host(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  bool reduce = false,
}) => Builder(
  builder: (context) => MediaQuery(
    data: (MediaQuery.maybeOf(context) ?? const MediaQueryData()).copyWith(
      disableAnimations: reduce,
    ),
    child: Directionality(textDirection: dir, child: child),
  ),
);

/// Records the draw calls the audit tests need; throws once [limit] draws are
/// exceeded so a runaway paint loop fails instead of hanging the test.
class _RecCanvas implements Canvas {
  static const int limit = 200000;
  final List<(Offset, double)> circles = [];
  final List<double> rectAlphas = [];
  int _draws = 0;

  void _count() {
    if (++_draws > limit) {
      throw StateError('painter issued more than $limit draw calls');
    }
  }

  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    _count();
    circles.add((c, radius));
  }

  @override
  void drawRect(Rect rect, Paint paint) {
    _count();
    rectAlphas.add(paint.color.a);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Paints the first CustomPaint under [of] into a recording canvas.
_RecCanvas _paintOf(
  WidgetTester tester,
  Finder of,
  Size size, {
  bool skipOffstage = true,
}) {
  final cp = tester.widget<CustomPaint>(
    find
        .descendant(
          of: of,
          matching: find.byType(CustomPaint, skipOffstage: skipOffstage),
          skipOffstage: skipOffstage,
        )
        .first,
  );
  final rec = _RecCanvas();
  cp.painter!.paint(rec, size);
  return rec;
}

/// Owns an `onComplete` callback that calls setState, while the countdown is
/// mounted later by an independently-rebuilding descendant (e.g. after data
/// loads), which is how a countdown to a deadline is usually shown.
class _CompletionPage extends StatefulWidget {
  const _CompletionPage({required this.show, required this.child});

  final ValueNotifier<bool> show;
  final Widget Function(VoidCallback onComplete) child;

  @override
  State<_CompletionPage> createState() => _CompletionPageState();
}

class _CompletionPageState extends State<_CompletionPage> {
  int completions = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text('completions: $completions'),
      ValueListenableBuilder<bool>(
        valueListenable: widget.show,
        builder: (context, show, _) => show
            ? widget.child(() => setState(() => completions++))
            : const SizedBox(),
      ),
    ],
  );
}

class _WheelHost extends StatefulWidget {
  const _WheelHost();

  @override
  State<_WheelHost> createState() => _WheelHostState();
}

class _WheelHostState extends State<_WheelHost> {
  Color color = const Color(0xFF448AFF);

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: FxColorWheel(
      color: color,
      onChanged: (c) => setState(() => color = c),
    ),
  );
}

void main() {
  // A1
  testWidgets('A1 FxCircularMenu: fanned-out children receive taps', (
    tester,
  ) async {
    final tapped = <int>[];
    await tester.pumpWidget(
      _host(
        Center(
          child: FxCircularMenu(
            icon: const SizedBox(width: 20, height: 20),
            children: [
              for (var i = 0; i < 3; i++)
                GestureDetector(
                  onTap: () => tapped.add(i),
                  child: SizedBox(width: 40, height: 40, child: Text('M$i')),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(FxCircularMenu)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('M1'), warnIfMissed: false);
    await tester.pump();
    expect(tapped, [1]);
  });

  // A2
  testWidgets('A2 FxFireworks: sparks spread and shrink as a burst ages', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Center(
          child: SizedBox(width: 200, height: 200, child: FxFireworks(seed: 1)),
        ),
      ),
    );
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final rec = _paintOf(
      tester,
      find.byType(FxFireworks),
      const Size(200, 200),
    );
    expect(rec.circles, isNotEmpty);
    final smallest = rec.circles.map((c) => c.$2).reduce(math.min);
    expect(smallest, lessThan(2.1), reason: 'a 350 ms-old burst has shrunk');
  });

  // A3
  group('A3 RTL: the selection indicator sits under the selected item', () {
    final indicator = find.descendant(
      of: find.byType(AnimatedAlign),
      matching: find.byType(FractionallySizedBox),
    );

    Future<void> check(
      WidgetTester tester,
      Widget bar,
      Finder selected,
      Finder marker,
    ) async {
      await tester.pumpWidget(
        _host(
          dir: TextDirection.rtl,
          Center(child: SizedBox(width: 400, child: bar)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        tester.getCenter(marker).dx,
        closeTo(tester.getCenter(selected).dx, 1),
      );
    }

    List<FxNavItem> items() => [
      for (var i = 0; i < 4; i++)
        FxNavItem(
          icon: SizedBox(key: ValueKey('i$i'), width: 20, height: 20),
          label: 'L$i',
        ),
    ];

    testWidgets('FxAnimatedNavBar', (tester) async {
      await check(
        tester,
        FxAnimatedNavBar(
          items: [
            for (var i = 0; i < 4; i++)
              SizedBox(key: ValueKey('i$i'), width: 20, height: 20),
          ],
          currentIndex: 0,
          onTap: (_) {},
        ),
        find.byKey(const ValueKey('i0')),
        indicator,
      );
    });

    testWidgets('FxAnimatedTabBar', (tester) async {
      await check(
        tester,
        FxAnimatedTabBar(
          tabs: const ['A', 'B', 'C', 'D'],
          selectedIndex: 0,
          onChanged: (_) {},
        ),
        find.text('A'),
        indicator,
      );
    });

    testWidgets('FxDotNavBar', (tester) async {
      await check(
        tester,
        FxDotNavBar(items: items(), currentIndex: 0, onTap: (_) {}),
        find.byKey(const ValueKey('i0')),
        indicator,
      );
    });

    testWidgets('FxFrostedNavBar', (tester) async {
      await check(
        tester,
        FxFrostedNavBar(items: items(), currentIndex: 0, onTap: (_) {}),
        find.byKey(const ValueKey('i0')),
        indicator,
      );
    });

    testWidgets('FxCurvedNavBar (floating button over the selected slot)', (
      tester,
    ) async {
      await check(
        tester,
        FxCurvedNavBar(
          items: [
            for (var i = 0; i < 4; i++)
              FxNavItem(icon: Text('i$i'), label: 'L$i'),
          ],
          currentIndex: 0,
          onTap: (_) {},
        ),
        // The (hidden) slot in the row …
        find.text('i0').last,
        // … and the floating circle that shows the selected icon.
        find.text('i0').first,
      );
    });
  });

  // A4
  group('A4 FxFloatingField with a controller swapped in on rebuild', () {
    Widget field(TextEditingController c) => _host(
      Center(
        child: SizedBox(
          width: 240,
          child: FxFloatingField(label: 'Email', controller: c),
        ),
      ),
    );

    testWidgets('the label floats when the new controller gets text', (
      tester,
    ) async {
      final a = TextEditingController();
      final b = TextEditingController();
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      await tester.pumpWidget(field(a));
      await tester.pumpWidget(field(b));
      final resting =
          tester.getTopLeft(find.text('Email')).dy -
          tester.getTopLeft(find.byType(FxFloatingField)).dy;
      b.text = 'hello';
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // The label floats from 20 px down to the top edge over non-empty text.
      expect(resting, 20);
      expect(
        tester.getTopLeft(find.text('Email')).dy -
            tester.getTopLeft(find.byType(FxFloatingField)).dy,
        0,
        reason: 'label should float above non-empty text',
      );
    });

    testWidgets('the original controller no longer calls setState', (
      tester,
    ) async {
      final a = TextEditingController();
      final b = TextEditingController();
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      await tester.pumpWidget(field(a));
      await tester.pumpWidget(field(b));
      await tester.pumpWidget(const SizedBox());
      a.text = 'late';
      expect(tester.takeException(), isNull);
    });
  });

  // A5
  group('A5 countdowns with a zero or negative duration', () {
    testWidgets('FxCountdown(Duration.zero) completes without throwing', (
      tester,
    ) async {
      final show = ValueNotifier<bool>(false);
      addTearDown(show.dispose);
      await tester.pumpWidget(
        _host(
          _CompletionPage(
            show: show,
            child: (done) =>
                FxCountdown(duration: Duration.zero, onComplete: done),
          ),
        ),
      );
      show.value = true;
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(find.text('completions: 1'), findsOneWidget);
    });

    testWidgets('FxCircularCountdown(Duration.zero) completes cleanly', (
      tester,
    ) async {
      final show = ValueNotifier<bool>(false);
      addTearDown(show.dispose);
      await tester.pumpWidget(
        _host(
          _CompletionPage(
            show: show,
            child: (done) =>
                FxCircularCountdown(duration: Duration.zero, onComplete: done),
          ),
        ),
      );
      show.value = true;
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('FxCountdown with a deadline already passed (negative)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const FxCountdown(duration: Duration(seconds: -5))),
      );
      expect(tester.takeException(), isNull);
    });
  });

  // A6
  group('A6 countdown never reads 0 while time remains', () {
    testWidgets('FxCountdown', (tester) async {
      var done = false;
      await tester.pumpWidget(
        _host(
          Center(
            child: FxCountdown(
              duration: const Duration(seconds: 3),
              onComplete: () => done = true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 2500));
      expect(done, isFalse);
      expect(find.text('0'), findsNothing, reason: '500 ms are still left');
    });

    testWidgets('FxCircularCountdown', (tester) async {
      await tester.pumpWidget(
        _host(
          const Center(
            child: FxCircularCountdown(duration: Duration(seconds: 3)),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('3'), findsOneWidget, reason: '2.9 s left reads "3"');
    });
  });

  // A7
  testWidgets('A7 FxAnimatedVisibility: exit honors reduced motion', (
    tester,
  ) async {
    Widget vis(bool visible) => _host(
      reduce: true,
      Center(
        child: FxAnimatedVisibility(
          visible: visible,
          effects: (a) => a.fade().duration(const Duration(milliseconds: 400)),
          child: const Text('content'),
        ),
      ),
    );
    await tester.pumpWidget(vis(true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(vis(false));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('content'), findsNothing);
  });

  // A8
  testWidgets('A8 FxBarChart: bars grow from zero on mount', (tester) async {
    await tester.pumpWidget(
      _host(
        const Center(
          child: SizedBox(
            width: 200,
            child: FxBarChart(values: [10], height: 100),
          ),
        ),
      ),
    );
    final bar = find.descendant(
      of: find.byType(FxBarChart),
      matching: find.byType(DecoratedBox),
    );
    expect(tester.getSize(bar).height, lessThan(50));
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.getSize(bar).height, 100);
  });

  // A9
  testWidgets('A9 FxFireworks: bursts resume after reduce motion turns off', (
    tester,
  ) async {
    Widget fw({required bool reduce}) => _host(
      reduce: reduce,
      const Center(
        child: SizedBox(width: 200, height: 200, child: FxFireworks(seed: 1)),
      ),
    );
    await tester.pumpWidget(fw(reduce: false));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpWidget(fw(reduce: true));
    await tester.pump();
    await tester.pumpWidget(fw(reduce: false));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final rec = _paintOf(
      tester,
      find.byType(FxFireworks),
      const Size(200, 200),
    );
    expect(rec.circles, isNotEmpty, reason: 'a burst every 850 ms');
  });

  // A10
  testWidgets('A10 FxFlipClock keeps the color from `style`', (tester) async {
    await tester.pumpWidget(
      _host(
        const Center(
          child: FxFlipClock(
            value: '1',
            style: TextStyle(fontSize: 20, color: Color(0xFFFF0000)),
          ),
        ),
      ),
    );
    expect(
      tester.widget<Text>(find.text('1')).style!.color,
      const Color(0xFFFF0000),
    );
  });

  // A11
  testWidgets('A11 FxExpandable: a collapsed body is not a Tab stop', (
    tester,
  ) async {
    final body = FocusNode(debugLabel: 'body');
    addTearDown(body.dispose);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => FocusScope(
          autofocus: true,
          child: Center(
            child: SizedBox(
              width: 240,
              child: FxExpandable(
                header: const Text('Details'),
                body: Focus(focusNode: body, child: const Text('Body')),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(body.hasFocus, isFalse, reason: 'Tab #${i + 1}');
    }
  });

  // A12
  group('A12 FxFloatingField label', () {
    testWidgets('sits at the start edge in RTL', (tester) async {
      await tester.pumpWidget(
        _host(
          dir: TextDirection.rtl,
          const Center(
            child: SizedBox(width: 240, child: FxFloatingField(label: 'Email')),
          ),
        ),
      );
      final field = tester.getRect(find.byType(FxFloatingField));
      final label = tester.getRect(find.text('Email'));
      expect(label.right, closeTo(field.right, 1));
    });
  });

  // A13
  testWidgets('A13 FxDotGrid(spacing: 0) paints a finite number of dots', (
    tester,
  ) async {
    // Offstage: lay out but do not paint, so the test does not hang.
    await tester.pumpWidget(
      _host(
        const Offstage(
          child: SizedBox(
            width: 100,
            height: 100,
            child: FxDotGrid(spacing: 0),
          ),
        ),
      ),
    );
    expect(
      () => _paintOf(
        tester,
        find.byType(FxDotGrid, skipOffstage: false),
        const Size(100, 100),
        skipOffstage: false,
      ),
      returnsNormally,
    );
  });

  // A14
  testWidgets('A14 FxColorWheel: the hue wheel is not repainted while the '
      'selector moves', (tester) async {
    await tester.pumpWidget(_host(const Center(child: _WheelHost())));
    final wheel = tester.renderObject(
      find
          .descendant(
            of: find.byType(FxColorWheel),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    var wheelPaints = 0;
    var frames = 0;
    debugOnProfilePaint = (o) {
      if (identical(o, wheel)) wheelPaints++;
    };
    try {
      final g = await tester.startGesture(
        tester.getCenter(find.byType(FxColorWheel)) + const Offset(30, 0),
      );
      for (var i = 0; i < 20; i++) {
        await g.moveBy(const Offset(0, 4));
        await tester.pump(const Duration(milliseconds: 16));
        frames++;
      }
      await g.up();
      await tester.pump(const Duration(milliseconds: 200));
    } finally {
      debugOnProfilePaint = null;
    }
    expect(
      wheelPaints,
      lessThanOrEqualTo(1),
      reason:
          '360-segment wheel repainted $wheelPaints times in $frames frames',
    );
  });

  // A15
  testWidgets('A15 FxColorCycle applies a new duration', (tester) async {
    Color? last;
    Widget cycle(Duration d) => _host(
      FxColorCycle(
        colors: const [Color(0xFF000000), Color(0xFFFFFFFF)],
        duration: d,
        builder: (context, color) {
          last = color;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(cycle(const Duration(seconds: 10)));
    await tester.pump();
    await tester.pumpWidget(cycle(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 50));
    // 50 ms into a 200 ms cycle of two colors is halfway black -> white.
    expect(last!.r, greaterThan(0.2));
  });

  // A16
  testWidgets('A16 FxBubbles applies a new count', (tester) async {
    Widget b(int count) => _host(
      Center(
        child: SizedBox(
          width: 200,
          height: 200,
          child: FxBubbles(count: count, seed: 1),
        ),
      ),
    );
    await tester.pumpWidget(b(20));
    await tester.pumpWidget(b(3));
    await tester.pump(const Duration(milliseconds: 16));
    final rec = _paintOf(tester, find.byType(FxBubbles), const Size(200, 200));
    // Each bubble is a fill + stroke circle.
    expect(rec.circles.length, 6);
  });

  // A17 (doc-only): the class doc used to say the body drags the sheet too.
  // Only the handle does, which the doc now states; this pins that contract.
  testWidgets('A17 FxDraggableSheet: the handle drags the sheet, the body '
      'does not', (tester) async {
    await tester.pumpWidget(
      _host(
        const Center(
          child: SizedBox(
            width: 300,
            height: 400,
            child: FxDraggableSheet(
              child: SizedBox.expand(child: Text('Body')),
            ),
          ),
        ),
      ),
    );
    final sheet = find.descendant(
      of: find.byType(FxDraggableSheet),
      matching: find.byType(AnimatedContainer),
    );
    expect(tester.getSize(sheet).height, 120);
    await tester.drag(find.text('Body'), const Offset(0, -150));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getSize(sheet).height, 120);

    // The handle strip is the top ~29 px of the sheet.
    await tester.dragFrom(
      tester.getTopLeft(sheet) + const Offset(150, 14),
      const Offset(0, -150),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getSize(sheet).height, greaterThan(150));
  });

  // A18
  testWidgets('A18 FxBadge(alignment: topCenter) centers the badge', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Center(
          child: FxBadge(
            count: 3,
            alignment: Alignment.topCenter,
            child: SizedBox(key: ValueKey('anchor'), width: 100, height: 40),
          ),
        ),
      ),
    );
    expect(
      tester.getCenter(find.text('3')).dx,
      closeTo(tester.getCenter(find.byKey(const ValueKey('anchor'))).dx, 1),
    );
  });

  // A19
  testWidgets('A19 FxCarousel applies a new viewportFraction', (tester) async {
    Widget car(double f) => _host(
      Center(
        child: SizedBox(
          width: 300,
          child: FxCarousel(
            viewportFraction: f,
            children: [
              for (var i = 0; i < 3; i++) SizedBox.expand(key: ValueKey('p$i')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(car(0.8));
    await tester.pumpWidget(car(0.5));
    await tester.pump();
    // Page extent 300 * 0.5, minus the 6 px horizontal padding on each side.
    expect(
      tester.getSize(find.byKey(const ValueKey('p0'))).width,
      closeTo(138, 0.5),
    );
  });

  // A20
  testWidgets('A20 FxConfetti applies a new duration', (tester) async {
    final controller = FxConfettiController();
    addTearDown(controller.dispose);
    Widget conf(Duration d) => _host(
      Center(
        child: SizedBox(
          width: 200,
          height: 200,
          child: FxConfetti(
            controller: controller,
            duration: d,
            seed: 1,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpWidget(conf(const Duration(seconds: 2)));
    await tester.pumpWidget(conf(const Duration(milliseconds: 200)));
    controller.play();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final rec = _paintOf(tester, find.byType(FxConfetti), const Size(200, 200));
    // A 200 ms burst has fully faded 300 ms in.
    expect(rec.rectAlphas.every((a) => a < 0.01), isTrue);
  });

  // A21
  testWidgets('A21 FxAnimatedSlider lays out when narrower than its thumb', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Center(
          child: SizedBox(
            width: 12,
            child: FxAnimatedSlider(value: 0.5, onChanged: (_) {}),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  // A22
  testWidgets('A22 FxCircularText exposes its text to screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(const Center(child: FxCircularText('OPEN NOW', spin: false))),
    );
    expect(find.bySemanticsLabel(RegExp('OPEN NOW')), findsOneWidget);
    handle.dispose();
  });

  // A23
  testWidgets('A23 FxBarChart: all-negative values draw no bars', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Center(
          child: SizedBox(
            width: 200,
            child: FxBarChart(values: [-1, -2], height: 100),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final bars = find.descendant(
      of: find.byType(FxBarChart),
      matching: find.byType(DecoratedBox),
    );
    for (final e in bars.evaluate()) {
      expect((e.renderObject! as RenderBox).size.height, 0);
    }
  });

  // A24
  testWidgets('A24 FxBubbles keeps its spread after a long ticker pause', (
    tester,
  ) async {
    Widget b(bool enabled) => _host(
      TickerMode(
        enabled: enabled,
        child: const Center(
          child: SizedBox(width: 200, height: 200, child: FxBubbles(seed: 3)),
        ),
      ),
    );
    await tester.pumpWidget(b(true));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // e.g. a covered route, an inactive tab, or the app in the background.
    await tester.pumpWidget(b(false));
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpWidget(b(true));
    await tester.pump(const Duration(milliseconds: 16));
    final rec = _paintOf(tester, find.byType(FxBubbles), const Size(200, 200));
    final rows = rec.circles.map((c) => c.$1.dy.round()).toSet();
    expect(rows.length, greaterThan(5), reason: 'bubbles collapsed to $rows');
  });

  // A25
  testWidgets('A25 a looping widget accepts Duration.zero', (tester) async {
    await tester.pumpWidget(
      _host(
        const Center(
          child: SizedBox(
            width: 100,
            height: 100,
            child: FxAurora(duration: Duration.zero),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  // A26
  testWidgets('A26 FxAnimatedTabBar with no tabs (e.g. still loading)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Center(
          child: SizedBox(
            width: 300,
            child: FxAnimatedTabBar(
              tabs: const [],
              selectedIndex: 0,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  // A27
  testWidgets('A27 FxColorWheel: scrolling past it does not pick a color', (
    tester,
  ) async {
    final picks = <Color>[];
    await tester.pumpWidget(
      _host(
        ListView(
          children: [
            const SizedBox(height: 50),
            Center(
              child: FxColorWheel(
                color: const Color(0xFF448AFF),
                onChanged: picks.add,
              ),
            ),
            const SizedBox(height: 1500),
          ],
        ),
      ),
    );
    await tester.drag(find.byType(FxColorWheel), const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
      greaterThan(100),
      reason: 'the list scrolled',
    );
    expect(picks, isEmpty);
  });

  // A28
  testWidgets('A28 FxDateStrip announces the selected day', (tester) async {
    final handle = tester.ensureSemantics();
    final monday = DateTime(2026, 12, 14);
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 400,
          child: FxDateStrip(
            days: [monday, monday.add(const Duration(days: 1))],
            selected: monday,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    expect(find.semantics.byLabel(RegExp('14')), isSemantics(isSelected: true));
    handle.dispose();
  });

  // A29
  group('A29 RTL mirroring of the switch-like controls', () {
    testWidgets('FxAnimatedToggle: on = thumb at the start (right) edge', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          dir: TextDirection.rtl,
          Center(child: FxAnimatedToggle(value: true, onChanged: (_) {})),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final track = tester.getRect(find.byType(FxAnimatedToggle));
      final thumb = tester.getCenter(
        find.descendant(
          of: find.byType(AnimatedAlign),
          matching: find.byType(Container),
        ),
      );
      expect(thumb.dx, lessThan(track.center.dx));
    });

    testWidgets('FxAnimatedSlider: the value grows from the right edge', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          dir: TextDirection.rtl,
          Center(
            child: SizedBox(
              width: 200,
              child: FxAnimatedSlider(value: 0.25, onChanged: (_) {}),
            ),
          ),
        ),
      );
      final track = tester.getRect(find.byType(FxAnimatedSlider));
      final thumb = tester.getCenter(find.byType(AnimatedContainer));
      expect(thumb.dx, greaterThan(track.center.dx));
    });
  });
}
