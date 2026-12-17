// Regression tests for defects in the widgets fx_ripple … fx_wizard_steps
// found by the December 2026 audit. Each test names its finding (D1, D2, …,
// S1–S3); each failed on 0.44.0 and passes with its fix. D30 was resolved as
// documentation (unique keys, as with Dismissible), so its test covers the
// documented keyed usage.
//
// Bugs that already had a skipped test in test/catalog/ (FxRipple,
// FxRippleGrid, FxScrollProgress, FxSpinWheelController, FxSpeedDial) are
// covered there, now un-skipped.

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

Widget _host(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  bool reduce = false,
  bool center = true,
}) {
  return MediaQuery(
    data: MediaQueryData(
      textScaler: TextScaler.noScaling,
      disableAnimations: reduce,
    ),
    child: Directionality(
      textDirection: dir,
      child: DefaultTextStyle(
        style: const TextStyle(fontSize: 14, color: Color(0xFF222222)),
        child: center ? Center(child: child) : child,
      ),
    ),
  );
}

/// Tracks CurvedAnimations that were created but not yet disposed, via the
/// framework's memory-allocation events (enabled in debug / tests).
class _CurvedTracker {
  final Set<Object> live = <Object>{};

  void _on(ObjectEvent event) {
    if (event.object is! CurvedAnimation) return;
    if (event is ObjectCreated) {
      live.add(event.object);
    } else if (event is ObjectDisposed) {
      live.remove(event.object);
    }
  }

  void start() => FlutterMemoryAllocations.instance.addListener(_on);
  void stop() => FlutterMemoryAllocations.instance.removeListener(_on);
}

class _Probe extends StatefulWidget {
  const _Probe(this.id);
  final int id;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  late final int bornAs;

  @override
  void initState() {
    super.initState();
    bornAs = widget.id;
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 200, height: 140, child: Text('card ${widget.id}'));
}

Future<void> _hover(WidgetTester tester, Offset at) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await tester.pump();
  await gesture.moveTo(at);
  await tester.pump();
}

Finder _boxColored(Color color) => find.byWidgetPredicate(
  (w) =>
      w is DecoratedBox &&
      w.decoration is BoxDecoration &&
      (w.decoration as BoxDecoration).color == color,
);

List<Widget> _rows() => [
  for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('Row $i')),
];

