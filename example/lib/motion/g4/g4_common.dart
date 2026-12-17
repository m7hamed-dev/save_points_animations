import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Scroll-safe frame for a group-4 scene: padded, centered, at most 420 wide,
/// never overflowing at any width or text size.
class G4Frame extends StatelessWidget {
  const G4Frame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 32),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// A frame for scenes that fill the whole area (sheets, lists, nav bars):
/// centered and at most 420 wide, with the full height.
class G4FillFrame extends StatelessWidget {
  const G4FillFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: child,
      ),
    );
  }
}

/// Codes and numbers always read left to right, even in Arabic text.
class G4Ltr extends StatelessWidget {
  const G4Ltr(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Text(text, style: style),
  );
}

/// A one-line status that screen readers announce when it changes.
class G4Status extends StatelessWidget {
  const G4Status(this.text, {super.key, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: error ? scheme.error : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
