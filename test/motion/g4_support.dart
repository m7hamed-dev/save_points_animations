// Shared fixtures for the group-4 motion tests (cards 31–40). Not a test
// file itself — it has no `_test` suffix.
import 'package:flutter/widgets.dart';

/// Hosts [child] the way the motion tests need it: a fixed text scale, an
/// optional reduced-motion flag and a text direction, centered.
Widget g4Host(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  bool reduce = false,
  bool center = true,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: const Size(800, 600),
      textScaler: TextScaler.noScaling,
      disableAnimations: reduce,
    ),
    child: Directionality(
      textDirection: dir,
      child: DefaultTextStyle(
        style: const TextStyle(fontSize: 14, color: Color(0xFF222222)),
        child: center ? Center(child: child) : child,
      ),
    ),
  );
}

/// A plain colored box with a label, for cards, covers and tiles.
Widget g4Box(String label, {Color color = const Color(0xFF6A11CB)}) =>
    ColoredBox(
      color: color,
      child: Center(
        child: Text(label, style: const TextStyle(color: Color(0xFFFFFFFF))),
      ),
    );
