import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations_example/main.dart' as app;

void main() {
  // A ListTile.tileColor is painted on the nearest Material. With none inside
  // the slide, the backgrounds stayed where the slide began while the titles
  // moved on, which only shows in the pixels.
  testWidgets('the staggered tiles slide in with their backgrounds', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(800, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    app.main();
    // The showcase loops forever, so it never settles.
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final (ui.Image image, ByteData pixels) = (await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & const Size(800, 1000));
      return (image, (await image.toByteData())!);
    }))!;
    addTearDown(image.dispose);
    int colorAt(Offset at) =>
        pixels.getUint32((at.dy.round() * image.width + at.dx.round()) * 4);

    for (var i = 0; i < 4; i++) {
      final tile = tester.getRect(
        find.widgetWithText(ListTile, 'Staggered item #$i'),
      );
      expect(
        colorAt(tile.centerLeft + const Offset(6, 0)),
        colorAt(tile.center),
        reason: 'the background of item #$i starts at its left edge',
      );
      expect(
        colorAt(tile.centerLeft - const Offset(6, 0)),
        isNot(colorAt(tile.center)),
        reason: 'the background of item #$i stands out from the screen',
      );
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
