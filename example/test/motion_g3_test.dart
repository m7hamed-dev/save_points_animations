import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations_example/motion/scenes_group_3.dart';

void main() {
  Future<void> pumpScene(
    WidgetTester tester, {
    required int index,
    required double width,
    required TextDirection direction,
    bool reduceMotion = false,
    bool dark = false,
    double textScale = 1,
  }) async {
    final scene = group3Scenes[index];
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
    // Play twice (the second mid-flight), then let everything finish.
    play.value++;
    await tester.pump(const Duration(milliseconds: 300));
    play.value++;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(tester.takeException(), isNull, reason: 'scene ${scene.number}');
    // Leave the screen mid-animation: no late setState or leaked timers.
    play.value++;
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull, reason: 'scene ${scene.number}');
  }

  test('group 3 has scenes 21–30', () {
    expect(group3Scenes.map((s) => s.number), [
      for (var n = 21; n <= 30; n++) n,
    ]);
  });

  for (var i = 0; i < 10; i++) {
    for (final width in const [320.0, 390.0, 736.0]) {
      for (final dir in TextDirection.values) {
        testWidgets('scene ${21 + i} at $width ${dir.name}', (tester) async {
          await pumpScene(tester, index: i, width: width, direction: dir);
        });
      }
    }
    testWidgets('scene ${21 + i} 1.3x text, LTR, light', (tester) async {
      await pumpScene(
        tester,
        index: i,
        width: 320,
        direction: TextDirection.ltr,
        textScale: 1.3,
      );
    });
    testWidgets('scene ${21 + i} reduced motion, dark, 1.3x text', (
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

  testWidgets('21 blur reveal: the code is read only once revealed', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final play = ValueNotifier<int>(0);
    addTearDown(play.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => group3Scenes[0].builder(context, play),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('رمز مخفي'), findsOneWidget);
    expect(find.bySemanticsLabel('SAVE20'), findsNothing);
    await tester.tap(find.text('كشف الرمز'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.bySemanticsLabel('SAVE20'), findsOneWidget);
    expect(find.text('إخفاء الرمز'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('30 glass notification: play shows one notification', (
    tester,
  ) async {
    final play = ValueNotifier<int>(0);
    addTearDown(play.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => group3Scenes[9].builder(context, play),
          ),
        ),
      ),
    );
    play.value++;
    await tester.pump(const Duration(milliseconds: 300));
    play.value++;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 360));
    expect(find.textContaining('كوبون SAVE20'), findsOneWidget);
    expect(find.textContaining('إضافة 50'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
