import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/builders/fx_builder.dart';
import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/extensions/fx_widget_extensions.dart';
import 'package:save_points_animations/src/extensions/num_duration_extensions.dart';

/// Ready-made, professionally tuned animations composed from the core effects.
///
/// Each preset's duration (and curve, where it sets one) applies to every
/// effect in it, and carries on to effects chained after it.
///
/// ```dart
/// icon.success();
/// field.error();
/// spinner.loading();
/// ```
extension FxPresets on Widget {
  /// Confident elastic pop — good for confirmations.
  FxBuilder success() => animate(
    duration: 500.ms,
  ).fade().scale(begin: 0.5).curve(FxCurves.elastic);

  /// Sharp horizontal shake — good for invalid input.
  FxBuilder error() => animate().shake(amplitude: 12).duration(500.ms);

  /// Amber-ish pulse to draw the eye.
  FxBuilder warning() => animate().pulse(amount: 0.15).duration(500.ms);

  /// Continuous spinner (loops).
  FxBuilder loading() =>
      animate().rotate(0, 360).curve(Curves.linear).duration(900.ms).looping();

  /// Fade + rise + subtle scale — a polished hero entrance.
  FxBuilder heroEntry() => animate(
    duration: 650.ms,
    curve: FxCurves.snappy,
  ).fade().moveY(40).scale(begin: 0.85);

  /// Fade + shrink exit.
  FxBuilder heroExit() =>
      animate(duration: 400.ms).fadeOut().scale(begin: 1, end: 0.9);

  /// Dialog appearance: quick scale-in from 0.85.
  FxBuilder dialog() => animate(
    duration: 300.ms,
    curve: FxCurves.snappy,
  ).fade().scale(begin: 0.85);

  /// Tooltip appearance: fade + tiny rise.
  FxBuilder tooltip() => animate(duration: 180.ms).fade().moveY(6);

  /// Toast appearance: rise from the bottom.
  FxBuilder toast() =>
      animate(duration: 350.ms, curve: FxCurves.snappy).fade().slideY(0.4);

  /// Snackbar appearance (alias of [toast]).
  FxBuilder snackbar() => toast();

  /// Card entrance: fade + rise + subtle scale.
  FxBuilder cardEntry() => animate(
    duration: 500.ms,
    curve: FxCurves.soft,
  ).fade().moveY(24).scale(begin: 0.96);

  /// List item entrance: fade + slide from the side.
  FxBuilder listItem() =>
      animate(duration: 400.ms, curve: FxCurves.soft).fade().slideX(0.12);

  /// Page-transition style entrance: fade + horizontal slide.
  FxBuilder pageTransition() =>
      animate(duration: 400.ms, curve: FxCurves.snappy).fade().slideX(0.1);

  /// Modal appearance: fade + rise.
  FxBuilder modal() =>
      animate(duration: 350.ms, curve: FxCurves.snappy).fade().slideY(0.15);

  /// Popup appearance: elastic scale-in.
  FxBuilder popup() => animate(
    duration: 450.ms,
  ).fade().scale(begin: 0.7).curve(FxCurves.elastic);

  /// Empty-state illustration: gentle fade + scale.
  FxBuilder emptyState() =>
      animate(duration: 600.ms, curve: FxCurves.soft).fade().scale(begin: 0.9);

  /// Onboarding entrance: fade + rise.
  FxBuilder onboarding() =>
      animate(duration: 600.ms, curve: FxCurves.snappy).fade().moveY(30);

  /// FAB entrance: elastic scale from zero.
  FxBuilder fab() => animate().scale().curve(FxCurves.elastic).duration(500.ms);

  /// Notification banner: drop in from the top.
  FxBuilder notification() =>
      animate(duration: 400.ms, curve: FxCurves.snappy).fade().slideY(-0.5);
}
