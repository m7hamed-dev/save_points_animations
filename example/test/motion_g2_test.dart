import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/scenes_group_2.dart';

/// Hosts group-2 scene [index] the way the gallery does: inside
/// `MaterialApp` + `Directionality`, in a bounded box.
Future<ValueNotifier<int>> _host(
  WidgetTester tester, {
  required int index,
  double width = 390,
  TextDirection direction = TextDirection.rtl,
  bool reduceMotion = false,
  bool dark = false,
  double textScale = 1,
}) async {
  final scene = group2Scenes[index];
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
              height: 520,
              child: Builder(
                builder: (context) => scene.builder(context, play),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return play;
}

/// Plays the scene twice (the second mid-flight), lets it finish with fixed
/// pumps, then leaves mid-animation.
Future<void> _smoke(
  WidgetTester tester, {
  required int index,
  double width = 390,
  TextDirection direction = TextDirection.rtl,
  bool reduceMotion = false,
  bool dark = false,
  double textScale = 1,
}) async {
  final number = group2Scenes[index].number;
  final play = await _host(
    tester,
    index: index,
    width: width,
    direction: direction,
    reduceMotion: reduceMotion,
    dark: dark,
    textScale: textScale,
  );
  await tester.pump(const Duration(milliseconds: 100));
  play.value++;
  await tester.pump(const Duration(milliseconds: 300));
  play.value++;
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  expect(tester.takeException(), isNull, reason: 'scene $number');
  play.value++;
  await tester.pump(const Duration(milliseconds: 120));
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
  expect(tester.takeException(), isNull, reason: 'scene $number');
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}

void main() {
  test('group 2 has scenes 11–20 with titles and hints', () {
    expect(group2Scenes.map((s) => s.number), [
      for (var n = 11; n <= 20; n++) n,
    ]);
    for (final s in group2Scenes) {
      expect(s.titleAr, isNotEmpty);
      expect(s.titleEn, isNotEmpty);
      expect(s.hint, isNotEmpty);
    }
  });

  for (var i = 0; i < 10; i++) {
    for (final width in const [320.0, 390.0, 736.0]) {
      for (final dir in TextDirection.values) {
        testWidgets('scene ${11 + i} at $width ${dir.name}', (tester) async {
          await _smoke(tester, index: i, width: width, direction: dir);
        });
      }
    }
    testWidgets('scene ${11 + i} reduced motion, dark, 1.3x text', (
      tester,
    ) async {
      await _smoke(
        tester,
        index: i,
        width: 320,
        reduceMotion: true,
        dark: true,
        textScale: 1.3,
      );
    });
    testWidgets('scene ${11 + i} 1.3x text, LTR, light', (tester) async {
      await _smoke(
        tester,
        index: i,
        width: 320,
        direction: TextDirection.ltr,
        textScale: 1.3,
      );
    });
  }

  testWidgets('11 heart burst: the label and announcement follow the heart', (
    tester,
  ) async {
    await _host(tester, index: 0);
    expect(find.text('أضف إلى المفضّلة'), findsOneWidget);
    await tester.tap(find.byType(FxHeartButton));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('في المفضّلة'), findsOneWidget);
    expect(find.text('أُضيف إلى المفضّلة'), findsOneWidget);
    await _leave(tester);
  });

  testWidgets('12 success draw: redeeming takes 500 points once; three '
      'redraws change nothing', (tester) async {
    await _host(tester, index: 1);
    expect(find.text('رصيدك: 1000 نقطة · القسائم: 0'), findsOneWidget);
    await tester.tap(find.text('استبدال'));
    await tester.pump();
    // A second press while the request runs is ignored.
    await tester.tap(find.text('جارٍ الاستبدال…'));
    await tester.pump(const Duration(milliseconds: 950));
    expect(find.text('رصيدك: 500 نقطة · القسائم: 1'), findsOneWidget);
    expect(find.text('تم الاستبدال، أضيفت قسيمة 25 ريالًا'), findsOneWidget);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('إعادة رسم العلامة'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('إعادة رسم العلامة'));
      for (var f = 0; f < 60; f++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }
    expect(find.text('رصيدك: 500 نقطة · القسائم: 1'), findsOneWidget);
    await _leave(tester);
  });

  testWidgets('13 error shake: Enter and the verify button behave the same', (
    tester,
  ) async {
    await _host(tester, index: 2);
    final field = find.byKey(const ValueKey('code-field'));
    await tester.tap(field);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final byEnter = tester.getTopLeft(field);
    expect(find.text('الرمز غير صحيح، تحقّق من الأرقام'), findsOneWidget);
    final editable = tester.state<EditableTextState>(find.byType(EditableText));
    expect(editable.widget.focusNode.hasFocus, isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    final rest = tester.getTopLeft(field);

    await tester.tap(find.text('تحقق'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(field), byEnter);
    expect(byEnter.dx - rest.dx, closeTo(7, 0.01));
    await tester.pump(const Duration(milliseconds: 500));

    // Typing clears the error; the right code applies the discount.
    await tester.enterText(field, 'SAVE20');
    await tester.pump();
    expect(find.text('الرمز غير صحيح، تحقّق من الأرقام'), findsNothing);
    await tester.tap(find.text('تحقق'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(field), rest);
    expect(find.text('تم تطبيق الخصم'), findsOneWidget);
    await _leave(tester);
  });

  testWidgets('17 add to cart: two adds 150ms apart count 2 and leave no '
      'copies', (tester) async {
    await _host(tester, index: 6);
    await tester.tap(find.text('أضف'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(find.text('أضف'));
    await tester.pump();
    expect(find.text('أُضيفت القهوة إلى السلّة، 2 في السلّة'), findsOneWidget);
    // Product icon + two flying copies.
    expect(find.byIcon(Icons.coffee), findsNWidgets(3));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byIcon(Icons.coffee), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await _leave(tester);
  });

  testWidgets('19 swipe reveal: open with ⋮, delete, undo puts the coupon '
      'back in place', (tester) async {
    await _host(tester, index: 8);
    String order() => tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.subtitle! as Text).data)
        .join(',');
    final before = order();
    await tester.tap(find.byTooltip('خيارات FREE50'));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // FREE50 is the second row; its delete button is now uncovered.
    await tester.tap(find.byIcon(Icons.delete_outline).at(1));
    await tester.pump(const Duration(milliseconds: 600));
    expect(order(), isNot(contains('FREE50')));
    expect(find.text('حُذف FREE50'), findsOneWidget);
    await tester.tap(find.text('تراجع'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(order(), before);
    expect(find.text('تراجع'), findsNothing);
    await _leave(tester);
  });

  testWidgets('20 magnetic hover: hovering never saves; a click saves once', (
    tester,
  ) async {
    await _host(tester, index: 9);
    final button = find.text('احفظ العرض');
    final center = tester.getCenter(button);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: center + const Offset(60, 40));
    addTearDown(mouse.removePointer);
    for (var i = 0; i < 8; i++) {
      await mouse.moveBy(const Offset(-5, -3));
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.text('احفظ العرض'), findsOneWidget);
    await tester.tapAt(tester.getCenter(button), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('محفوظ'), findsOneWidget);
    await _leave(tester);
  });
}
