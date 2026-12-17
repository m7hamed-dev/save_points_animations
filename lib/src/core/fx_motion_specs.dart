import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';

/// Shared motion definitions used across the catalog, so that a "pulse" or a
/// "rising entrance" looks the same wherever it appears.
abstract final class FxMotionSpecs {
  /// How long a [pulseScale] takes.
  static const Duration pulseDuration = Duration(milliseconds: 360);

  /// The pulse: scale 0.72 → 1.13 at 58% of [pulseDuration], then → 1.00.
  static final Animatable<double> pulseScale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 0.72,
        end: 1.13,
      ).chain(CurveTween(curve: FxCurves.glide)),
      weight: 58,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.13,
        end: 1.0,
      ).chain(CurveTween(curve: FxCurves.smoothStep)),
      weight: 42,
    ),
  ]);

  /// How long a [rise] takes.
  static const Duration riseDuration = Duration(milliseconds: 490);

  /// How far below its place a [rise] starts, in logical pixels.
  static const double riseOffset = 19;

  /// The scale a [rise] starts from.
  static const double riseScale = 0.965;

  /// The rising entrance at [progress] (0 → 1, linear): [child] starts
  /// [riseOffset] px below its place at [riseScale] and fully transparent,
  /// and ends in place at full size and opacity, eased with [FxCurves.glide].
  static Widget rise(Animation<double> progress, {required Widget child}) {
    return AnimatedBuilder(
      animation: progress,
      child: child,
      builder: (context, child) {
        final t = FxCurves.glide.transform(progress.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, riseOffset * (1 - t)),
            child: Transform.scale(
              scale: riseScale + (1 - riseScale) * t,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
