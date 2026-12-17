import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/src/widgets/fx_gift_envelope.dart';

const Key _envKey = ValueKey('envelope');
const Key _valueKey = ValueKey('value');

class _Host extends StatefulWidget {
  const _Host({required this.changes, required this.opened});

  final List<bool> changes;
  final List<int> opened;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool open = false;

  void set(bool v) => setState(() => open = v);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FxGiftEnvelope(
        key: _envKey,
        isOpen: open,
        onChanged: (v) {
          widget.changes.add(v);
          set(v);
        },
        onOpened: () => widget.opened.add(widget.opened.length),
        card: const Center(
          child: Text('50', key: _valueKey, textDirection: TextDirection.ltr),
        ),
      ),
    );
  }
}

Widget _wrap(
  Widget child, {
  TextDirection direction = TextDirection.rtl,
  bool reduce = false,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(textDirection: direction, child: child),
);

/// The layer stack's keyed children, back to front.
List<String> _layers(WidgetTester tester) {
  final stack = tester.widget<Stack>(
    find
        .descendant(of: find.byKey(_envKey), matching: find.byType(Stack))
        .first,
  );
  return [
    for (final c in stack.children)
      if (c.key case ValueKey<String>(:final value)) value,
  ];
}

/// The flap's current turn, in degrees, read from its transform.
double _flapDegrees(WidgetTester tester) {
  final t = tester.widget<Transform>(
    find.byKey(const ValueKey('fx-gift-flap-turn')),
  );
  final m = t.transform.storage;
  // rotationX(-a): m[5] = cos a, m[6] = -sin a.
  return math.atan2(-m[6], m[5]) * 180 / math.pi % 360;
}

Rect _rectOf(WidgetTester tester, Key key) => tester.getRect(find.byKey(key));

void main() {
  test('49 gift envelope: the flap crosses behind the card past 90°', () {
    // Bisect the progress where the flap reaches 89° and 91°.
    double at(double degrees) {
      var lo = 0.09, hi = 0.53;
      for (var i = 0; i < 60; i++) {
        final mid = (lo + hi) / 2;
        if (fxGiftEnvelopeFlapAngle(mid) < degrees) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      return (lo + hi) / 2;
    }

    expect(fxGiftEnvelopeFlapAngle(0), 0);
    expect(fxGiftEnvelopeFlapAngle(0.53), closeTo(178, 1e-9));
    expect(fxGiftEnvelopeFlapAngle(1), closeTo(178, 1e-9));
    expect(
      fxGiftEnvelopeFlapBehindCard(fxGiftEnvelopeFlapAngle(at(89))),
      isFalse,
    );
    expect(
      fxGiftEnvelopeFlapBehindCard(fxGiftEnvelopeFlapAngle(at(91))),
      isTrue,
    );
  });

  testWidgets(
    '49 gift envelope: the layer order follows the flap at 89° and 91°, and '
    'the card never shows in front of the envelope',
    (tester) async {
      final changes = <bool>[], opened = <int>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes, opened: opened)));
      expect(_layers(tester), [
        'fx-gift-card',
        'fx-gift-front',
        'fx-gift-flap',
      ]);
      await tester.tap(find.byKey(_envKey));
      expect(changes, [true]);
      await tester.pump(); // rebuild; the opening starts at this frame
      var saw89 = false, saw91 = false;
      for (var ms = 1; ms <= 1470; ms++) {
        await tester.pump(const Duration(milliseconds: 1));
        final layers = _layers(tester);
        final a = _flapDegrees(tester);
        final flap = layers.indexOf('fx-gift-flap');
        final card = layers.indexOf('fx-gift-card');
        final front = layers.indexOf('fx-gift-front');
        expect(card, lessThan(front), reason: 'card behind the front at $ms');
        if (a > 90) {
          expect(flap, lessThan(card), reason: '$a° at $ms ms');
        } else {
          expect(flap, greaterThan(front), reason: '$a° at $ms ms');
        }
        if (a >= 88.5 && a <= 90) saw89 = true;
        if (a > 90 && a <= 91.5) saw91 = true;
        if (ms == 250) {
          // The seal is gone by 250 ms.
          expect(find.byType(Opacity), findsNothing);
        }
        if (ms == 779) expect(a, closeTo(178, 0.5));
      }
      expect(saw89, isTrue);
      expect(saw91, isTrue);
    },
  );

  testWidgets(
    '49 gift envelope: the card rises ≈136 px, overshoots, settles by '
    '1426 ms; onOpened fires once',
    (tester) async {
      final changes = <bool>[], opened = <int>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes, opened: opened)));
      final start = _rectOf(tester, const ValueKey('fx-gift-card')).top;
      await tester.tap(find.byKey(_envKey));
      await tester.pump();
      var highest = start;
      for (var ms = 16; ms <= 1426; ms += 16) {
        await tester.pump(const Duration(milliseconds: 16));
        final top = _rectOf(tester, const ValueKey('fx-gift-card')).top;
        if (top < highest) highest = top;
      }
      await tester.pump(const Duration(milliseconds: 1426 - 1424));
      final settled = _rectOf(tester, const ValueKey('fx-gift-card')).top;
      // 136 up, minus the body's 74 down, relative to the screen.
      expect(start - settled, closeTo(136 - 74, 1));
      expect(highest, lessThan(settled - 2), reason: 'a small overshoot');
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        _rectOf(tester, const ValueKey('fx-gift-card')).top,
        closeTo(settled, 0.01),
      );
      expect(opened, [0]);
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  testWidgets(
    '49 gift envelope: tapping the card at 1000 ms reverses from where it '
    'is; reopening continues without a jump',
    (tester) async {
      final changes = <bool>[], opened = <int>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes, opened: opened)));
      await tester.tap(find.byKey(_envKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1000));
      final before = _rectOf(tester, const ValueKey('fx-gift-card')).top;
      await tester.tap(find.byKey(_valueKey));
      expect(changes, [true, false]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final after = _rectOf(tester, const ValueKey('fx-gift-card')).top;
      expect((after - before).abs(), lessThan(8));

      // Reopen mid-close: continues from the current position.
      await tester.pump(const Duration(milliseconds: 200));
      final mid = _rectOf(tester, const ValueKey('fx-gift-card')).top;
      expect(mid, greaterThan(before + 10), reason: 'heading back down');
      await tester.tap(find.byKey(_envKey));
      expect(changes, [true, false, true]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final again = _rectOf(tester, const ValueKey('fx-gift-card')).top;
      expect((again - mid).abs(), lessThan(8));
      await tester.pump(const Duration(seconds: 2));
      expect(opened, [0]);
    },
  );

  testWidgets('49 gift envelope: a full close takes 1130 ms', (tester) async {
    final changes = <bool>[], opened = <int>[];
    await tester.pumpWidget(_wrap(_Host(changes: changes, opened: opened)));
    await tester.tap(find.byKey(_envKey));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(tester.state<_HostState>(find.byType(_Host)).open, isTrue);
    await tester.tap(find.byKey(_valueKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1120));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump(const Duration(milliseconds: 20));
    expect(_layers(tester).last, 'fx-gift-flap', reason: 'flap closed');
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets(
    '49 gift envelope: the value is hidden from screen readers until open',
    (tester) async {
      final changes = <bool>[], opened = <int>[];
      await tester.pumpWidget(_wrap(_Host(changes: changes, opened: opened)));
      expect(find.bySemanticsLabel('50'), findsNothing);
      expect(find.bySemanticsLabel('Open the gift'), findsOneWidget);
      await tester.tap(find.byKey(_envKey));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(find.bySemanticsLabel('50'), findsOneWidget);
      expect(find.bySemanticsLabel('Close the envelope'), findsOneWidget);
    },
  );

  testWidgets(
    '49 gift envelope: reduced motion shows the open envelope with a fade, '
    'no turn or rise',
    (tester) async {
      final changes = <bool>[], opened = <int>[];
      await tester.pumpWidget(
        _wrap(_Host(changes: changes, opened: opened), reduce: true),
      );
      await tester.tap(find.byKey(_envKey));
      await tester.pump();
      expect(_flapDegrees(tester), closeTo(178, 0.01));
      expect(_layers(tester).first, 'fx-gift-flap');
      final fade = tester.widget<FadeTransition>(
        find.descendant(
          of: find.byKey(const ValueKey('fx-gift-card')),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(fade.opacity.value, lessThan(0.5));
      await tester.pump(const Duration(milliseconds: 160));
      expect(fade.opacity.value, 1);
      final rotation = tester.widget<Transform>(
        find
            .descendant(
              of: find.byKey(const ValueKey('fx-gift-card')),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(rotation.transform.storage[1], closeTo(0, 1e-9));
      expect(opened, [0]);
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  testWidgets('49 gift envelope: LTR and RTL lay out the same', (tester) async {
    final changes = <bool>[], opened = <int>[];
    await tester.pumpWidget(_wrap(_Host(changes: changes, opened: opened)));
    final rtl = _rectOf(tester, const ValueKey('fx-gift-card'));
    await tester.pumpWidget(
      _wrap(
        _Host(changes: changes, opened: opened),
        direction: TextDirection.ltr,
      ),
    );
    expect(_rectOf(tester, const ValueKey('fx-gift-card')), rtl);
  });

  testWidgets('49 gift envelope: leaving mid-opening is clean', (tester) async {
    final changes = <bool>[], opened = <int>[];
    await tester.pumpWidget(_wrap(_Host(changes: changes, opened: opened)));
    await tester.tap(find.byKey(_envKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(_wrap(const SizedBox()));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(opened, isEmpty);
  });
}