void main() {
  // ── D1 ────────────────────────────────────────────────────────────────
  testWidgets('D1 FxThemeToggle: the sun thumb is visible in day mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(FxThemeToggle(isDark: false, onChanged: (_) {})),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final sun = find.descendant(
      of: find.byType(FxThemeToggle),
      matching: _boxColored(const Color(0xFFFFD54F)),
    );
    expect(sun, findsOneWidget);
    // thumb = height (36) - 8
    expect(tester.getSize(sun), const Size(28, 28));
  });

  // ── D2 ────────────────────────────────────────────────────────────────
  testWidgets('D2 FxTypeLoop: switching to a shorter phrase does not throw', (
    tester,
  ) async {
    const speed = Duration(milliseconds: 50);
    await tester.pumpWidget(
      _host(const FxTypeLoop(phrases: ['Hello world'], typeSpeed: speed)),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(speed);
    }
    await tester.pumpWidget(
      _host(const FxTypeLoop(phrases: ['Hi'], typeSpeed: speed)),
    );
    final error = tester.takeException();
    await tester.pumpWidget(const SizedBox()); // cancel the periodic timer
    expect(error, isNull);
  });

  // ── D3 ────────────────────────────────────────────────────────────────
  testWidgets('D3 FxTimeline: connector lines between entries are visible', (
    tester,
  ) async {
    const color = Color(0xFF448AFF);
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 300,
          child: FxTimeline(
            items: [Text('Ordered'), Text('Shipped'), Text('Delivered')],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final lineColor = color.withValues(alpha: 0.4);
    final lines = find.descendant(
      of: find.byType(FxTimeline),
      matching: find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == lineColor,
      ),
    );
    expect(lines, findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      expect(tester.getSize(lines.at(i)).height, greaterThan(0));
    }
  });

  // ── D4 ────────────────────────────────────────────────────────────────
  testWidgets('D4 FxStepProgress: completed connectors show the active fill', (
    tester,
  ) async {
    const active = Color(0xFFFF0000);
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 300,
          child: FxStepProgress(count: 3, currentStep: 2, activeColor: active),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final fills = find.byWidgetPredicate(
      (w) => w is ColoredBox && w.color == active,
    );
    expect(fills, findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      expect(tester.getSize(fills.at(i)).height, 3);
    }
  });

  // ── D5 ────────────────────────────────────────────────────────────────
  testWidgets('D5 FxSegmentedControl: in RTL the pill is under the selected '
      'segment', (tester) async {
    const pill = Color(0xFFFF0000);
    await tester.pumpWidget(
      _host(
        dir: TextDirection.rtl,
        SizedBox(
          width: 300,
          child: FxSegmentedControl(
            segments: const ['A', 'B', 'C'],
            selectedIndex: 0,
            selectedColor: pill,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(_boxColored(pill)).dx,
      closeTo(tester.getCenter(find.text('A')).dx, 5),
    );
  });

  // ── D6 ────────────────────────────────────────────────────────────────
  testWidgets('D6 FxSpotlight(followPointer) tracks the pointer inside a '
      'ListView', (tester) async {
    await tester.pumpWidget(
      _host(
        center: false,
        ListView(
          children: const [
            FxSpotlight(followPointer: true, child: SizedBox(height: 200)),
          ],
        ),
      ),
    );
    await _hover(tester, tester.getCenter(find.byType(FxSpotlight)));
    await tester.pump(const Duration(milliseconds: 50));
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(FxSpotlight),
        matching: find.byType(CustomPaint),
      ),
    );
    final align = (paint.painter! as dynamic).align as Alignment;
    expect(align.x, closeTo(0, 0.05));
    expect(align.y, closeTo(0, 0.05), reason: 'pointer is at the center');
  });

  testWidgets('D6 FxTiltGlareCard tilts toward the pointer inside a ListView', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        center: false,
        ListView(
          children: const [FxTiltGlareCard(child: SizedBox(height: 200))],
        ),
      ),
    );
    await _hover(tester, tester.getCenter(find.byType(FxTiltGlareCard)));
    await tester.pump(const Duration(milliseconds: 200));
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(FxTiltGlareCard),
        matching: find.byType(CustomPaint),
      ),
    );
    final align = (paint.painter! as dynamic).align as Alignment;
    expect(align.x, closeTo(0, 0.05));
    expect(align.y, closeTo(0, 0.05), reason: 'pointer is at the center');
  });

  // ── D7 ────────────────────────────────────────────────────────────────
  testWidgets('D7 FxSpeedDial: rebuilding does not accumulate '
      'CurvedAnimations', (tester) async {
    final tracker = _CurvedTracker()..start();
    addTearDown(tracker.stop);
    Widget dial(double spacing) => _host(
      FxSpeedDial(
        icon: const SizedBox(width: 10, height: 10),
        spacing: spacing,
        children: const [Text('a'), Text('b'), Text('c')],
      ),
    );
    await tester.pumpWidget(dial(12));
    final afterFirstBuild = tracker.live.length;
    for (var i = 0; i < 20; i++) {
      await tester.pumpWidget(dial(i.isEven ? 13 : 12));
    }
    expect(
      tracker.live.length,
      afterFirstBuild,
      reason: 'live (undisposed) CurvedAnimations after 20 rebuilds',
    );
    await tester.pumpWidget(const SizedBox());
    expect(tracker.live, isEmpty, reason: 'undisposed after unmount');
  });

  // ── D8 ────────────────────────────────────────────────────────────────
  testWidgets('D8 FxRipple: a press that turns into a scroll does not fire '
      'onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        center: false,
        ListView(
          children: [
            FxRipple(onTap: () => taps++, child: const SizedBox(height: 200)),
            ..._rows(),
          ],
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(FxRipple)),
    );
    await tester.pump(const Duration(milliseconds: 150)); // > kPressTimeout
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump(const Duration(seconds: 2));
    expect(taps, 0);
  });

  // ── D9 ────────────────────────────────────────────────────────────────
  testWidgets('D9 FxSwipeCards: a card keeps its State when promoted to top', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 300,
          height: 200,
          child: FxSwipeCards(cards: [_Probe(0), _Probe(1), _Probe(2)]),
        ),
      ),
    );
    Finder card(int id) =>
        find.byWidgetPredicate((w) => w is _Probe && w.id == id);
    final asNext = tester.state<_ProbeState>(card(1));
    await tester.drag(find.text('card 0'), const Offset(250, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final asTop = tester.state<_ProbeState>(card(1));
    expect(
      asTop.bornAs,
      1,
      reason: 'card 1 is now rendered by the State created for card 0',
    );
    expect(identical(asTop, asNext), isTrue);
  });

  // ── D10 ───────────────────────────────────────────────────────────────
  testWidgets('D10 FxRotatingWords advances when the parent rebuilds with an '
      'equal (non-const) list', (tester) async {
    // A fresh (equal) list on every parent build, as in non-const call sites.
    Widget build() => _host(
      // ignore: prefer_const_constructors
      FxRotatingWords(
        // ignore: prefer_const_literals_to_create_immutables
        words: <String>['Alpha', 'Beta', 'Gamma'],
      ),
    );
    await tester.pumpWidget(build());
    final seen = <String>{};
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpWidget(build());
      for (final w in const ['Alpha', 'Beta', 'Gamma']) {
        if (find.text(w).evaluate().isNotEmpty) seen.add(w);
      }
    }
    await tester.pumpWidget(const SizedBox());
    expect(seen, contains('Beta'), reason: '9 s at a 2 s interval');
  });

  // ── D11 ───────────────────────────────────────────────────────────────
  testWidgets('D11 FxSlideToConfirm: drag/release cycles do not leak '
      'CurvedAnimations', (tester) async {
    final tracker = _CurvedTracker()..start();
    addTearDown(tracker.stop);
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          child: FxSlideToConfirm(
            label: const Text('Slide'),
            onConfirmed: () {},
          ),
        ),
      ),
    );
    final thumb = find.descendant(
      of: find.byType(FxSlideToConfirm),
      matching: find.byType(GestureDetector),
    );
    final base = tracker.live.length;
    for (var i = 0; i < 5; i++) {
      await tester.drag(thumb, const Offset(100, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(tracker.live.length - base, 0, reason: 'leaked after 5 releases');
  });

  testWidgets('D11 FxSwipeToDismiss: spring-backs do not leak '
      'CurvedAnimations', (tester) async {
    final tracker = _CurvedTracker()..start();
    addTearDown(tracker.stop);
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          child: FxSwipeToDismiss(
            onDismissed: () {},
            child: const SizedBox(height: 60, child: Text('Swipe')),
          ),
        ),
      ),
    );
    final base = tracker.live.length;
    for (var i = 0; i < 5; i++) {
      await tester.drag(find.text('Swipe'), const Offset(40, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(tracker.live.length - base, 0, reason: 'leaked after 5 releases');
  });

  testWidgets('D11 FxSwipeCards: spring-backs do not leak CurvedAnimations', (
    tester,
  ) async {
    final tracker = _CurvedTracker()..start();
    addTearDown(tracker.stop);
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 300,
          height: 200,
          child: FxSwipeCards(cards: [_Probe(0), _Probe(1)]),
        ),
      ),
    );
    final base = tracker.live.length;
    for (var i = 0; i < 5; i++) {
      await tester.drag(find.text('card 0'), const Offset(40, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(tracker.live.length - base, 0, reason: 'leaked after 5 releases');
  });

  // ── D12 ───────────────────────────────────────────────────────────────
  testWidgets('D12 FxSnow picks up a new count on rebuild', (tester) async {
    Widget snow(int count) => _host(
      SizedBox(width: 200, height: 200, child: FxSnow(count: count, seed: 1)),
    );
    await tester.pumpWidget(snow(10));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpWidget(snow(50));
    await tester.pump(const Duration(milliseconds: 16));
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(FxSnow),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(((paint.painter! as dynamic).flakes as List).length, 50);
  });

  testWidgets('D12 FxStarField picks up a new count on rebuild', (
    tester,
  ) async {
    Widget stars(int count) => _host(
      SizedBox(
        width: 200,
        height: 200,
        child: FxStarField(count: count, seed: 1),
      ),
    );
    await tester.pumpWidget(stars(10));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpWidget(stars(50));
    await tester.pump(const Duration(milliseconds: 16));
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(FxStarField),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(((paint.painter! as dynamic).stars as List).length, 50);
  });

  // ── D13 ───────────────────────────────────────────────────────────────
  testWidgets('D13 FxSnow: resuming after a paused period does not reset '
      'every flake to the top', (tester) async {
    Widget snow(bool enabled) => _host(
      TickerMode(
        enabled: enabled,
        child: const SizedBox(width: 200, height: 200, child: FxSnow(seed: 3)),
      ),
    );
    await tester.pumpWidget(snow(true));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpWidget(snow(false)); // e.g. route covered
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpWidget(snow(true));
    await tester.pump(const Duration(milliseconds: 16));
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(FxSnow),
        matching: find.byType(CustomPaint),
      ),
    );
    final flakes = (paint.painter! as dynamic).flakes as List;
    final atTop = flakes.where((f) => ((f as dynamic).y as double) < 0.01);
    expect(
      atTop.length,
      lessThan(flakes.length ~/ 2),
      reason: '${atTop.length}/${flakes.length} flakes snapped to y == 0',
    );
  });

  testWidgets('D13 FxStarField: resuming after a paused period does not reset '
      'every star to full depth', (tester) async {
    Widget stars(bool enabled) => _host(
      TickerMode(
        enabled: enabled,
        child: const SizedBox(
          width: 200,
          height: 200,
          child: FxStarField(seed: 3),
        ),
      ),
    );
    await tester.pumpWidget(stars(true));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpWidget(stars(false));
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpWidget(stars(true));
    await tester.pump(const Duration(milliseconds: 16));
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(FxStarField),
        matching: find.byType(CustomPaint),
      ),
    );
    final all = (paint.painter! as dynamic).stars as List;
    final reset = all.where((s) => ((s as dynamic).z as double) > 0.99);
    expect(
      reset.length,
      lessThan(all.length ~/ 2),
      reason: '${reset.length}/${all.length} stars reset to z == 1 (invisible)',
    );
  });

  // ── D14 ───────────────────────────────────────────────────────────────
  testWidgets('D14 FxScrollToTop shows when the list is already past the '
      'threshold', (tester) async {
    final controller = ScrollController(initialScrollOffset: 1000);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        center: false,
        Stack(
          children: [
            ListView(controller: controller, children: _rows()),
            FxScrollToTop(controller: controller),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.offset, 1000);
    expect(find.text('↑').hitTestable(), findsOneWidget);
  });

  // ── D15 ───────────────────────────────────────────────────────────────
  testWidgets('D15 FxWheelPicker: a programmatic selectedIndex change does not '
      'report intermediate items', (tester) async {
    final reported = <int>[];
    Widget picker(int index) => _host(
      SizedBox(
        width: 200,
        child: FxWheelPicker(
          items: const ['a', 'b', 'c', 'd', 'e', 'f'],
          selectedIndex: index,
          onChanged: reported.add,
        ),
      ),
    );
    await tester.pumpWidget(picker(0));
    await tester.pumpWidget(picker(5));
    await tester.pumpAndSettle();
    expect(reported.where((i) => i != 5), isEmpty, reason: '$reported');
  });

  // ── D16 ───────────────────────────────────────────────────────────────
  testWidgets('D16 FxTypeLoop: the live region is not re-announced on every '
      'keystroke', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(const FxTypeLoop(phrases: ['Hello there'])));
    final labels = <String>{};
    var live = false;
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 85));
      final data = tester
          .getSemantics(find.byType(FxTypeLoop))
          .getSemanticsData();
      // ignore: deprecated_member_use
      live = live || data.hasFlag(SemanticsFlag.isLiveRegion);
      labels.add(data.label);
    }
    await tester.pumpWidget(const SizedBox());
    handle.dispose();
    expect(
      live && labels.length > 1,
      isFalse,
      reason: 'live region changed ${labels.length} times in 0.5 s: $labels',
    );
  });

  // ── D17 ───────────────────────────────────────────────────────────────
  testWidgets('D17 FxRotatingWords: under reduced motion every word is still '
      'shown', (tester) async {
    await tester.pumpWidget(
      _host(
        reduce: true,
        const FxRotatingWords(words: ['Alpha', 'Beta', 'Gamma']),
      ),
    );
    final seen = <String>{};
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
      for (final w in const ['Alpha', 'Beta', 'Gamma']) {
        if (find.text(w).evaluate().isNotEmpty) seen.add(w);
      }
    }
    await tester.pumpWidget(const SizedBox());
    expect(seen, containsAll(<String>['Alpha', 'Beta', 'Gamma']));
  });

  testWidgets('D17 FxTypeLoop: under reduced motion every phrase is still '
      'shown', (tester) async {
    await tester.pumpWidget(
      _host(reduce: true, const FxTypeLoop(phrases: ['Fast.', 'Fluid.'])),
    );
    final seen = <String>{};
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(seconds: 1));
      for (final w in const ['Fast.', 'Fluid.']) {
        if (find.text(w).evaluate().isNotEmpty) seen.add(w);
      }
    }
    await tester.pumpWidget(const SizedBox());
    expect(seen, containsAll(<String>['Fast.', 'Fluid.']));
  });

  // ── D18 ───────────────────────────────────────────────────────────────
  testWidgets('D18 FxSlideToConfirm: a confirmed thumb stays at the end after '
      'a resize', (tester) async {
    Widget slide(double width) => _host(
      SizedBox(
        width: width,
        child: FxSlideToConfirm(label: const Text('Slide'), onConfirmed: () {}),
      ),
    );
    await tester.pumpWidget(slide(300));
    final thumb = find.descendant(
      of: find.byType(FxSlideToConfirm),
      matching: find.byType(GestureDetector),
    );
    await tester.drag(thumb, const Offset(400, 0));
    await tester.pumpAndSettle();
    await tester.pumpWidget(slide(200)); // rotation / window resize
    await tester.pump();
    final track = tester.getRect(find.byType(FxSlideToConfirm));
    expect(tester.getRect(thumb).right, closeTo(track.right - 4, 1));
  });

  // ── D19 ───────────────────────────────────────────────────────────────
  testWidgets('D19 FxScrollProgress fills from the start edge in RTL', (
    tester,
  ) async {
    const fill = Color(0xFFFF0000);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        dir: TextDirection.rtl,
        SizedBox(
          width: 300,
          height: 400,
          child: Column(
            children: [
              Expanded(
                child: ListView(controller: controller, children: _rows()),
              ),
              FxScrollProgress(controller: controller, color: fill),
            ],
          ),
        ),
      ),
    );
    controller.jumpTo(controller.position.maxScrollExtent / 2);
    await tester.pump();
    final bar = tester.getRect(find.byType(FxScrollProgress));
    final rect = tester.getRect(
      find.descendant(
        of: find.byType(FxScrollProgress),
        matching: find.byWidgetPredicate(
          (w) => w is ColoredBox && w.color == fill,
        ),
      ),
    );
    expect(rect.width, closeTo(150, 1));
    expect(rect.right, closeTo(bar.right, 1));
  });

  testWidgets('D19 FxSkeletonText: the short last line hugs the start edge in '
      'RTL', (tester) async {
    await tester.pumpWidget(
      _host(
        dir: TextDirection.rtl,
        reduce: true,
        const SizedBox(width: 200, child: FxSkeletonText(lines: 2)),
      ),
    );
    final last = tester.getRect(
      find
          .descendant(
            of: find.byType(FxSkeletonText),
            matching: find.byType(FxSkeleton),
          )
          .last,
    );
    final column = tester.getRect(find.byType(FxSkeletonText));
    expect(last.width, closeTo(120, 1));
    expect(last.right, closeTo(column.right, 1));
  });

  // ── D20 ───────────────────────────────────────────────────────────────
  testWidgets('D20 FxToast is announced (live region) when shown', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(const FxToast(visible: true, child: Text('Saved'))),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final data = tester.getSemantics(find.text('Saved')).getSemanticsData();
    handle.dispose();
    // ignore: deprecated_member_use
    expect(data.hasFlag(SemanticsFlag.isLiveRegion), isTrue);
  });

  // ── D21 ───────────────────────────────────────────────────────────────
  testWidgets('D21 FxScratchCard does not announce the covered content', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 200,
          height: 100,
          child: FxScratchCard(child: Center(child: Text('You won!'))),
        ),
      ),
    );
    final found = find.semantics.byLabel('You won!').evaluate().length;
    handle.dispose();
    expect(found, 0, reason: 'fully covered, yet exposed to screen readers');
  });

  // ── D22 ───────────────────────────────────────────────────────────────
  testWidgets('D22 FxThemeToggle: the moon crescent follows nightColor', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        FxThemeToggle(
          isDark: true,
          nightColor: const Color(0xFF000000),
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final defaultNavy = find.descendant(
      of: find.byType(FxThemeToggle),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color == const Color(0xFF283593),
      ),
    );
    expect(defaultNavy, findsNothing);
  });

  // ── D23 ───────────────────────────────────────────────────────────────
  testWidgets('D23 FxWaveDots rests in a flat line under reduced motion '
      '(as documented)', (tester) async {
    await tester.pumpWidget(_host(reduce: true, const FxWaveDots()));
    final ys = <double>{};
    expect(
      tester.renderObject(
        find.descendant(
          of: find.byType(FxWaveDots),
          matching: find.byType(CustomPaint),
        ),
      ),
      paints..everything((method, args) {
        if (method == #drawCircle) ys.add((args[0] as Offset).dy);
        return true;
      }),
    );
    expect(ys, hasLength(1), reason: 'dot centers y: $ys');
  });

  // ── D24 ───────────────────────────────────────────────────────────────
  testWidgets('D24 FxWaveProgress at value 0 paints no liquid', (tester) async {
    await tester.pumpWidget(
      _host(reduce: true, const FxWaveProgress(value: 0)),
    );
    await tester.pump(const Duration(seconds: 2));
    // size 110, level 110, phase 0: the crest at x = 3/4 width rises to 103.
    expect(
      tester.renderObject(
        find.descendant(
          of: find.byType(FxWaveProgress),
          matching: find.byType(CustomPaint),
        ),
      ),
      isNot(paints..path(includes: const [Offset(82.5, 107)])),
    );
  });

  // ── D25 ───────────────────────────────────────────────────────────────
  testWidgets('D25 FxShimmerButton: at rest the sheen is fully off the '
      'button', (tester) async {
    await tester.pumpWidget(
      _host(
        reduce: true,
        FxShimmerButton(onPressed: () {}, child: const Text('Go')),
      ),
    );
    final button = tester.getRect(find.byType(FxShimmerButton));
    final sheen = tester.getRect(
      find.descendant(
        of: find.byType(FxShimmerButton),
        matching: find.byType(FractionallySizedBox),
      ),
    );
    expect(
      sheen.right <= button.left || sheen.left >= button.right,
      isTrue,
      reason: 'sheen $sheen overlaps button $button',
    );
  });

  // ── D26 ───────────────────────────────────────────────────────────────
  testWidgets('D26 FxSegmentedControl with no segments does not throw', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          child: FxSegmentedControl(
            segments: const [],
            selectedIndex: 0,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  // ── D27 ───────────────────────────────────────────────────────────────
  testWidgets('D27 FxStepper: on increase the old value rolls out upward', (
    tester,
  ) async {
    Widget stepper(int v) => _host(FxStepper(value: v, onChanged: (_) {}));
    await tester.pumpWidget(stepper(1));
    await tester.pumpWidget(stepper(2));
    await tester.pump(const Duration(milliseconds: 120)); // mid-transition
    final oldY = tester.getCenter(find.text('1')).dy;
    final newY = tester.getCenter(find.text('2')).dy;
    expect(oldY, lessThan(newY), reason: 'old at $oldY, new at $newY');
  });

  // ── D28 ───────────────────────────────────────────────────────────────
  double sparkProgress(WidgetTester tester) {
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(FxSparkline),
        matching: find.byType(CustomPaint),
      ),
    );
    return ((paint.painter! as dynamic).animation as Animation<double>).value;
  }

  testWidgets('D28 FxSparkline: a new duration applies to the next draw-in', (
    tester,
  ) async {
    Widget spark(List<double> values, Duration d) => _host(
      SizedBox(
        width: 200,
        child: FxSparkline(values: values, duration: d),
      ),
    );
    await tester.pumpWidget(
      spark([1, 3, 2], const Duration(milliseconds: 900)),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(
      spark([2, 1, 3], const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(sparkProgress(tester), 1.0);
  });

  testWidgets('D28 FxSparkline: under reduced motion the line is drawn at '
      'once', (tester) async {
    await tester.pumpWidget(
      _host(
        reduce: true,
        const SizedBox(width: 200, child: FxSparkline(values: [1, 3, 2])),
      ),
    );
    await tester.pump();
    expect(sparkProgress(tester), 1.0);
  });

  // ── D29 ───────────────────────────────────────────────────────────────
  testWidgets('D29 FxTimeline accepts items that contain a LayoutBuilder', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          child: FxTimeline(
            items: [
              LayoutBuilder(
                builder: (context, c) => Text('w=${c.maxWidth.round()}'),
              ),
              const Text('Shipped'),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  // ── D30 ───────────────────────────────────────────────────────────────
  // D30 is resolved as documentation: like Dismissible, list items need
  // unique keys (see the FxSwipeToDismiss docs), so this checks the
  // documented, keyed usage.
  testWidgets('D30 FxSwipeToDismiss: dismissing one item of a keyed list '
      '(as documented) does not hide the next one', (tester) async {
    final items = ['Item 0', 'Item 1', 'Item 2'];
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          child: StatefulBuilder(
            builder: (context, setState) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final it in items)
                  FxSwipeToDismiss(
                    key: ValueKey(it),
                    onDismissed: () => setState(() => items.remove(it)),
                    child: SizedBox(height: 50, child: Text(it)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.text('Item 0'), const Offset(-250, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Item 0'), findsNothing);
    // Same-width labels, both centered: they must line up.
    final item1 = tester.getRect(find.text('Item 1'));
    final item2 = tester.getRect(find.text('Item 2'));
    expect(
      item1.left,
      closeTo(item2.left, 1),
      reason: 'Item 1 inherited the dismissed offset',
    );
  });

  // ── D31 ───────────────────────────────────────────────────────────────
  testWidgets('D31 FxTypeLoop pauses while its TickerMode is disabled '
      '(offstage route / tab)', (tester) async {
    await tester.pumpWidget(
      _host(
        const TickerMode(
          enabled: false,
          child: FxTypeLoop(phrases: ['Hello there']),
        ),
      ),
    );
    final before = tester.widget<Text>(find.byType(Text)).data;
    await tester.pump(const Duration(seconds: 1));
    final after = tester.widget<Text>(find.byType(Text)).data;
    await tester.pumpWidget(const SizedBox());
    expect(
      after,
      before,
      reason: 'kept typing (setState every 85 ms) offstage',
    );
  });

  // ── S1 ────────────────────────────────────────────────────────────────
  testWidgets('S1 FxShine: turning on reduced motion parks the band off the '
      'child instead of freezing it mid-sweep', (tester) async {
    Widget shine({required bool reduce}) => _host(
      reduce: reduce,
      const FxShine(child: SizedBox(width: 120, height: 40)),
    );
    Animation<double> sweep() =>
        tester
                .widget<AnimatedBuilder>(
                  find.descendant(
                    of: find.byType(FxShine),
                    matching: find.byType(AnimatedBuilder),
                  ),
                )
                .animation
            as Animation<double>;
    await tester.pumpWidget(shine(reduce: false));
    await tester.pump(const Duration(milliseconds: 700));
    expect(sweep().value, greaterThan(0.2)); // mid-sweep
    await tester.pumpWidget(shine(reduce: true));
    expect(sweep().value, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(sweep().value, 0);
  });

  // ── S2 ────────────────────────────────────────────────────────────────
  testWidgets('S2 FxShinyText rests in the inherited text color when '
      'style.color is unset', (tester) async {
    await tester.pumpWidget(
      _host(
        reduce: true, // the highlight is parked off the text
        const DefaultTextStyle(
          style: TextStyle(color: Color(0xFFFFFFFF), fontSize: 40),
          child: FxShinyText('H'),
        ),
      ),
    );
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find
          .descendant(
            of: find.byType(FxShinyText),
            matching: find.byType(RepaintBoundary),
          )
          .first,
    );
    final size = boundary.size;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(); // raw RGBA by default
      image.dispose();
      return data!;
    });
    // The test font draws each glyph as a solid box: sample its middle.
    final x = (size.width / 2).floor();
    final y = (size.height / 2).floor();
    final i = (y * size.width.round() + x) * 4;
    final rgb = [
      bytes!.getUint8(i),
      bytes.getUint8(i + 1),
      bytes.getUint8(i + 2),
    ];
    expect(rgb, everyElement(greaterThan(200)), reason: 'glyph color $rgb');
  });

  // ── S3 ────────────────────────────────────────────────────────────────
  testWidgets('S3 FxSpinWheel labels follow the text direction and the '
      "user's text scale", (tester) async {
    await tester.pumpWidget(
      _host(
        dir: TextDirection.rtl,
        const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: FxSpinWheel(
            items: ['A', 'B'],
            colors: [Color(0xFF6A11CB), Color(0xFF448AFF)],
          ),
        ),
      ),
    );
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(FxSpinWheel),
        matching: find.byType(CustomPaint),
      ),
    );
    final labels = (paint.painter! as dynamic).labels as List<TextPainter>;
    expect(labels, hasLength(2));
    for (final label in labels) {
      expect(label.textDirection, TextDirection.rtl);
      expect(label.textScaler, const TextScaler.linear(2));
    }
  });
}
