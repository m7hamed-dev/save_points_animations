import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// How [FxSwitcher] animates between two children.
enum FxSwitcherEffect {
  /// Cross-fade.
  fade,

  /// Fade + subtle scale.
  scaleFade,

  /// Fade + slide up.
  slideUp,

  /// Fade + slide in horizontally.
  slideHorizontal,

  /// Fade + slight rotation.
  rotationFade,

  /// The incoming child rises 14 px, grows from 0.93 and sharpens from a
  /// 5 px blur while fading in; the outgoing child only fades out. Only the
  /// newest outgoing child is kept, so rapid switches never stack up.
  ///
  /// ```dart
  /// FxSwitcher(
  ///   effect: FxSwitcherEffect.riseBlur,
  ///   duration: const Duration(milliseconds: 430),
  ///   reverseDuration: const Duration(milliseconds: 215),
  ///   curve: FxCurves.glide,
  ///   switchOutCurve: FxCurves.smoothStep,
  ///   child: KeyedSubtree(key: ValueKey(state), child: body),
  /// );
  /// ```
  riseBlur,
}

/// Animates between children when [child] changes — like [AnimatedSwitcher],
/// but with the package's motion presets.
///
/// Give successive children **distinct keys** (e.g. `ValueKey`) so the switcher
/// knows the content changed:
///
/// ```dart
/// FxSwitcher(
///   effect: FxSwitcherEffect.scaleFade,
///   child: _loading
///       ? const CircularProgressIndicator(key: ValueKey('load'))
///       : Text(data, key: ValueKey(data)),
/// );
/// ```
class FxSwitcher extends StatelessWidget {
  const FxSwitcher({
    super.key,
    required this.child,
    this.effect = FxSwitcherEffect.scaleFade,
    this.duration = const Duration(milliseconds: 350),
    this.curve = Curves.easeOutCubic,
    this.alignment = Alignment.center,
    this.reverseDuration,
    this.switchOutCurve,
  });

  final Widget child;
  final FxSwitcherEffect effect;
  final Duration duration;
  final Curve curve;
  final AlignmentGeometry alignment;

  /// How long the outgoing child takes to leave. Defaults to [duration].
  final Duration? reverseDuration;

  /// The easing of the outgoing child. Defaults to [curve].
  final Curve? switchOutCurve;

  @override
  Widget build(BuildContext context) {
    // Under reduce-motion, collapse the preset transforms to a plain cross-fade
    // over a short duration so content still swaps without moving/scaling.
    final reduce = fxReduceMotion(context);
    final effectiveEffect = reduce ? FxSwitcherEffect.fade : effect;
    final single = effectiveEffect == FxSwitcherEffect.riseBlur;
    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: reverseDuration,
      switchInCurve: curve,
      switchOutCurve: switchOutCurve ?? curve,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: alignment,
        children: [
          if (single && previousChildren.isNotEmpty)
            previousChildren.last
          else
            ...previousChildren,
          ?currentChild,
        ],
      ),
      transitionBuilder: (child, animation) =>
          _switcherTransition(effectiveEffect, child, animation),
      child: child,
    );
  }
}

Widget _switcherTransition(
  FxSwitcherEffect effect,
  Widget child,
  Animation<double> animation,
) {
  switch (effect) {
    case FxSwitcherEffect.fade:
      return FadeTransition(opacity: animation, child: child);

    case FxSwitcherEffect.scaleFade:
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
          child: child,
        ),
      );

    case FxSwitcherEffect.slideUp:
      return FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.15),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      );

    case FxSwitcherEffect.slideHorizontal:
      return FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.15, 0),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      );

    case FxSwitcherEffect.rotationFade:
      return FadeTransition(
        opacity: animation,
        child: RotationTransition(
          turns: Tween<double>(begin: -0.03, end: 0).animate(animation),
          child: child,
        ),
      );

    case FxSwitcherEffect.riseBlur:
      return AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          final v = animation.value;
          // Leaving: a plain fade from wherever it is.
          final t = animation.status == AnimationStatus.reverse ? 1.0 : v;
          final sigma = 5 * (1 - t).clamp(0.0, 1.0);
          return Opacity(
            opacity: v.clamp(0.0, 1.0),
            child: ImageFiltered(
              enabled: sigma > 0.01,
              imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: Transform.translate(
                offset: Offset(0, 14 * (1 - t)),
                child: Transform.scale(scale: 0.93 + 0.07 * t, child: child),
              ),
            ),
          );
        },
      );
  }
}
