import 'package:flutter/widgets.dart';

/// A before/after comparison slider. [before] fills the frame; [after] is
/// revealed up to a draggable vertical divider. Drag anywhere to move the
/// divider; it eases toward the touch point.
///
/// ```dart
/// FxImageCompare(before: Image.asset('a.jpg'), after: Image.asset('b.jpg'));
/// ```
class FxImageCompare extends StatefulWidget {
  const FxImageCompare({
    super.key,
    required this.before,
    required this.after,
    this.height = 220,
    this.initialPosition = 0.5,
    this.dividerColor = const Color(0xFFFFFFFF),
    this.dividerWidth = 3,
    this.borderRadius = 16,
  });

  final Widget before;
  final Widget after;
  final double height;
  final double initialPosition;
  final Color dividerColor;
  final double dividerWidth;
  final double borderRadius;

  @override
  State<FxImageCompare> createState() => _FxImageCompareState();
}

class _FxImageCompareState extends State<FxImageCompare> {
  late double _pos = widget.initialPosition;
  bool _dragging = false;

  void _update(double dx, double width) {
    setState(() => _pos = (dx / width).clamp(0.0, 1.0));
  }

  // Step for the screen-reader increase / decrease actions.
  static const double _step = 0.1;

  void _nudge(double delta) {
    setState(() => _pos = (_pos + delta).clamp(0.0, 1.0));
  }

  String _percent(double v) => '${(v.clamp(0.0, 1.0) * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final duration = _dragging
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // Exposed as a slider: the drag gestures can't be performed by a
        // screen reader, so it gets increase / decrease actions instead.
        return Semantics(
          slider: true,
          value: _percent(_pos),
          increasedValue: _percent(_pos + _step),
          decreasedValue: _percent(_pos - _step),
          onIncrease: () => _nudge(_step),
          onDecrease: () => _nudge(-_step),
          child: ClipRRect(
            borderRadius: .circular(widget.borderRadius),
            child: GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) {
                setState(() => _dragging = true);
                _update(d.localPosition.dx, width);
              },
              onHorizontalDragUpdate: (d) => _update(d.localPosition.dx, width),
              onHorizontalDragEnd: (_) => setState(() => _dragging = false),
              onTapDown: (d) => _update(d.localPosition.dx, width),
              child: SizedBox(
                height: widget.height,
                width: width,
                child: Stack(
                  children: [
                    Positioned.fill(child: widget.before),
                    // The reveal edge eases exactly like the divider below, so
                    // the two stay together after a tap.
                    Positioned.fill(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: _pos),
                        duration: duration,
                        curve: Curves.easeOut,
                        child: widget.after,
                        builder: (context, pos, after) => ClipRect(
                          clipper: _RevealClipper(pos),
                          child: after,
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: duration,
                      curve: Curves.easeOut,
                      left: _pos * width - widget.dividerWidth / 2,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: widget.dividerWidth,
                        color: widget.dividerColor,
                      ),
                    ),
                    AnimatedPositioned(
                      duration: duration,
                      curve: Curves.easeOut,
                      left: _pos * width - 16,
                      top: widget.height / 2 - 16,
                      child: _Handle(color: widget.dividerColor),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RevealClipper extends CustomClipper<Rect> {
  const _RevealClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(_RevealClipper oldClipper) =>
      oldClipper.fraction != fraction;
}

class _Handle extends StatelessWidget {
  const _Handle({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6)],
      ),
      // A simple left/right arrow pair, drawn without the Material icon font.
      // Decorative: the slider semantics above describe the control.
      child: const Center(
        child: ExcludeSemantics(
          child: Text(
            '⟺',
            style: TextStyle(color: Color(0xFF444444), fontSize: 16, height: 1),
          ),
        ),
      ),
    );
  }
}
