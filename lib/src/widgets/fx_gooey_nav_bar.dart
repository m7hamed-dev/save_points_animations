import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_nav_item.dart';

/// A bottom nav bar with a "gooey" blob highlight that stretches as it travels
/// between the selected items, then settles.
///
/// ```dart
/// FxGooeyNavBar(items: navItems, currentIndex: i, onTap: setIndex);
/// ```
class FxGooeyNavBar extends StatefulWidget {
  const FxGooeyNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.color = const Color(0xFF448AFF),
    this.iconColor = const Color(0xFF9E9E9E),
    this.selectedIconColor = const Color(0xFFFFFFFF),
    this.background = const Color(0xFFFFFFFF),
    this.height = 64,
    this.duration = const Duration(milliseconds: 420),
  });

  final List<FxNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final Color color;
  final Color iconColor;
  final Color selectedIconColor;
  final Color background;
  final double height;
  final Duration duration;

  @override
  State<FxGooeyNavBar> createState() => _FxGooeyNavBarState();
}

class _FxGooeyNavBarState extends State<FxGooeyNavBar>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller;

  // Where the blob travels from, as a (fractional) item index.
  late double _from = widget.currentIndex.toDouble();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1,
    );
  }

  @override
  void didUpdateWidget(covariant FxGooeyNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.currentIndex != widget.currentIndex) {
      // Start from where the blob is now, so a tap mid-flight retargets it
      // smoothly instead of snapping back to the previous destination.
      final t = Curves.easeInOut.transform(_controller.value);
      _from += (oldWidget.currentIndex - _from) * t;
      if (reduceMotion) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void onReduceMotionChanged(bool reduce) {
    if (reduce) {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.items.length;
    return RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = constraints.maxWidth / n;
            const blob = 46.0;
            return AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = Curves.easeInOut.transform(_controller.value);
                final oldX = (_from + 0.5) * itemWidth;
                final newX = (widget.currentIndex + 0.5) * itemWidth;
                final x = oldX + (newX - oldX) * t;
                // Bulge horizontally at the midpoint of travel.
                final travel = (newX - oldX).abs() / itemWidth;
                final stretch = 1 + math.sin(t * math.pi) * travel * 0.6;
                final w = blob * stretch;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    // Measured from the start edge, like the Row of items
                    // (which mirrors under right-to-left text).
                    Positioned.directional(
                      textDirection: Directionality.of(context),
                      start: x - w / 2,
                      top: (widget.height - blob) / 2,
                      child: Container(
                        width: w,
                        height: blob,
                        decoration: BoxDecoration(
                          color: widget.color,
                          borderRadius: .circular(blob / 2),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < n; i++)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: i == widget.currentIndex,
                              label: widget.items[i].label,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => widget.onTap(i),
                                child: Center(
                                  child: IconTheme.merge(
                                    data: IconThemeData(
                                      color: i == widget.currentIndex
                                          ? widget.selectedIconColor
                                          : widget.iconColor,
                                    ),
                                    child: widget.items[i].icon,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
