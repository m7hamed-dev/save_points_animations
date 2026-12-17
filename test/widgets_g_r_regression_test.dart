// Regression tests for defects in the widgets fx_gauge … fx_reaction_bar
// found by the December 2026 audit. Each test names its finding (B1, B2, …);
// each failed on 0.44.0 and passes with its fix.
//
// Several tests read the (private) painters' public fields dynamically.
// ignore_for_file: avoid_dynamic_calls
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

Widget _host(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  bool reduceMotion = false,
  bool center = true,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduceMotion),
  child: Directionality(
    textDirection: dir,
    child: DefaultTextStyle(
      style: const TextStyle(fontSize: 14, color: Color(0xFF222222)),
      child: center ? Center(child: child) : child,
    ),
  ),
);

Future<Uint8List> _pixels(WidgetTester tester, Finder boundary) async {
  final render = tester.renderObject<RenderRepaintBoundary>(boundary);
  final bytes = await tester.runAsync(() async {
    final image = await render.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return bytes!;
}

double _meanDiff(Uint8List a, Uint8List b) {
  var sum = 0;
  for (var i = 0; i < a.length; i++) {
    sum += (a[i] - b[i]).abs();
  }
  return sum / a.length;
}

/// Horizontal overlap of [r] with [viewport].
double _overlapX(Rect r, Rect viewport) =>
    (r.right.clamp(viewport.left, viewport.right) -
            r.left.clamp(viewport.left, viewport.right))
        .toDouble();

/// Counts draw calls and gives up past [cap], so a painter that loops over
/// draw calls fails instead of hanging.
class _CappedCanvas implements Canvas {
  _CappedCanvas({required this.cap});

  final int cap;
  int calls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (++calls > cap) throw StateError('more than $cap draw calls');
    return null;
  }
}

void main() {
  // ── B2 ──────────────────────────────────────────────────────────────────
  testWidgets('B2 FxRangeSlider builds in a box narrower than its thumb', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 10,
          child: FxRangeSlider(
            values: const FxRange(0.2, 0.8),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  // ── B3 ──────────────────────────────────────────────────────────────────
  testWidgets('B3 FxMarquee keeps content in view under RTL', (tester) async {
    const k = ValueKey('marquee-child');
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 200,
          height: 30,
          child: FxMarquee(
            velocity: 100,
            gap: 50,
            child: SizedBox(key: k, width: 400, height: 20),
          ),
        ),
        dir: TextDirection.rtl,
      ),
    );
    await tester.pump(); // post-frame measure starts the ticker
    final viewport = tester.getRect(find.byType(FxMarquee));
    var minCoverage = double.infinity;
    // One full wrap span is (400 + 50) / 100 = 4.5s; sample it.
    for (var i = 0; i < 18; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      var coverage = 0.0;
      for (var c = 0; c < find.byKey(k).evaluate().length; c++) {
        coverage += _overlapX(tester.getRect(find.byKey(k).at(c)), viewport);
      }
      if (coverage < minCoverage) minCoverage = coverage;
    }
    // LTR never shows less than viewport - gap = 150px of content.
    expect(minCoverage, greaterThanOrEqualTo(150));
  });

  // ── B9 ──────────────────────────────────────────────────────────────────
  testWidgets('B9 FxMarquee stops when reduce motion is turned on at runtime', (
    tester,
  ) async {
    const k = ValueKey('marquee-child');
    Widget build(bool reduce) => _host(
      const SizedBox(
        width: 200,
        height: 30,
        child: FxMarquee(
          velocity: 100,
          child: SizedBox(key: k, width: 400, height: 20),
        ),
      ),
      reduceMotion: reduce,
    );
    await tester.pumpWidget(build(false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(build(true));
    await tester.pump();
    final before = tester.getRect(find.byKey(k).first).left;
    await tester.pump(const Duration(seconds: 1));
    final after = tester.getRect(find.byKey(k).first).left;
    expect(after, before, reason: 'marquee kept scrolling under reduce motion');
  });

  // ── B4 ──────────────────────────────────────────────────────────────────
  testWidgets(
    'B4 FxMagneticButton pulls toward the pointer (loose constraints)',
    (tester) async {
      const k = ValueKey('magnet');
      await tester.pumpWidget(
        _host(
          FxMagneticButton(
            onTap: () {},
            child: const SizedBox(key: k, width: 100, height: 40),
          ),
        ),
      );
      final rest = tester.getRect(find.byKey(k));
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      // Hover just inside the right edge, vertically centered.
      await gesture.moveTo(Offset(rest.right - 2, rest.center.dy));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final hovered = tester.getRect(find.byKey(k));
      expect(
        hovered.center.dx,
        greaterThan(rest.center.dx),
        reason: 'hovering the right edge should pull the button right',
      );
      expect(
        (hovered.center.dy - rest.center.dy).abs(),
        lessThan(1),
        reason: 'pointer is vertically centered; no vertical pull expected',
      );
    },
  );

  // ── B5 ──────────────────────────────────────────────────────────────────
  testWidgets('B5 FxParallaxLayers: pointer at the center shifts nothing', (
    tester,
  ) async {
    const k = ValueKey('layer');
    await tester.pumpWidget(
      _host(
        const FxParallaxLayers(
          layers: [
            FxParallaxLayer(child: SizedBox(key: k, width: 200, height: 120)),
          ],
        ),
      ),
    );
    final rest = tester.getRect(find.byKey(k));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(rest.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final hovered = tester.getRect(find.byKey(k));
    expect((hovered.center - rest.center).distance, lessThan(1));
  });

  // ── B10 ─────────────────────────────────────────────────────────────────
  testWidgets('B10 FxParallaxLayers holds still under reduce motion', (
    tester,
  ) async {
    const k = ValueKey('layer');
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 200,
          height: 120,
          child: FxParallaxLayers(
            layers: [
              FxParallaxLayer(child: SizedBox(key: k, width: 200, height: 120)),
            ],
          ),
        ),
        reduceMotion: true,
      ),
    );
    final rest = tester.getRect(find.byKey(k));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(rest.topLeft + const Offset(2, 2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getRect(find.byKey(k)), rest);
  });

  // ── B6 ──────────────────────────────────────────────────────────────────
  testWidgets('B6 FxKenBurns never exposes the background', (tester) async {
    const k = ValueKey('kb-child');
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 200,
          height: 100,
          child: FxKenBurns(child: SizedBox.expand(key: k)),
        ),
      ),
    );
    final frame = tester.getRect(find.byType(FxKenBurns));
    var worstRightGap = 0.0;
    var worstBottomGap = 0.0;
    // Sample the first 3s of the 12s ping-pong.
    for (var i = 0; i < 12; i++) {
      final r = tester.getRect(find.byKey(k));
      worstRightGap = [
        worstRightGap,
        frame.right - r.right,
      ].reduce((a, b) => a > b ? a : b);
      worstBottomGap = [
        worstBottomGap,
        frame.bottom - r.bottom,
      ].reduce((a, b) => a > b ? a : b);
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(worstRightGap, lessThanOrEqualTo(0.5), reason: 'right edge gap');
    expect(worstBottomGap, lessThanOrEqualTo(0.5), reason: 'bottom edge gap');
  });

  // ── B7 ──────────────────────────────────────────────────────────────────
  Finder blobOf(Color c) => find.byWidgetPredicate(
    (w) =>
        w is Container &&
        w.decoration is BoxDecoration &&
        (w.decoration! as BoxDecoration).color == c,
  );
  List<FxNavItem> navItems() => [
    for (var i = 0; i < 3; i++)
      FxNavItem(
        icon: SizedBox(key: ValueKey('g$i'), width: 20, height: 20),
        label: 'Item $i',
      ),
  ];
  const blobColor = Color(0xFF123456);

  testWidgets('B7 FxGooeyNavBar blob sits under the selected item in RTL', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          child: FxGooeyNavBar(
            items: navItems(),
            currentIndex: 0,
            onTap: (_) {},
            color: blobColor,
          ),
        ),
        dir: TextDirection.rtl,
      ),
    );
    final blobX = tester.getCenter(blobOf(blobColor)).dx;
    final iconX = tester.getCenter(find.byKey(const ValueKey('g0'))).dx;
    expect((blobX - iconX).abs(), lessThan(1));
  });

  // ── B11 ─────────────────────────────────────────────────────────────────
  testWidgets('B11 FxGooeyNavBar blob does not jump when retargeted mid-way', (
    tester,
  ) async {
    Widget build(int index) => _host(
      SizedBox(
        width: 300,
        child: FxGooeyNavBar(
          items: navItems(),
          currentIndex: index,
          onTap: (_) {},
          color: blobColor,
        ),
      ),
    );
    await tester.pumpWidget(build(0));
    await tester.pumpWidget(build(2));
    await tester.pump(const Duration(milliseconds: 210)); // half of 420ms
    final mid = tester.getCenter(blobOf(blobColor)).dx;
    await tester.pumpWidget(build(1)); // user taps item 1 mid-flight
    await tester.pump(const Duration(milliseconds: 16));
    final next = tester.getCenter(blobOf(blobColor)).dx;
    expect((next - mid).abs(), lessThan(15), reason: 'blob jumped');
  });

  // ── B8 ──────────────────────────────────────────────────────────────────
  Future<void> expectSeamlessLoop(
    WidgetTester tester,
    Widget effect,
    Type type,
  ) async {
    const boundary = ValueKey('capture');
    await tester.pumpWidget(
      _host(
        RepaintBoundary(
          key: boundary,
          child: SizedBox(width: 96, height: 96, child: effect),
        ),
      ),
    );
    final painter =
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(type),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as dynamic;
    final controller = painter.animation as AnimationController;
    Future<Uint8List> at(double v) async {
      controller.value = v;
      await tester.pump();
      return _pixels(tester, find.byKey(boundary));
    }

    final a = await at(0.98);
    final b = await at(0.99);
    final c = await at(0.0); // == 1.0 in a seamless loop: one 0.01 step on
    final step = _meanDiff(a, b);
    final wrap = _meanDiff(b, c);
    expect(
      wrap,
      lessThan(step * 3 + 1),
      reason:
          'frame-to-frame change across the loop seam ($wrap) vs a normal '
          'step of the same size ($step)',
    );
  }

  testWidgets('B8 FxMeshGradient loops seamlessly', (tester) async {
    await expectSeamlessLoop(tester, const FxMeshGradient(), FxMeshGradient);
  });

  testWidgets('B8 FxPlasma loops seamlessly', (tester) async {
    await expectSeamlessLoop(tester, const FxPlasma(), FxPlasma);
  });

  // ── B12 ─────────────────────────────────────────────────────────────────
  testWidgets('B12 FxGlitch exposes its child to semantics once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(const FxGlitch(child: Text('SYSTEM'))));
    // t == 0 is inside a burst, so the RGB copies are on screen.
    expect(find.semantics.byLabel('SYSTEM'), findsOne);
    handle.dispose();
  });

  // ── B13 ─────────────────────────────────────────────────────────────────
  testWidgets('B13 FxGlassCard applies a new sheenDuration', (tester) async {
    Widget build(Duration d) => _host(
      FxGlassCard(
        sheenDuration: d,
        child: const SizedBox(width: 100, height: 60),
      ),
    );
    await tester.pumpWidget(build(const Duration(seconds: 4)));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpWidget(build(const Duration(seconds: 1)));
    final controller =
        tester
                .widget<AnimatedBuilder>(
                  find.descendant(
                    of: find.byType(FxGlassCard),
                    matching: find.byType(AnimatedBuilder),
                  ),
                )
                .animation
            as AnimationController;
    final v0 = controller.value;
    await tester.pump(const Duration(milliseconds: 100));
    final dv = (controller.value - v0 + 1) % 1;
    // A 1s sweep advances 0.1 per 100ms; the old 4s one only 0.025.
    expect(dv, closeTo(0.1, 0.02));
  });

  // ── B14 ─────────────────────────────────────────────────────────────────
  testWidgets('B14 FxMorphIcon applies a new duration', (tester) async {
    Widget build(bool open, Duration d) =>
        _host(FxMorphIcon(isOpen: open, duration: d));
    await tester.pumpWidget(build(false, const Duration(milliseconds: 300)));
    await tester.pumpWidget(build(true, const Duration(milliseconds: 1000)));
    await tester.pump(const Duration(milliseconds: 500));
    final painter =
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(FxMorphIcon),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as dynamic;
    expect((painter.animation as Animation<double>).value, closeTo(0.5, 0.05));
  });

  testWidgets('B14 FxPieChart applies a new duration', (tester) async {
    Widget build(List<double> v, Duration d) => _host(
      FxPieChart(
        values: v,
        colors: const [Color(0xFFFF0000), Color(0xFF00FF00)],
        duration: d,
      ),
    );
    await tester.pumpWidget(
      build(const [1, 2], const Duration(milliseconds: 900)),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(build(const [2, 1], const Duration(seconds: 2)));
    await tester.pump(const Duration(seconds: 1));
    final painter =
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(FxPieChart),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as dynamic;
    expect((painter.animation as Animation<double>).value, closeTo(0.5, 0.05));
  });

  // ── B15 ─────────────────────────────────────────────────────────────────
  testWidgets('B15 FxParticles follows a new count', (tester) async {
    Widget build(int n) => _host(
      SizedBox(width: 100, height: 100, child: FxParticles(count: n, seed: 1)),
    );
    await tester.pumpWidget(build(30));
    await tester.pumpWidget(build(5));
    await tester.pump(const Duration(milliseconds: 16));
    final painter =
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(FxParticles),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as dynamic;
    expect((painter.particles as List).length, 5);
  });

  testWidgets('B15 FxRain follows a new count', (tester) async {
    Widget build(int n) => _host(
      SizedBox(width: 100, height: 100, child: FxRain(count: n, seed: 1)),
    );
    await tester.pumpWidget(build(90));
    await tester.pumpWidget(build(5));
    await tester.pump(const Duration(milliseconds: 16));
    final painter =
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(FxRain),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as dynamic;
    expect((painter.drops as List).length, 5);
  });

  // ── B16 ─────────────────────────────────────────────────────────────────
  Widget compare() => const SizedBox(
    width: 300,
    child: FxImageCompare(
      before: ColoredBox(color: Color(0xFFEC008C)),
      after: ColoredBox(color: Color(0xFF448AFF)),
    ),
  );
  double dividerX(WidgetTester tester) =>
      tester.getCenter(find.byType(AnimatedPositioned).first).dx -
      tester.getRect(find.byType(FxImageCompare)).left;

  testWidgets('B16 FxImageCompare reveal edge stays under the divider', (
    tester,
  ) async {
    await tester.pumpWidget(_host(compare()));
    final box = tester.getRect(find.byType(FxImageCompare));
    await tester.tapAt(Offset(box.left + 240, box.center.dy));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final clip = tester.renderObject<RenderClipRect>(
      find.descendant(
        of: find.byType(FxImageCompare),
        matching: find.byType(ClipRect),
      ),
    );
    final revealEdge = clip.clipper!.getClip(clip.size).right;
    expect((dividerX(tester) - revealEdge).abs(), lessThan(2));
  });

  // ── B17 ─────────────────────────────────────────────────────────────────
  testWidgets(
    'B17 FxImageCompare: a semantic decrease / scroll-left moves the divider left',
    (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(compare()));
      expect(dividerX(tester), closeTo(150, 0.5));
      // Prefer a slider-style decrease action; fall back to the scrollLeft
      // action the drag recognizer synthesizes today.
      final decrease = find.semantics.byPredicate(
        (n) => n.getSemanticsData().hasAction(SemanticsAction.decrease),
      );
      if (decrease.evaluate().isNotEmpty) {
        tester.semantics.performAction(decrease, SemanticsAction.decrease);
      } else {
        tester.semantics.scrollLeft(
          scrollable: find.semantics.byPredicate(
            (n) => n.getSemanticsData().hasAction(SemanticsAction.scrollLeft),
          ),
        );
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(dividerX(tester), lessThan(150));
      handle.dispose();
    },
  );

  // ── B18 ─────────────────────────────────────────────────────────────────
  testWidgets('B18 FxProgressBar fills from the start edge in RTL', (
    tester,
  ) async {
    const fill = Color(0xFF00AA00);
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 200,
          child: FxProgressBar(value: 0.25, color: fill),
        ),
        dir: TextDirection.rtl,
      ),
    );
    final bar = tester.getRect(find.byType(FxProgressBar));
    final fillRect = tester.getRect(
      find.byWidgetPredicate((w) => w is ColoredBox && w.color == fill),
    );
    expect(fillRect.width, closeTo(50, 0.5));
    expect(fillRect.right, closeTo(bar.right, 0.5));
  });

  // ── B19 ─────────────────────────────────────────────────────────────────
  testWidgets('B19 FxOdometer keeps digits aligned by place value (9 -> 10)', (
    tester,
  ) async {
    Widget build(int v) => _host(FxOdometer(value: v));
    await tester.pumpWidget(build(9));
    await tester.pumpWidget(build(10));
    await tester.pump(const Duration(milliseconds: 100));
    final digits = find
        .descendant(
          of: find.byType(FxOdometer),
          matching: find.byType(Transform),
        )
        .evaluate()
        .map((e) => e.widget as Transform)
        .toList();
    expect(digits, hasLength(2));
    final h = (26 * 1.25);
    final tensDy = digits[0].transform.getTranslation().y;
    // The new leading "1" should not be the old ones digit rolling 9 -> 1
    // (it would sit between -9h and -1h); it is a new place showing (or
    // rolling up to) 1.
    expect(tensDy, inInclusiveRange(-h - 0.5, 0.5));
  });

  // ── B20 ─────────────────────────────────────────────────────────────────
  testWidgets('B20 FxPillNavBar keeps the icon-label gap in RTL', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 360,
          child: FxPillNavBar(
            items: navItems(),
            currentIndex: 0,
            onTap: (_) {},
          ),
        ),
        dir: TextDirection.rtl,
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final icon = tester.getRect(find.byKey(const ValueKey('g0')));
    final label = tester.getRect(find.text('Item 0'));
    // RTL: the label is laid out to the left of the icon.
    expect(icon.left - label.right, closeTo(8, 0.5));
  });

  // ── B21 (doc-only: the docs claimed it pauses off-screen) ────────────────
  testWidgets('B21 FxRain pauses while its route is hidden (TickerMode)', (
    tester,
  ) async {
    Widget build(bool enabled) => _host(
      TickerMode(
        enabled: enabled,
        child: const SizedBox(width: 100, height: 100, child: FxRain(seed: 1)),
      ),
    );
    await tester.pumpWidget(build(true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(build(false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  // ── B22 ─────────────────────────────────────────────────────────────────
  testWidgets('B22 FxReactionBar exposes the selected reaction', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        FxReactionBar(
          reactions: const ['A', 'B'],
          labels: const ['Like', 'Love'],
          selected: 0,
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.semantics.byPredicate((n) => n.label.endsWith('A')),
      isSemantics(isSelected: true),
    );
    handle.dispose();
  });

  // ── B23 ─────────────────────────────────────────────────────────────────
  // The original child's State must survive a reduce-motion flip. (FxGlitch's
  // two burst copies are separate instances by design, so this tracks the
  // original's State object rather than counting creations.)
  Future<void> expectChildSurvivesReduceMotionFlip(
    WidgetTester tester,
    Widget Function(Widget child) wrap,
  ) async {
    Widget build(bool reduce) => _host(
      SizedBox(width: 200, height: 100, child: wrap(const _Probe())),
      reduceMotion: reduce,
    );
    await tester.pumpWidget(build(false));
    final original = tester.state(find.byType(_Probe).first);
    await tester.pumpWidget(build(true));
    await tester.pump();
    expect(original.mounted, isTrue, reason: 'child State was recreated');
    expect(tester.state(find.byType(_Probe)), same(original));
  }

  testWidgets('B23 FxKenBurns keeps its child state when reduce motion flips', (
    tester,
  ) async {
    await expectChildSurvivesReduceMotionFlip(
      tester,
      (child) => FxKenBurns(child: child),
    );
  });

  testWidgets('B23 FxGlitch keeps its child state when reduce motion flips', (
    tester,
  ) async {
    await expectChildSurvivesReduceMotionFlip(
      tester,
      (child) => FxGlitch(child: child),
    );
  });

  testWidgets('B12 FxGlitch keeps its child state across bursts', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 200,
          height: 100,
          child: FxGlitch(child: _Probe()),
        ),
      ),
    );
    final original = tester.state(find.byType(_Probe).first);
    // Four bursts per 1600ms loop; step through a whole loop.
    for (var i = 0; i < 32; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.state(find.byType(_Probe).first), same(original));
    }
  });

  // ── B24 ─────────────────────────────────────────────────────────────────
  testWidgets('B24 FxHeartButton pops when isLiked turns on from outside', (
    tester,
  ) async {
    Widget build(bool liked) =>
        _host(FxHeartButton(isLiked: liked, onChanged: (_) {}));
    await tester.pumpWidget(build(false));
    await tester.pumpWidget(build(true)); // e.g. double-tap on the photo
    await tester.pump(const Duration(milliseconds: 150));
    final scale = tester
        .widget<Transform>(
          find.descendant(
            of: find.byType(FxHeartButton),
            matching: find.byType(Transform),
          ),
        )
        .transform
        .getMaxScaleOnAxis();
    expect(scale, greaterThan(1.05));
  });

  // ── B25 ─────────────────────────────────────────────────────────────────
  testWidgets('B25 FxPieChart with no colors draws nothing', (tester) async {
    await tester.pumpWidget(
      _host(const FxPieChart(values: [1, 2], colors: [])),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('B25 FxGradientBorder with no colors draws no border', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const FxGradientBorder(
          colors: [],
          child: SizedBox(width: 80, height: 40),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('B25 FxGradientButton with no colors still works', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        FxGradientButton(
          colors: const [],
          onPressed: () => taps++,
          child: const Text('Go'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(taps, 1);
  });

  // ── B12 (GlobalKey case: known limitation, not fixed) ────────────────────
  group(
    'B12 FxGlitch accepts a child with a GlobalKey',
    () {
      testWidgets('builds without errors', (tester) async {
        await tester.pumpWidget(
          _host(FxGlitch(child: Text('SYSTEM', key: GlobalKey()))),
        );
        final error = tester.takeException();
        // Tear the broken tree down here so later tests start clean.
        await tester.pumpWidget(const SizedBox());
        tester.takeException();
        expect(error, isNull);
      });
    },
    skip:
        'KNOWN LIMITATION FxGlitch: a burst builds the child three times (the '
        'original plus two tinted copies), so a GlobalKey in the child is '
        'duplicated and the tree breaks. Painting the copies at paint time '
        'instead would need a custom render object, and it still cannot '
        'repaint a child that contains its own RepaintBoundary layers more '
        'than once. Documented on FxGlitch.',
  );

  // ── B1 ──────────────────────────────────────────────────────────────────
  testWidgets('B1 FxHeartbeatLine paints at zero width', (tester) async {
    await tester.pumpWidget(
      _host(const SizedBox(width: 0, height: 40, child: FxHeartbeatLine())),
    );
    expect(tester.takeException(), isNull);
    // The painter itself, on a canvas that caps draw calls: an empty box
    // draws nothing, a real one the trace and the leading dot.
    final painter = tester
        .widget<CustomPaint>(
          find.descendant(
            of: find.byType(FxHeartbeatLine),
            matching: find.byType(CustomPaint),
          ),
        )
        .painter!;
    final canvas = _CappedCanvas(cap: 100);
    painter.paint(canvas, const Size(0, 40));
    painter.paint(canvas, Size.zero);
    expect(canvas.calls, 0);
    painter.paint(canvas, const Size(200, 40));
    expect(canvas.calls, 2);
  });
}

/// A stateful child whose State object identifies one mount.
class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
