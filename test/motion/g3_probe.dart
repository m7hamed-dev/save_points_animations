import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:save_points_animations/src/builders/fx_paint_composite.dart';

import '../support/fx_probe.dart';

/// A bounded host for group-3 tests.
Widget g3Host(
  Widget child, {
  Key? key,
  TextDirection direction = TextDirection.rtl,
  bool reduceMotion = false,
  double textScale = 1,
  Size size = const Size(400, 800),
}) {
  return MediaQuery(
    key: key,
    data: MediaQueryData(
      size: size,
      disableAnimations: reduceMotion,
      textScaler: TextScaler.linear(textScale),
    ),
    child: Directionality(
      textDirection: direction,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: size.width, height: size.height, child: child),
      ),
    ),
  );
}

/// The opacity [finder] is painted with (widgets and the engine's composite).
double g3Opacity(WidgetTester tester, Finder finder) =>
    fxPaintedOpacity(tester, finder);

/// The product of every transform between [finder] and the root, from
/// `Transform` widgets and the engine's paint composite.
Matrix4 g3Transform(WidgetTester tester, Finder finder) {
  var m = Matrix4.identity();
  RenderObject? node = tester.renderObject(finder);
  while (node != null) {
    if (node is RenderTransform) {
      final t = Matrix4.identity();
      node.applyPaintTransform(node.child!, t);
      m = t..multiply(m);
    }
    if (node is RenderFxPaintComposite) {
      m = node.frame.transform.clone()..multiply(m);
    }
    node = node.parent;
  }
  return m;
}

/// The scale along X encoded in [m] (no rotation about Z assumed).
double g3ScaleX(Matrix4 m) => m.entry(0, 0);

/// Whether an [ImageFiltered] blur sits above [finder].
bool g3Blurred(WidgetTester tester, Finder finder) => find
    .ancestor(of: finder, matching: find.byType(ImageFiltered))
    .evaluate()
    .isNotEmpty;
