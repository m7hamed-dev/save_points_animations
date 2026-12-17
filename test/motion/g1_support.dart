import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Wraps [child] for the group-1 motion tests: a bounded area, a direction,
/// and optionally reduced motion or scaled text.
Widget g1Host(
  Widget child, {
  TextDirection direction = TextDirection.rtl,
  bool reduceMotion = false,
  double textScale = 1,
  Size size = const Size(400, 600),
  bool app = false,
}) {
  if (app) {
    // A real app shell, for keyboard traversal and back-button handling.
    return MaterialApp(
      home: Builder(
        builder: (context) => g1Host(
          Material(child: child),
          direction: direction,
          reduceMotion: reduceMotion,
          textScale: textScale,
          size: size,
        ),
      ),
    );
  }
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      disableAnimations: reduceMotion,
      textScaler: TextScaler.linear(textScale),
    ),
    child: Directionality(
      textDirection: direction,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: size,
          child: DefaultTextStyle(
            style: const TextStyle(fontSize: 14, color: Color(0xFF000000)),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// Pumps [total] in [step] frames, calling [each] after every frame.
Future<void> pumpFrames(
  WidgetTester tester,
  Duration total, {
  Duration step = const Duration(milliseconds: 16),
  void Function(Duration elapsed)? each,
}) async {
  var elapsed = Duration.zero;
  while (elapsed < total) {
    final next = elapsed + step > total ? total - elapsed : step;
    await tester.pump(next);
    elapsed += next;
    each?.call(elapsed);
  }
}
