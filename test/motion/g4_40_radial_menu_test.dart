import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g4_support.dart';

const _actions = ['Share', 'Save', 'Copy', 'Report'];

class _Menu {
  final FxCircularMenuController controller = FxCircularMenuController();
  final List<String> tapped = [];
}

Future<_Menu> _pump(
  WidgetTester tester, {
  TextDirection dir = TextDirection.ltr,
  bool reduce = false,
}) async {
  final menu = _Menu();
  await tester.pumpWidget(
    g4Host(
      TapRegionSurface(
        child: Builder(
          builder: (context) {
            final rtl = Directionality.of(context) == TextDirection.rtl;
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => menu.tapped.add('outside'),
                    child: const SizedBox(width: 100, height: 100),
                  ),
                ),
                Center(
                  child: FxCircularMenu(
                    controller: menu.controller,
                    radius: 84,
                    startAngle: -math.pi / 2,
                    sweepAngle: (rtl ? -1 : 1) * 3 * math.pi / 2,
                    duration: const Duration(milliseconds: 420),
                    itemDuration: const Duration(milliseconds: 490),
                    closeDuration: const Duration(milliseconds: 235),
                    stagger: const Duration(milliseconds: 55),
                    closeStagger: const Duration(milliseconds: 25),
                    itemStartScale: 0.30,
                    itemCurve: FxCurves.springBack,
                    iconCurve: FxCurves.glide,
                    closeOnTapOutside: true,
                    semanticsLabel: 'Coupon actions',
                    icon: const SizedBox.square(dimension: 20),
                    children: [
                      for (final a in _actions)
                        _Action(label: a, onTap: () => menu.tapped.add(a)),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      dir: dir,
      reduce: reduce,
      center: false,
    ),
  );
  return menu;
}

/// Where [action] sits relative to the button's centre.
Offset _at(WidgetTester tester, String action) {
  final box = find
      .ancestor(of: find.text(action), matching: find.byType(SizedBox))
      .first;
  return tester.getCenter(box) - tester.getCenter(find.byType(FxCircularMenu));
}

double _turns(WidgetTester tester) => tester
    .widget<RotationTransition>(find.byType(RotationTransition))
    .turns
    .value;

double _opacity(WidgetTester tester, String action) => tester
    .widget<Opacity>(
      find
          .ancestor(of: find.text(action), matching: find.byType(Opacity))
          .first,
    )
    .opacity;

/// A focusable round action, as an app would put in the menu.
class _Action extends StatelessWidget {
  const _Action({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          onTap();
          return null;
        },
      ),
    },
    child: Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        excludeFromSemantics: true,
        child: SizedBox.square(
          dimension: 40,
          child: Center(child: ExcludeSemantics(child: Text(label))),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('40 radial menu: the icon turns 135° in 420ms; items start '
      '55ms apart and land 84px out: up, right, down, left', (tester) async {
    final menu = await _pump(tester);
    await tester.tap(find.byType(FxCircularMenu));
    // A ticker starts on the frame after its timer fires; pumping exactly on
    // each start time keeps the schedule exact.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(_opacity(tester, 'Share'), greaterThan(0));
    expect(_opacity(tester, 'Save'), 0);
    for (final (action, startMs) in [
      ('Save', 55),
      ('Copy', 110),
      ('Report', 165),
    ]) {
      // 1ms before this item's start.
      await tester.pump(const Duration(milliseconds: 53));
      expect(
        _opacity(tester, action),
        0,
        reason: '$action before ${startMs}ms',
      );
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(_opacity(tester, action), greaterThan(0), reason: action);
    }
    // Now at 166ms.
    await tester.pump(const Duration(milliseconds: 420 - 166));
    expect(_turns(tester), closeTo(0.375, 1e-6));
    // The last item finishes at 165 + 490 = 655ms.
    await tester.pump(const Duration(milliseconds: 655 - 420));
    final at = {for (final a in _actions) a: _at(tester, a)};
    expect(at['Share']!.dx, closeTo(0, 0.01));
    expect(at['Share']!.dy, closeTo(-84, 0.01));
    expect(at['Save']!.dx, closeTo(84, 0.01));
    expect(at['Copy']!.dy, closeTo(84, 0.01));
    expect(at['Report']!.dx, closeTo(-84, 0.01));
    expect(menu.controller.isOpen, isTrue);
  });

  testWidgets('40 radial menu: in RTL the fan goes up, left, down, right', (
    tester,
  ) async {
    final menu = await _pump(tester, dir: TextDirection.rtl);
    menu.controller.open();
    await tester.pumpAndSettle();
    expect(_at(tester, 'Share').dy, closeTo(-84, 0.01));
    expect(_at(tester, 'Save').dx, closeTo(-84, 0.01));
    expect(_at(tester, 'Copy').dy, closeTo(84, 0.01));
    expect(_at(tester, 'Report').dx, closeTo(84, 0.01));
  });

  testWidgets('40 radial menu: closing runs last item first, 25ms apart, '
      'and is over by 310ms', (tester) async {
    final menu = await _pump(tester);
    menu.controller.open();
    await tester.pumpAndSettle();
    menu.controller.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(_turns(tester), lessThan(0.375));
    expect(_opacity(tester, 'Report'), lessThan(1));
    expect(_opacity(tester, 'Share'), 1);
    // The first item starts at 3 × 25 = 75ms.
    await tester.pump(const Duration(milliseconds: 74));
    expect(_opacity(tester, 'Share'), 1);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
    expect(_opacity(tester, 'Share'), lessThan(1));
    // … and ends 235ms later, at 310ms.
    await tester.pump(const Duration(milliseconds: 232));
    expect(_opacity(tester, 'Share'), greaterThan(0));
    // The icon turned back in 235ms too.
    expect(_turns(tester), 0);
    await tester.pump(const Duration(milliseconds: 1));
    for (final a in _actions) {
      expect(_opacity(tester, a), 0, reason: a);
    }
    // A controller reports done on the first tick past its duration.
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('40 radial menu: a tap outside closes it without reaching the '
      'page; closed items take no taps', (tester) async {
    final menu = await _pump(tester);
    menu.controller.open();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    expect(menu.tapped, ['Save']);

    await tester.tapAt(const Offset(50, 50));
    await tester.pumpAndSettle();
    expect(menu.controller.isOpen, isFalse);
    // The page underneath still gets the tap.
    expect(menu.tapped, ['Save', 'outside']);

    // Closed: the item sits under the button, invisible, and ignores taps.
    await tester.tap(find.text('Save'), warnIfMissed: false);
    expect(menu.tapped, ['Save', 'outside']);
  });

  testWidgets('40 radial menu: Enter opens with focus on the first item; '
      'Escape closes and returns focus to the button', (tester) async {
    final menu = await _pump(tester);
    final button = Focus.of(tester.element(find.byType(RotationTransition)));
    button.requestFocus();
    await tester.pump();
    expect(button.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(menu.controller.isOpen, isTrue);
    expect(button.hasPrimaryFocus, isFalse);
    final shareFocus = Focus.of(tester.element(find.text('Share')));
    expect(shareFocus.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu.controller.isOpen, isFalse);
    expect(button.hasPrimaryFocus, isTrue);

    // Closed items are skipped by Tab.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(Focus.of(tester.element(find.text('Share'))).hasFocus, isFalse);
  });

  testWidgets('40 radial menu: the button reports expanded; closed items '
      'are hidden from screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    final menu = await _pump(tester);
    expect(
      tester.getSemantics(find.byType(RotationTransition)),
      isSemantics(
        label: 'Coupon actions',
        isButton: true,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );
    expect(find.semantics.byLabel('Share'), findsNothing);
    menu.controller.open();
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.byType(RotationTransition)),
      isSemantics(hasExpandedState: true, isExpanded: true),
    );
    expect(find.semantics.byLabel('Share'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('40 radial menu: reduced motion opens and closes at once', (
    tester,
  ) async {
    final menu = await _pump(tester, reduce: true);
    menu.controller.toggle();
    await tester.pump();
    expect(_at(tester, 'Report').dx, closeTo(-84, 0.01));
    expect(tester.hasRunningAnimations, isFalse);
    menu.controller.toggle();
    await tester.pump();
    expect(_opacity(tester, 'Report'), 0);
  });

  testWidgets('40 radial menu: leaving mid-stagger is clean', (tester) async {
    final menu = await _pump(tester);
    menu.controller.open();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(menu.controller.isOpen, isFalse);
  });
}
