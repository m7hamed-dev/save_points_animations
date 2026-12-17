import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/scenes_group_1.dart';

Widget _host(
  int index,
  ValueNotifier<int> play, {
  double width = 390,
  TextDirection direction = TextDirection.rtl,
  bool reduceMotion = false,
  bool dark = false,
  double textScale = 1,
}) {
  final scene = group1Scenes[index];
  return MaterialApp(
    theme: ThemeData(
      brightness: dark ? Brightness.dark : Brightness.light,
      useMaterial3: true,
    ),
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 700),
        disableAnimations: reduceMotion,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: SizedBox(
            width: width,
            height: 560,
            child: Builder(builder: (context) => scene.builder(context, play)),
          ),
        ),
      ),
    ),
  );
}

void main() {
  Future<ValueNotifier<int>> pumpHost(
    WidgetTester tester,
    int index, {
    double width = 390,
    TextDirection direction = TextDirection.rtl,
    bool reduceMotion = false,
    bool dark = false,
    double textScale = 1,
  }) async {
    final play = ValueNotifier<int>(0);
    addTearDown(play.dispose);
    tester.view
      ..physicalSize = Size(width, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        index,
        play,
        width: width,
        direction: direction,
        reduceMotion: reduceMotion,
        dark: dark,
        textScale: textScale,
      ),
    );
    return play;
  }

  Future<void> exercise(
    WidgetTester tester,
    int index, {
    double width = 390,
    TextDirection direction = TextDirection.rtl,
    bool reduceMotion = false,
    bool dark = false,
    double textScale = 1,
  }) async {
    final number = group1Scenes[index].number;
    final play = await pumpHost(
      tester,
      index,
      width: width,
      direction: direction,
      reduceMotion: reduceMotion,
      dark: dark,
      textScale: textScale,
    );
    await tester.pump(const Duration(milliseconds: 100));
    // Play, play again mid-flight, then a few more rounds to cycle states.
    play.value++;
    await tester.pump(const Duration(milliseconds: 300));
    play.value++;
    for (var round = 0; round < 3; round++) {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      play.value++;
    }
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(tester.takeException(), isNull, reason: 'scene $number');
    // Leave mid-animation: no late setState or leaked timers.
    play.value++;
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull, reason: 'scene $number');
  }

  test('group 1 has scenes 1–10', () {
    expect(group1Scenes.map((s) => s.number), [
      for (var n = 1; n <= 10; n++) n,
    ]);
  });

  for (var i = 0; i < 10; i++) {
    for (final width in const [320.0, 390.0, 736.0]) {
      for (final dir in TextDirection.values) {
        testWidgets('scene ${i + 1} at $width ${dir.name}', (tester) async {
          await exercise(tester, i, width: width, direction: dir);
        });
      }
    }
    testWidgets('scene ${i + 1} 1.3x text, LTR, light', (tester) async {
      await exercise(
        tester,
        i,
        width: 320,
        direction: TextDirection.ltr,
        textScale: 1.3,
      );
    });
    testWidgets('scene ${i + 1} reduced motion, dark, 1.3x text', (
      tester,
    ) async {
      await exercise(
        tester,
        i,
        width: 320,
        reduceMotion: true,
        dark: true,
        textScale: 1.3,
      );
    });
  }

  testWidgets('scene 10: pick a coupon, save it, open the wallet, go back', (
    tester,
  ) async {
    await pumpHost(tester, 9);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('g1-10-save-FLAT30')));
    await tester.pump();
    expect(find.text('محفوظ'), findsOneWidget);
    expect(find.text('المحفظة (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('g1-10-wallet')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // Mid-transition: a tap on the offers page underneath does nothing.
    await tester.tap(
      find.byKey(const ValueKey('g1-10-save-SAVE20')),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('g1-10-wallet-FLAT30')), findsOneWidget);
    expect(find.byKey(const ValueKey('g1-10-wallet-SAVE20')), findsNothing);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('g1-10-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('g1-10-back')), findsNothing);
    expect(find.text('المحفظة (1)'), findsOneWidget);

    // The system back button closes the wallet, not the gallery page.
    await tester.tap(find.byKey(const Key('g1-10-wallet')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('g1-10-back')), findsNothing);
    expect(find.byKey(const Key('g1-10-wallet')), findsOneWidget);
  });

  testWidgets('scene 8: the latest choice wins over a pending retry', (
    tester,
  ) async {
    await pumpHost(tester, 7);
    await tester.tap(find.byKey(const ValueKey('g1-08-error')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('g1-08-retry')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('g1-08-empty')));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 500));
    final chip = tester.widget<ChoiceChip>(
      find.byKey(const ValueKey('g1-08-empty')),
    );
    expect(chip.selected, isTrue);
    // No success list in the live switcher.
    expect(
      find.descendant(
        of: find.byType(FxSwitcher),
        matching: find.text('SAVE20'),
      ),
      findsNothing,
    );
  });

  testWidgets('scene 8: the state area keeps its height', (tester) async {
    await pumpHost(tester, 7);
    await tester.pump();
    final area = find.byKey(const Key('g1-08-area'));
    final heights = <double>{tester.getSize(area).height};
    for (final s in ['loading', 'empty', 'error', 'success']) {
      await tester.tap(find.byKey(ValueKey('g1-08-$s')));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 80));
        heights.add(tester.getSize(area).height);
      }
    }
    expect(heights, hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('scene 4: five quick taps send one request; then a failure '
      'and a successful retry', (tester) async {
    await pumpHost(tester, 3);
    final button = find.byKey(const Key('g1-04-button'));
    for (var i = 0; i < 5; i++) {
      await tester.tap(button, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 30));
    }
    FxButtonState state() => tester.widget<FxProgressButton>(button).state;
    expect(state(), FxButtonState.loading);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(state(), FxButtonState.error);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(button);
    await tester.pump();
    expect(state(), FxButtonState.loading);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(state(), FxButtonState.success);
    await tester.pump(const Duration(seconds: 3));
    expect(state(), FxButtonState.idle);
  });

  testWidgets('scene 3: auto-play presses the real button and adds 5 points '
      'once', (tester) async {
    final play = await pumpHost(tester, 2);
    await tester.pump();
    expect(find.text('120'), findsOneWidget);
    play.value++;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('125'), findsOneWidget);
  });

  testWidgets('scene 9: tap the gift card, drag down to close', (tester) async {
    await pumpHost(tester, 8);
    await tester.tap(find.text('بطاقة هدية').first);
    await tester.pumpAndSettle();
    expect(find.text('تفاصيل البطاقة'), findsOneWidget);
    await tester.timedDrag(
      find.text('تفاصيل البطاقة'),
      const Offset(0, 120),
      const Duration(milliseconds: 700),
    );
    await tester.pumpAndSettle();
    expect(find.text('تفاصيل البطاقة'), findsNothing);
  });
}
