// Regression tests for defects in the core engine found by the December 2026
// audit. Each test names its finding (C1, C2, …); each failed on 0.44.0 and
// passes with its fix.
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'support/fx_probe.dart';

Widget _host(
  Widget child, {
  bool reduceMotion = false,
  Size size = const Size(800, 600),
}) => MediaQuery(
  data: MediaQueryData(size: size, disableAnimations: reduceMotion),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: child),
  ),
);

Future<void> _frames(WidgetTester tester, int count, [int ms = 16]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

void main() {
  // C1 — looping(count:) leaves the chain on (almost) its first frame.
  testWidgets('C1 looping(count: 2) ends on the final frame', (tester) async {
    await tester.pumpWidget(
      _host(
        const Text('x')
            .animate(
              duration: const Duration(milliseconds: 100),
              curve: Curves.linear,
            )
            .fade()
            .looping(count: 2),
      ),
    );
    await tester.pump();
    await _frames(tester, 30);
    expect(tester.hasRunningAnimations, isFalse);
    expect(fxPaintedOpacity(tester, find.text('x')), closeTo(1.0, 1e-3));
  });

  // C1 — mirrored loop with an odd count ends "dismissed": no onComplete.
  testWidgets('C1 looping(mirror: true, count: 3) fires onComplete', (
    tester,
  ) async {
    var completes = 0;
    await tester.pumpWidget(
      _host(
        const Text('x')
            .animate(
              duration: const Duration(milliseconds: 100),
              onComplete: () => completes++,
            )
            .fade()
            .looping(mirror: true, count: 3),
      ),
    );
    await tester.pump();
    await _frames(tester, 30);
    expect(tester.hasRunningAnimations, isFalse);
    expect(completes, 1);
  });

  // C2 — FxCountUp jumps straight to a new `end` instead of counting.
  testWidgets('C2 FxCountUp counts from the old value to a new end', (
    tester,
  ) async {
    Widget w(double end) => _host(
      FxCountUp(
        end: end,
        duration: const Duration(milliseconds: 400),
        curve: Curves.linear,
      ),
    );
    await tester.pumpWidget(w(100));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('100'), findsOneWidget);

    await tester.pumpWidget(w(200));
    await tester.pump(const Duration(milliseconds: 200)); // halfway
    expect(tester.widget<Text>(find.byType(Text)).data, '150');
  });

  // C3 — FxWavyText / FxGradientText never start their loop.
  testWidgets('C3 wavyText animates', (tester) async {
    await tester.pumpWidget(_host('Wavy'.wavyText()));
    double dy() => tester
        .widget<Transform>(
          find.ancestor(of: find.text('W'), matching: find.byType(Transform)),
        )
        .transform
        .getTranslation()
        .y;
    await tester.pump();
    final before = dy();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    expect(dy(), isNot(closeTo(before, 1e-6)));
  });

  testWidgets('C3 gradientText animates', (tester) async {
    await tester.pumpWidget(_host('Gradient'.gradientText()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
  });

  // C4 — FxTilt normalizes the pointer against the incoming constraints,
  // not the widget's size: at the exact center it still tilts.
  testWidgets('C4 FxTilt is flat with the pointer at its center', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const FxTilt(child: SizedBox(width: 200, height: 200))),
    );
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.byType(FxTilt)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final m = tester
        .widget<Transform>(
          find.descendant(
            of: find.byType(FxTilt),
            matching: find.byType(Transform),
          ),
        )
        .transform;
    // No rotation: the upper-left 3x3 block is the identity.
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        expect(m.entry(r, c), closeTo(r == c ? 1.0 : 0.0, 1e-6));
      }
    }
  });

  // C5 — onVisible tests against the screen, not the scroll viewport.
  testWidgets('C5 onVisible does not play for an item outside its viewport', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(800, 600)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: 200,
              child: ListView(
                children: [
                  const SizedBox(height: 300),
                  const Text('hidden')
                      .animate()
                      .fade()
                      .duration(const Duration(milliseconds: 100))
                      .onVisible(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    // The item sits at y = 300, below the 200px-tall viewport: not shown.
    expect(
      fxPaintedOpacity(tester, find.text('hidden', skipOffstage: false)),
      0.0,
    );
  });

  // C6 — triggers (and FxController) bypass reduced motion.
  testWidgets('C6 onTap under reduced motion does not animate', (tester) async {
    await tester.pumpWidget(
      _host(
        const Text(
          't',
        ).animate().fade().duration(const Duration(milliseconds: 200)).onTap(),
        reduceMotion: true,
      ),
    );
    await tester.pump();
    await tester.tap(find.text('t'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Default FxReducedMotionBehavior.jumpToEnd: the end frame, not mid-fade.
    expect(fxPaintedOpacity(tester, find.text('t')), 1.0);
  });

  // C7 — a trigger silently replaces the user's own FxController.
  testWidgets('C7 animate(controller:) still attaches under onTap()', (
    tester,
  ) async {
    final fx = FxController();
    await tester.pumpWidget(
      _host(const Text('c').animate(controller: fx).fade().onTap()),
    );
    await tester.pump();
    expect(fx.isAttached, isTrue);
  });

  // C8 — reduced motion "disable" never fires onComplete.
  testWidgets('C8 reducedMotionBehavior.disable still fires onComplete', (
    tester,
  ) async {
    var completes = 0;
    await tester.pumpWidget(
      FxTheme(
        reducedMotionBehavior: FxReducedMotionBehavior.disable,
        child: _host(
          const Text('d').animate(onComplete: () => completes++).fade(),
          reduceMotion: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(completes, 1);
  });

  // C9 — turning reduce motion on at runtime leaves a loop running.
  testWidgets('C9 a running loop stops when reduce motion turns on', (
    tester,
  ) async {
    Widget w(bool reduce) => _host(
      const Text('l')
          .animate(
            duration: const Duration(milliseconds: 400),
            curve: Curves.linear,
          )
          .fade()
          .looping(),
      reduceMotion: reduce,
    );
    await tester.pumpWidget(w(false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(w(true));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isFalse);
    expect(fxPaintedOpacity(tester, find.text('l')), 1.0);
  });

  // C10 — FxScrollLinked items at the end of a list never finish revealing.
  testWidgets('C10 animateOnScroll: last item fully revealed at the end', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(800, 600)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView(
            children: [
              for (var i = 0; i < 10; i++)
                SizedBox(
                  height: 100,
                  child: Text('item $i'),
                ).animateOnScroll(const [FadeEffect()]),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    await tester.pump();
    expect(fxPaintedOpacity(tester, find.text('item 9')), closeTo(1.0, 1e-3));
  });

  // C11 — presets apply `.duration()` to their last effect only.
  testWidgets('C11 tooltip() finishes in its 180ms', (tester) async {
    await tester.pumpWidget(_host(const Text('tip').tooltip()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.hasRunningAnimations, isFalse);
    expect(fxPaintedOpacity(tester, find.text('tip')), 1.0);
  });

  // C12 — the paint-time path keeps fully transparent content in semantics
  // (Opacity / FadeTransition drop it at opacity 0).
  //
  // Reads the live semantics tree: find.bySemanticsLabel also matches the
  // stale node a render object keeps once it is dropped from semantics, so it
  // still finds `Opacity(opacity: 0)` content that faded out from 1.
  testWidgets('C12 a faded-out chain leaves the semantics tree', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    bool announced(String label) {
      var found = false;
      bool visit(SemanticsNode node) {
        if (node.label == label) found = true;
        if (!found) node.visitChildren(visit);
        return !found;
      }

      visit(
        tester
            .renderObject(find.byType(Center))
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!,
      );
      return found;
    }

    await tester.pumpWidget(
      _host(
        const Text(
          'gone',
        ).animate().fadeOut().duration(const Duration(milliseconds: 100)),
      ),
    );
    expect(announced('gone'), isTrue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(fxPaintedOpacity(tester, find.text('gone')), 0.0);
    expect(announced('gone'), isFalse);
    handle.dispose();
  });

  // C13 — page transitions that don't clamp an overshooting curve assert.
  Future<void> pumpTransition(
    WidgetTester tester,
    FxPageTransition transition,
  ) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: buildFxTransition(
        transition: transition,
        slideFrom: AxisDirection.right,
        curve: Curves.easeOutBack, // overshoots past 1, like fxPushSpring
        animation: const AlwaysStoppedAnimation<double>(0.7),
        secondaryAnimation: kAlwaysDismissedAnimation,
        child: const SizedBox(width: 100, height: 100),
      ),
    ),
  );

  testWidgets('C13 blur transition tolerates an overshooting curve', (
    tester,
  ) async {
    await pumpTransition(tester, FxPageTransition.blur);
    expect(tester.takeException(), isNull);
  });

  // C14 — reveal / sheen wrappers stay in the tree after the animation ends.
  testWidgets('C14 wipe() drops its clip at rest', (tester) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 50,
          height: 50,
        ).animate().wipe().duration(const Duration(milliseconds: 100)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.descendant(
        of: find.byType(FxBuilder),
        matching: find.byType(ClipRect),
      ),
      findsNothing,
    );
  });

  testWidgets('C14 circularReveal() drops its clip at rest', (tester) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(width: 50, height: 50)
            .animate()
            .circularReveal()
            .duration(const Duration(milliseconds: 100)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.descendant(
        of: find.byType(FxBuilder),
        matching: find.byType(ClipPath),
      ),
      findsNothing,
    );
  });

  testWidgets('C14 a one-shot sheen() drops its ShaderMask at rest', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 50,
          height: 50,
        ).animate().sheen().duration(const Duration(milliseconds: 100)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.hasRunningAnimations, isFalse);
    expect(
      find.descendant(
        of: find.byType(FxBuilder),
        matching: find.byType(ShaderMask),
      ),
      findsNothing,
    );
  });

  // C15 — FxAnimatedText splits UTF-16 code units, not characters.
  testWidgets('C15 animateChars keeps an emoji in one glyph', (tester) async {
    await tester.pumpWidget(_host('\u{1F44D}'.animateChars()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets('C15 typewriter never shows half a surrogate pair', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const FxTypewriter(
          'a\u{1F44D}b',
          duration: Duration(milliseconds: 400),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200)); // 2 of 4 units
    final shown = tester.widget<Text>(find.byType(Text)).data!;
    final last = shown.codeUnitAt(shown.length - 1);
    expect(last >= 0xD800 && last <= 0xDBFF, isFalse, reason: 'lone surrogate');
  });

  // C16 — FxScrambleText reads its text twice (and the scrambled glyphs).
  testWidgets('C16 scrambleText exposes its text once to screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host('Hello'.scrambleText(duration: const Duration(milliseconds: 300))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final node = tester.getSemantics(find.text('Hello'));
    expect(node.label, 'Hello', reason: node.toStringDeep());
    handle.dispose();
  });

  // C17 — hoverScale ignores a new scale on rebuild.
  testWidgets('C17 hoverScale follows a new scale on rebuild', (tester) async {
    Widget w(double s) =>
        _host(const SizedBox(width: 100, height: 100).hoverScale(scale: s));
    await tester.pumpWidget(w(1.05));
    await tester.pumpWidget(w(1.5));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.byType(ScaleTransition)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final scale = tester
        .widget<ScaleTransition>(find.byType(ScaleTransition))
        .scale
        .value;
    expect(scale, closeTo(1.5, 1e-3));
  });

  // C18 — FxTypewriter shows text that arrives later all at once.
  testWidgets('C18 typewriter types text that arrives after mount', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const FxTypewriter('')));
    await tester.pump();
    await tester.pumpWidget(_host(const FxTypewriter('Hello world')));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Hello world'), findsNothing);
  });

  // C19 — FxPhysics.spring caches by Object.hash, which is not unique: in
  // the Dart VM `(-1.0).hashCode == 0.0.hashCode`, so velocity 0 and -1
  // share one cache entry.
  test('C19 FxPhysics.spring never returns another spring\'s curve', () {
    FxPhysics.spring(stiffness: 210, damping: 13);
    final second = FxPhysics.spring(stiffness: 210, damping: 13, velocity: -1);
    expect(second.velocity, -1.0);
  });

  // C1 — a mirrored loop reports onPlay on every forward half-cycle.
  testWidgets('C1 looping(mirror: true) reports onPlay once', (tester) async {
    var plays = 0;
    await tester.pumpWidget(
      _host(
        const Text('m')
            .animate(
              duration: const Duration(milliseconds: 100),
              onPlay: () => plays++,
            )
            .fade()
            .looping(mirror: true),
      ),
    );
    await tester.pump();
    await _frames(tester, 60);
    expect(plays, 1);
  });

  // C10 — outside any Scrollable, animateOnScroll never leaves frame 0.
  testWidgets('C10 animateOnScroll outside a scroll view is visible', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const Text('static').animateOnScroll(const [FadeEffect()])),
    );
    await tester.pump();
    await tester.pump();
    expect(fxPaintedOpacity(tester, find.text('static')), 1.0);
  });

  // C8 — with `disable`, turning reduce motion off later hides the content:
  // the controller was never moved, so the chain renders its first frame.
  testWidgets(
    'C8 disable: content stays visible when reduce motion turns off',
    (tester) async {
      Widget w(bool reduce) => FxTheme(
        reducedMotionBehavior: FxReducedMotionBehavior.disable,
        child: _host(const Text('v').animate().fade(), reduceMotion: reduce),
      );
      await tester.pumpWidget(w(true));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(fxPaintedOpacity(tester, find.text('v')), 1.0);
      await tester.pumpWidget(w(false));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(fxPaintedOpacity(tester, find.text('v')), 1.0);
    },
  );

  // C22 — FxScrambleText ignores reduced motion (glyphs churn every 50ms).
  testWidgets('C22 scrambleText shows its text at once under reduce motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        'Hello'.scrambleText(duration: const Duration(milliseconds: 300)),
        reduceMotion: true,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<Text>(find.byType(Text)).data, 'Hello');
  });
}
