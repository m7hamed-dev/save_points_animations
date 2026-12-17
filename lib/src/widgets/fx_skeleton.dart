import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/extensions/fx_widget_extensions.dart';

/// A shimmering skeleton placeholder for loading states.
///
/// ```dart
/// Column(
///   crossAxisAlignment: CrossAxisAlignment.start,
///   children: [
///     FxSkeleton.circle(size: 48),
///     const SizedBox(height: 12),
///     const FxSkeleton(width: 200),
///     const SizedBox(height: 8),
///     const FxSkeleton(width: 140),
///   ],
/// );
/// ```
///
/// [shimmerDuration] sets the length of one sweep, and [directional] makes
/// the sweep run from the reading start to the reading end (mirrored in
/// right-to-left layouts):
///
/// ```dart
/// const FxSkeleton(
///   width: 200,
///   shimmerDuration: Duration(milliseconds: 1100),
///   directional: true,
/// );
/// ```
class FxSkeleton extends StatelessWidget {
  /// A rectangular (rounded) block — the default line/box shape.
  const FxSkeleton({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = 8,
    this.baseColor = const Color(0xFFE6E6E6),
    this.highlightColor = const Color(0xFFF4F4F4),
    this.shimmerDuration,
    this.directional = false,
  });

  /// A circular avatar placeholder of the given [size].
  const FxSkeleton.circle({
    super.key,
    required double size,
    this.baseColor = const Color(0xFFE6E6E6),
    this.highlightColor = const Color(0xFFF4F4F4),
    this.shimmerDuration,
    this.directional = false,
  }) : width = size,
       height = size,
       borderRadius = size;

  final double? width;
  final double height;
  final double borderRadius;
  final Color baseColor;
  final Color highlightColor;

  /// The length of one shimmer sweep. `null` uses the theme's default
  /// animation duration.
  final Duration? shimmerDuration;

  /// Whether the sweep follows the reading direction (start → end, so right
  /// to left in RTL). When `false` it always runs left to right.
  final bool directional;

  /// The tilt of the default sweep, in radians.
  static const double _angle = 0.2;

  @override
  Widget build(BuildContext context) {
    final block = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: .circular(borderRadius),
      ),
    );
    // Honor "reduce motion": still show the placeholder block, just skip the
    // looping shimmer sweep.
    if (fxReduceMotion(context)) return block;
    final rtl =
        directional && Directionality.maybeOf(context) == TextDirection.rtl;
    return block
        .animate(duration: shimmerDuration)
        .shimmer(color: highlightColor, angle: rtl ? math.pi - _angle : _angle)
        .looping();
  }
}
