import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/scenes_group_4.dart';

void main() {
  Future<ValueNotifier<int>> host(
    WidgetTester tester, {
    required int index,
    required double width,
    required TextDirection direction,
    bool reduceMotion = false,
    bool dark = false,
    double textScale = 1,
  }) async {
    final scene = group4Scenes[index];
    final play = ValueNotifier<int>(0);
    addTearDown(play.dispose);
    tester.view
      ..physicalSize = Size(width, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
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
                child: Builder(
                  builder: (context) => scene.builder(context, play),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    return play;
  }

  Future<void> pumpScene(
    WidgetTester tester, {
    required int index,
    required double width,
    required TextDirection direction,
    bool reduceMotion = false,
    bool dark = false,
    double textScale = 1,
  }) async {
    final number = group4Scenes[index].number;
    final play = await host(
      tester,
      index: index,
      width: width,
      direction: direction,
      reduceMotion: reduceMotion,
      dark: dark,
      textScale: textScale,
    );
    // Play twice (the second mid-flight), then let everything finish.
    play.value++;
    await tester.pump(const Duration(milliseconds: 300));
    play.value++;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(tester.takeException(), isNull, reason: 'scene $number');
    // Leave the screen mid-animation: no late setState or leaked timers.
    play.value++;
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull, reason: 'scene $number');
  }

  test('group 4 has scenes 31–40', () {
    expect(group4Scenes.map((s) => s.number), [
      for (var n = 31; n <= 40; n++) n,
    ]);
  });

  for (var i = 0; i < 10; i++) {
    for (final width in const [320.0, 390.0, 736.0]) {
      for (final dir in TextDirection.values) {
        testWidgets('scene ${31 + i} at $width ${dir.name}', (tester) async {
          await pumpScene(tester, index: i, width: width, direction: dir);
        });
      }
    }
    testWidgets('scene ${31 + i} 1.3x text, LTR, light', (tester) async {
      await pumpScene(
        tester,
        index: i,
        width: 320,
        direction: TextDirection.ltr,
        textScale: 1.3,
      );
    });
    testWidgets('scene ${31 + i} reduced motion, dark, 1.3x text', (
      tester,
    ) async {
      await pumpScene(
        tester,
        index: i,
        width: 320,
        direction: TextDirection.rtl,
        reduceMotion: true,
        dark: true,
        textScale: 1.3,
      );
    });
  }

  testWidgets('32 slide to confirm: auto-play only hints, never confirms', (
    tester,
  ) async {
    final play = await host(
      tester,
      index: 1,
      width: 390,
      direction: TextDirection.rtl,
    );
    for (var i = 0; i < 4; i++) {
      play.value++;
      await tester.pump(const Duration(milliseconds: 700));
    }
    expect(find.text('تم التأكيد'), findsNothing);
    expect(find.textContaining('تم تأكيد الطلب'), findsNothing);
  });

  testWidgets('32 slide to confirm: a slide confirms once; reset re-arms', (
    tester,
  ) async {
    await host(tester, index: 1, width: 390, direction: TextDirection.ltr);
    final track = tester.getRect(find.byType(FxSlideToConfirm));
    final g = await tester.startGesture(
      Offset(track.left + 28, track.center.dy),
    );
    for (var i = 0; i < 40; i++) {
      await g.moveBy(Offset(track.width / 40, 0));
      await tester.pump();
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(find.text('تم التأكيد'), findsOneWidget);
    await tester.tap(find.text('إعادة المثال'));
    await tester.pumpAndSettle();
    expect(find.text('اسحب للتأكيد'), findsOneWidget);
  });

  testWidgets('39 hold to claim: auto-play never credits points; a hold '
      'credits +100 once', (tester) async {
    final play = await host(
      tester,
      index: 8,
      width: 390,
      direction: TextDirection.rtl,
    );
    play.value++;
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('الرصيد: 1250 نقطة'), findsOneWidget);

    final button = tester.getCenter(find.byType(FxHoldButton));
    var g = await tester.startGesture(button);
    // The ring starts on the first frame after the touch.
    await tester.pump();
    for (var i = 0; i < 11; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('الرصيد: 1350 نقطة'), findsOneWidget);

    // Claimed: another hold does nothing until the example is reset.
    g = await tester.startGesture(button);
    for (var i = 0; i < 11; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('الرصيد: 1350 نقطة'), findsOneWidget);
  });

  testWidgets('37 pull to refresh: a pull loads three offers once; a stale '
      'request is dropped on leave', (tester) async {
    await host(tester, index: 6, width: 390, direction: TextDirection.rtl);
    final list = find.byType(ListView);
    final g = await tester.startGesture(
      tester.getRect(list).topCenter + const Offset(0, 40),
    );
    for (var i = 0; i < 12; i++) {
      await g.moveBy(const Offset(0, 12));
      await tester.pump();
    }
    // The list follows the finger, damped (85 × (1 − e^(−d/72))).
    final pulled =
        tester.getTopLeft(find.byType(ListTile).first).dy -
        tester.getTopLeft(find.byType(FxRefreshIndicator)).dy;
    expect(pulled, inExclusiveRange(58, 85));
    await g.up();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('جارٍ التحديث'), findsOneWidget);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('تم التحديث، 3 عروض جديدة'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));

    // Leave mid-request: nothing fires afterwards.
    await tester.tap(find.text('تحديث'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
