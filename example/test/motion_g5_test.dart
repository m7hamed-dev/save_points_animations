import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations_example/motion/scenes_group_5.dart';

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
    final scene = group5Scenes[index];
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
    expect(tester.takeException(), isNull, reason: 'scene ${scene.number}');
    // Play twice (the second mid-flight), then once more after it settled.
    play.value++;
    await tester.pump(const Duration(milliseconds: 300));
    play.value++;
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    play.value++;
    for (var i = 0; i < 15; i++) {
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

  test('group 5 has scenes 41–45 with titles and hints', () {
    expect(group5Scenes.map((s) => s.number), [41, 42, 43, 44, 45]);
    for (final scene in group5Scenes) {
      expect(scene.titleAr, isNotEmpty);
      expect(scene.titleEn, isNotEmpty);
      expect(scene.hint, isNotEmpty);
    }
  });

  for (var i = 0; i < 5; i++) {
    for (final width in const [320.0, 390.0, 736.0]) {
      for (final dir in TextDirection.values) {
        testWidgets('scene ${41 + i} at $width ${dir.name}', (tester) async {
          await pumpScene(tester, index: i, width: width, direction: dir);
        });
        testWidgets('scene ${41 + i} at $width ${dir.name}, dark, 1.3x text', (
          tester,
        ) async {
          await pumpScene(
            tester,
            index: i,
            width: width,
            direction: dir,
            dark: true,
            textScale: 1.3,
          );
        });
      }
    }
    testWidgets('scene ${41 + i} reduced motion', (tester) async {
      await pumpScene(
        tester,
        index: i,
        width: 390,
        direction: TextDirection.rtl,
        reduceMotion: true,
      );
    });
    testWidgets('scene ${41 + i} reduced motion, 320 LTR, 1.3x text', (
      tester,
    ) async {
      await pumpScene(
        tester,
        index: i,
        width: 320,
        direction: TextDirection.ltr,
        reduceMotion: true,
        textScale: 1.3,
      );
    });
  }
}
