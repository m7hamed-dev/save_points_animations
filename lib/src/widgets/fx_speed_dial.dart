import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// An expanding action menu — tap the main button and the [children] fan out
/// (staggered) above it while the main icon rotates.
///
/// ```dart
/// FxSpeedDial(
///   icon: const Icon(Icons.add, color: Colors.white),
///   children: [shareButton, editButton, deleteButton],
/// );
/// ```
class FxSpeedDial extends StatefulWidget {
  const FxSpeedDial({
    super.key,
    required this.icon,
    required this.children,
    this.backgroundColor = const Color(0xFF448AFF),
    this.size = 56,
    this.spacing = 12,
    this.duration = const Duration(milliseconds: 320),
  });

  final Widget icon;

  /// The mini action widgets, ordered nearest-to-main first.
  final List<Widget> children;
  final Color backgroundColor;
  final double size;
  final double spacing;
  final Duration duration;

  @override
  State<FxSpeedDial> createState() => _FxSpeedDialState();
}

class _FxSpeedDialState extends State<FxSpeedDial>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didUpdateWidget(covariant FxSpeedDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
  }

  void _toggle() {
    _open = !_open;
    if (reduceMotion) {
      _controller.value = _open ? 1 : 0;
    } else {
      _open ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Animation<double> _staggered(int indexFromBottom) {
    final n = widget.children.length;
    final start = n <= 1 ? 0.0 : (indexFromBottom / n) * 0.5;
    // A CurveTween-driven animation (unlike a CurvedAnimation, which would
    // have to be disposed) is safe to recreate on every build.
    return _controller.drive(
      CurveTween(curve: Interval(start, 1, curve: Curves.easeOutBack)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    // children[0] is nearest the main button, i.e. laid out last (lowest) in
    // the Column; the furthest (top) item gets the largest stagger.
    for (var i = widget.children.length - 1; i >= 0; i--) {
      final anim = _staggered(i);
      items.add(
        SizeTransition(
          sizeFactor: anim,
          // Size to the action's own width, so under bounded width (Center,
          // a FAB slot) it stays end-aligned above the main button instead of
          // stretching across and sitting at the start.
          fixedCrossAxisSizeFactor: 1,
          child: FadeTransition(
            opacity: anim,
            child: Padding(
              padding: EdgeInsets.only(bottom: widget.spacing),
              child: ScaleTransition(scale: anim, child: widget.children[i]),
            ),
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ...items,
          Semantics(
            button: true,
            label: 'Menu',
            child: GestureDetector(
              onTap: _toggle,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  color: widget.backgroundColor,
                  shape: BoxShape.circle,
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 8,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: RotationTransition(
                    turns: Tween<double>(
                      begin: 0,
                      end: 0.125,
                    ).animate(_controller),
                    child: widget.icon,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
