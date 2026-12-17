import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/extensions/fx_widget_extensions.dart';

/// A vertical timeline — dots joined by a connector line, with each entry's
/// content revealing in, staggered.
///
/// ```dart
/// FxTimeline(items: const [Text('Ordered'), Text('Shipped'), Text('Delivered')]);
/// ```
class FxTimeline extends StatelessWidget {
  const FxTimeline({
    super.key,
    required this.items,
    this.color = const Color(0xFF448AFF),
    this.dotSize = 14,
    this.lineWidth = 2,
    this.spacing = 20,
    this.interval = const Duration(milliseconds: 90),
  });

  final List<Widget> items;
  final Color color;
  final double dotSize;
  final double lineWidth;
  final double spacing;
  final Duration interval;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++)
            // A Stack (not IntrinsicHeight) lets the connector span the
            // entry's height without asking the item for intrinsic sizes,
            // which e.g. a LayoutBuilder item cannot provide.
            Stack(
              children: [
                if (i < items.length - 1)
                  PositionedDirectional(
                    start: (dotSize - lineWidth) / 2,
                    top: dotSize,
                    bottom: 0,
                    width: lineWidth,
                    child: ColoredBox(color: color.withValues(alpha: 0.4)),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: dotSize,
                      height: dotSize,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: spacing),
                        child: items[i]
                            .animate()
                            .fadeIn()
                            .slideX(0.12)
                            .delay(interval * i),
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}
