import 'package:material_ui/material_ui.dart';

/// Centres a group-5 scene and lets it scroll when the space is short
/// (narrow phones, large text), so it never overflows.
class G5Frame extends StatelessWidget {
  const G5Frame({super.key, required this.child, this.maxWidth = 420});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.hasBoundedHeight
                ? (constraints.maxHeight - 24).clamp(0, double.infinity)
                : 0,
          ),
          child: Center(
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

/// A code such as `SAVE20` or a time such as `09:00`: always left-to-right.
class G5Latin extends StatelessWidget {
  const G5Latin(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) =>
      Text(text, textDirection: TextDirection.ltr, style: style);
}
