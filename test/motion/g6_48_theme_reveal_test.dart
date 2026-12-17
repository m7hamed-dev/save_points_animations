import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/widgets.dart';

const Size _size = Size(300, 200);
const Key _sceneKey = ValueKey('scene');

class _Host extends StatefulWidget {
  const _Host({required this.changes, required this.ends});

  final List<bool> changes;
  final List<int> ends;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool dark = false;

  void flip() => setState(() => dark = !dark);

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox.fromSize(
        size: _size,
        child: FxCircularThemeReveal(
          key: _sceneKey,
          isDark: dark,
          onChanged: (v) {
            widget.changes.add(v);
            setState(() => dark = v);
          },
          onTransitionEnd: () => widget.ends.add(widget.ends.length),
          builder: (context, isDark) => ColoredBox(
            color: isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
            child: Align(
              alignment: const Alignment(0.3, -0.2),
              child: SizedBox(
                key: ValueKey('label-$isDark'),
                width: 60,
                height: 20,
                child: Text(isDark ? 'night' : 'day'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _wrap(Widget child, {bool reduce = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(textDirection: TextDirection.rtl, child: child),
);

/// The clip path of the revealing (front) layer, or null when none clips.
Path? _clip(WidgetTester tester) {
  final clips = tester
      .widgetList<ClipPath>(
        find.descendant(
          of: find.byKey(_sceneKey),
          matching: find.byType(ClipPath),
        ),
      )
      .where((c) => c.clipper != null)
      .toList();
  if (clips.isEmpty) return null;
  return clips.single.clipper!.getClip(_size);
}

const List<Offset> _corners = [
  Offset(0.5, 0.5),
  Offset(299.5, 0.5),
  Offset(0.5, 199.5),
  Offset(299.5, 199.5),
];

void main() {
  test('48 theme reveal: radius reaches the farthest corner + 2px', () {
    expect(
      FxCircularThemeReveal.revealRadius(_size, Offset.zero),
      closeTo(math.sqrt(300 * 300 + 200 * 200) + 2, 1e-9),
    );
    expect(
      FxCircularThemeReveal.revealRadius(_size, const Offset(150, 100)),
      closeTo(math.sqrt(150 * 150 + 100 * 100) + 2, 1e-9),
    );
    expect(
      FxCircularThemeReveal.revealRadius(
        _size,
        const Offset(290, 10),
        extra: 0,
      ),
      closeTo(math.sqrt(290 * 290 + 190 * 190), 1e-9),
    );
  });

  testWidgets(
    '48 theme reveal: from the centre, the circle grows from the touch and '
    'covers all four corners at 845 ms, with no flash after',
    (tester) async {
      final changes = <bool>[], ends = <int>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes, ends: ends)));
      final labelBefore = tester.getTopLeft(
        find.byKey(const ValueKey('label-false')),
      );
      await tester.tapAt(tester.getCenter(find.byKey(_sceneKey)));
      expect(changes, [true]);
      await tester.pump(); // the app rebuilds; the reveal starts
      await tester.pump(); // its first frame, t = 0
      // Start: nothing revealed yet.
      final start = _clip(tester)!;
      expect(start.getBounds().width, lessThan(1));
      // Middle: centred on the touch point, not yet at the corners.
      await tester.pump(const Duration(milliseconds: 300));
      final mid = _clip(tester)!;
      expect(mid.getBounds().center.dx, closeTo(150, 0.5));
      expect(mid.getBounds().center.dy, closeTo(100, 0.5));
      for (final c in _corners) {
        expect(mid.contains(c), isFalse);
      }
      // Both looks are laid out identically meanwhile.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('label-true'))),
        labelBefore,
      );
      // One frame before the end, and at 845 ms: every corner is covered.
      await tester.pump(const Duration(milliseconds: 529));
      for (final c in _corners) {
        expect(_clip(tester)!.contains(c), isTrue, reason: '829 ms, $c');
      }
      await tester.pump(const Duration(milliseconds: 16));
      for (final c in _corners) {
        expect(_clip(tester)!.contains(c), isTrue, reason: '845 ms, $c');
      }
      // The next frame resolves the reveal: the old look is removed.
      await tester.pump(const Duration(milliseconds: 1));
      expect(_clip(tester), isNull, reason: 'the night look is the base');
      expect(find.text('day'), findsNothing);
      expect(find.text('night'), findsOneWidget);
      expect(ends, [0]);
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  testWidgets(
    '48 theme reveal: from a corner, the opposite corner is covered at the '
    'end; taps mid-reveal are ignored; the next tap reverses from its point',
    (tester) async {
      final changes = <bool>[], ends = <int>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes, ends: ends)));
      final origin = tester.getTopLeft(find.byKey(_sceneKey));
      await tester.tapAt(origin + const Offset(4, 4));
      await tester.pump();
      await tester.pump(); // t = 0
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tapAt(origin + const Offset(150, 100));
      expect(changes, [true], reason: 'ignored at 400 ms');
      await tester.pump(const Duration(milliseconds: 444));
      final end = _clip(tester)!;
      expect(end.getBounds().center.dx, closeTo(4, 1e-3));
      expect(end.getBounds().center.dy, closeTo(4, 1e-3));
      expect(end.contains(const Offset(299.5, 199.5)), isTrue);
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('night'), findsOneWidget);

      // Reverse from the other corner.
      await tester.tapAt(origin + const Offset(296, 196));
      expect(changes, [true, false]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final back = _clip(tester)!;
      expect(back.getBounds().center.dx, closeTo(296, 1e-3));
      expect(back.getBounds().center.dy, closeTo(196, 1e-3));
      expect(find.text('day'), findsOneWidget);
      expect(find.text('night'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('night'), findsNothing);
      expect(ends, [0, 1]);
    },
  );

  testWidgets(
    '48 theme reveal: during a reveal only the front look takes semantics '
    'and hits',
    (tester) async {
      final changes = <bool>[], ends = <int>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes, ends: ends)));
      await tester.tapAt(tester.getCenter(find.byKey(_sceneKey)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final ignores = tester
          .renderObjectList<RenderIgnorePointer>(
            find.descendant(
              of: find.byKey(_sceneKey),
              matching: find.byType(IgnorePointer),
            ),
          )
          .map((r) => r.ignoring);
      expect(ignores, everyElement(isTrue));
      expect(find.bySemanticsLabel('day'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(find.bySemanticsLabel('night'), findsOneWidget);
    },
  );

  testWidgets('48 theme reveal: reduced motion cross-fades without a circle', (
    tester,
  ) async {
    final changes = <bool>[], ends = <int>[];
    await tester.pumpWidget(
      _wrap(_Host(changes: changes, ends: ends), reduce: true),
    );
    await tester.tapAt(tester.getCenter(find.byKey(_sceneKey)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(_clip(tester), isNull);
    final fades = tester
        .widgetList<FadeTransition>(
          find.descendant(
            of: find.byKey(_sceneKey),
            matching: find.byType(FadeTransition),
          ),
        )
        .map((f) => f.opacity.value)
        .toList();
    expect(fades.any((o) => o > 0 && o < 1), isTrue);
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('day'), findsNothing);
    expect(ends, [0]);
  });

  testWidgets('48 theme reveal: leaving mid-reveal keeps the new look', (
    tester,
  ) async {
    final changes = <bool>[], ends = <int>[];
    await tester.pumpWidget(_wrap(_Host(changes: changes, ends: ends)));
    await tester.tapAt(tester.getCenter(find.byKey(_sceneKey)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(_wrap(const SizedBox()));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(changes, [true]);
    expect(ends, isEmpty);
  });
}
