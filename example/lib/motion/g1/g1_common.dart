import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

/// Demo coupon for the group-1 scenes. Local to the example.
@immutable
class G1Coupon {
  const G1Coupon(this.code, this.title, this.saving);

  /// Latin code; always shown left-to-right.
  final String code;
  final String title;

  /// Saving on a SAR 250 basket.
  final int saving;
}

/// The demo basket every saving is measured against.
const int g1Basket = 250;

/// Scroll-safe frame for a scene: padded, centered, never overflowing.
class G1Frame extends StatelessWidget {
  const G1Frame({super.key, required this.child, this.maxWidth = 520});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 32),
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Latin text (codes, amounts) that stays left-to-right in Arabic layouts.
class G1Ltr extends StatelessWidget {
  const G1Ltr(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: style, textDirection: TextDirection.ltr);
}

/// A coupon card surface: a shadow in light mode, a hairline in dark mode.
class G1CardSurface extends StatelessWidget {
  const G1CardSurface({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: dark ? Border.all(color: scheme.outlineVariant) : null,
        boxShadow: dark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x1F000000),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
      ),
      child: child,
    );
  }
}

/// Speaks [message] to screen readers.
void g1Announce(BuildContext context, String message) {
  final view = View.maybeOf(context);
  if (view == null) return;
  SemanticsService.sendAnnouncement(
    view,
    message,
    Directionality.maybeOf(context) ?? TextDirection.rtl,
  );
}
