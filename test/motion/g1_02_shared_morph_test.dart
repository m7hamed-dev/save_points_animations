import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g1_support.dart';

class _MorphHost extends StatefulWidget {
  const _MorphHost({this.initiallyOpen = false, this.log});
  final bool initiallyOpen;
  final List<bool>? log;

  @override
  State<_MorphHost> createState() => _MorphHostState();
}

class _MorphHostState extends State<_MorphHost> {
  late bool open = widget.initiallyOpen;
  final List<double> progress = <double>[];

  @override
  Widget build(BuildContext context) => FxSharedMorph(
    expanded: open,
    onExpandedChanged: (v) {
      widget.log?.add(v);
      setState(() => open = v);
    },
    builder: (context, t) {
      progress.add(t);
      return Row(
        children: [
          const Expanded(child: Text('20%')),
          Transform.rotate(
            key: const Key('arrow'),
            angle: t * math.pi,
            child: const SizedBox(width: 20, height: 20),
          ),
        ],
      );
    },
    details: const Text('SAVE20', key: Key('details')),
  );
}

const _area = Rect.fromLTWH(0, 0, 400, 600);

void main() {
  Rect card(WidgetTester tester) => tester.getRect(
    find
        .descendant(
          of: find.byType(FxSharedMorph),
          matching: find.byType(DecoratedBox),
        )
        .first,
  );

  double detailsOpacity(WidgetTester tester) => tester
      .widget<Opacity>(
        find
            .ancestor(
              of: find.byKey(const Key('details')),
              matching: find.byType(Opacity),
            )
            .first,
      )
      .opacity;

  testWidgets('02 shared morph: fills the area at 540ms; details appear '
      'from 130ms to 380ms; the arrow ends at 180°', (tester) async {
    await tester.pumpWidget(g1Host(const _MorphHost()));
    final closed = card(tester);
    expect(closed.width, moreOrLessEquals(400 * 0.88, epsilon: 0.5));
    expect(closed.height, moreOrLessEquals(600 * 0.56, epsilon: 0.5));

    await tester.tap(find.text('20%'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(detailsOpacity(tester), 0);
    await tester.pump(const Duration(milliseconds: 30)); // 150ms
    expect(detailsOpacity(tester), greaterThan(0));
    await tester.pump(const Duration(milliseconds: 230)); // 380ms
    expect(detailsOpacity(tester), moreOrLessEquals(1, epsilon: 0.01));
    expect(card(tester).width, lessThan(400));
    await tester.pump(const Duration(milliseconds: 160)); // 540ms
    expect(card(tester), _area);
    final state = tester.state<_MorphHostState>(find.byType(_MorphHost));
    expect(state.progress.last, 1);
    final arrow = tester.widget<Transform>(find.byKey(const Key('arrow')));
    expect(
      arrow.transform.getRotation().entry(0, 0),
      moreOrLessEquals(-1, epsilon: 1e-6),
    );
  });

  testWidgets('02 shared morph: a second tap at 270ms reverses from the '
      'current size; one card, the first line never jumps', (tester) async {
    await tester.pumpWidget(g1Host(const _MorphHost()));
    await tester.tap(find.text('20%'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 270));
    final at270 = card(tester);
    expect(at270.width, greaterThan(400 * 0.88 + 1));

    await tester.tap(find.text('20%'));
    var previous = at270;
    var textPrev = tester.getTopLeft(find.text('20%'));
    final pin = textPrev.dy - at270.top;
    await pumpFrames(
      tester,
      const Duration(milliseconds: 320),
      each: (_) {
        expect(find.byType(DecoratedBox), findsOneWidget);
        final now = card(tester);
        // Shrinking back from where it was, without a jump (the frame that
        // receives the tap may still step forward once).
        expect(now.width, lessThanOrEqualTo(previous.width + 1));
        expect((now.left - previous.left).abs(), lessThan(12));
        // The first line stays pinned to the card's top-start.
        final text = tester.getTopLeft(find.text('20%'));
        expect(text.dy - now.top, moreOrLessEquals(pin, epsilon: 1));
        // Between frames it moves only as far as the card's top does.
        expect(
          ((text.dy - textPrev.dy) - (now.top - previous.top)).abs(),
          lessThanOrEqualTo(1),
        );
        previous = now;
        textPrev = text;
      },
    );
    // About 540 × 0.53 ms to get back (plus the frame that took the tap).
    expect(card(tester).width, moreOrLessEquals(400 * 0.88, epsilon: 0.5));
  });

  testWidgets('02 shared morph: the system back button closes the card, '
      'not the page', (tester) async {
    final log = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: const Scaffold(body: Text('HOME')),
        routes: {
          '/coupon': (_) =>
              Scaffold(body: _MorphHost(initiallyOpen: true, log: log)),
        },
      ),
    );
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/coupon');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(log, [false]);
    await tester.pumpAndSettle();
    expect(find.text('20%'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);
    final rect = tester.getRect(
      find
          .descendant(
            of: find.byType(FxSharedMorph),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect(rect.width, lessThan(800));
  });

  testWidgets('02 shared morph: details are hidden from screen readers until '
      'opened; Escape closes', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(g1Host(const _MorphHost(), app: true));
    expect(find.bySemanticsLabel('SAVE20'), findsNothing);
    await tester.tap(find.text('20%'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('SAVE20'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(card(tester).width, moreOrLessEquals(400 * 0.88, epsilon: 0.5));
    semantics.dispose();
  });

  testWidgets('02 shared morph: reduced motion jumps to the final bounds '
      'and fades the content', (tester) async {
    await tester.pumpWidget(g1Host(const _MorphHost(), reduceMotion: true));
    await tester.tap(find.text('20%'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(card(tester), _area);
    final state = tester.state<_MorphHostState>(find.byType(_MorphHost));
    expect(state.progress.last, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('02 shared morph: leaving mid-animation is clean', (
    tester,
  ) async {
    await tester.pumpWidget(g1Host(const _MorphHost()));
    await tester.tap(find.text('20%'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
