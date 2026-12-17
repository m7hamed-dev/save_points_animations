import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:save_points_animations_example/motion/motion_scene.dart';
import 'package:save_points_animations_example/motion/scenes_group_6.dart';

void main() {
  test('46–50: group 6 lists one scene per card, in order', () {
    expect(group6Scenes.map((s) => s.number), [46, 47, 48, 49, 50]);
    for (final s in group6Scenes) {
      expect(s.titleAr, isNotEmpty);
      expect(s.titleEn, isNotEmpty);
      expect(s.hint, isNotEmpty);
    }
  });

  Future<void> pumpScene(
    WidgetTester tester,
    MotionScene scene,
    ValueNotifier<int> play, {
    required double width,
    required TextDirection direction,
    bool dark = false,
    bool reduceMotion = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduceMotion,
              textScaler: const TextScaler.linear(1.3),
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
      ),
    );
  }

  for (final scene in group6Scenes) {
    for (final width in const [320.0, 390.0, 736.0]) {
      for (final direction in TextDirection.values) {
        final dark = direction == TextDirection.ltr;
        testWidgets('${scene.number} scene: plays at ${width.toInt()}px '
            '${direction.name}${dark ? ' dark' : ''} with no exception', (
          tester,
        ) async {
          final play = ValueNotifier<int>(0);
          addTearDown(play.dispose);
          await pumpScene(
            tester,
            scene,
            play,
            width: width,
            direction: direction,
            dark: dark,
          );
          expect(tester.takeException(), isNull);
          for (var i = 0; i < 3; i++) {
            play.value++;
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            expect(tester.takeException(), isNull);
            await tester.pump(const Duration(milliseconds: 3200));
            expect(tester.takeException(), isNull);
          }
          // Leave the screen mid-animation.
          play.value++;
          await tester.pump(const Duration(milliseconds: 200));
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('${scene.number} scene: plays under reduced motion', (
      tester,
    ) async {
      final play = ValueNotifier<int>(0);
      addTearDown(play.dispose);
      await pumpScene(
        tester,
        scene,
        play,
        width: 390,
        direction: TextDirection.rtl,
        reduceMotion: true,
      );
      for (var i = 0; i < 3; i++) {
        play.value++;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  }
}
