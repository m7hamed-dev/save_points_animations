import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// A count badge overlaid on [child] that **pops** whenever the count changes.
///
/// ```dart
/// FxBadge(count: unread, child: const Icon(Icons.notifications));
/// ```
///
/// The pop, the corner and the exit can be tuned. For example, a pop through
/// 0.35 → 1.38 → 0.89 → 1 over 435ms, pinned to the top-end corner (mirrored
/// under RTL), shrinking away over 200ms when the count clears:
///
/// ```dart
/// FxBadge(
///   count: unread,
///   popScale: TweenSequence([
///     TweenSequenceItem(tween: Tween(begin: 0.35, end: 1.38), weight: 40),
///     TweenSequenceItem(tween: Tween(begin: 1.38, end: 0.89), weight: 30),
///     TweenSequenceItem(tween: Tween(begin: 0.89, end: 1.0), weight: 30),
///   ]),
///   popDuration: const Duration(milliseconds: 435),
///   directionalAlignment: AlignmentDirectional.topEnd,
///   hideDuration: const Duration(milliseconds: 200),
///   child: bell,
/// );
/// ```
///
/// The number always changes in the first frame. Under the OS "reduce
/// motion" setting the badge changes and hides without popping.
class FxBadge extends StatefulWidget {
  const FxBadge({
    super.key,
    required this.child,
    required this.count,
    this.color = const Color(0xFFE53935),
    this.textColor = const Color(0xFFFFFFFF),
    this.alignment = Alignment.topRight,
    this.showZero = false,
    this.maxCount = 99,
    this.popScale,
    this.popDuration,
    this.directionalAlignment,
    this.hideDuration,
  });

  final Widget child;
  final int count;
  final Color color;
  final Color textColor;
  final Alignment alignment;
  final bool showZero;
  final int maxCount;

  /// The badge's scale over a pop, sampled from 0 to 1 (it must end at 1).
  /// `null` keeps the default swell-and-return pop.
  ///
  /// ```dart
  /// FxBadge(count: n, popScale: FxMotionSpecs.pulseScale, child: bell);
  /// ```
  final Animatable<double>? popScale;

  /// How long a pop lasts. `null` keeps the default of 360ms.
  ///
  /// ```dart
  /// FxBadge(
  ///   count: n,
  ///   popDuration: const Duration(milliseconds: 435),
  ///   child: bell,
  /// );
  /// ```
  final Duration? popDuration;

  /// A corner that follows the reading direction (e.g.
  /// [AlignmentDirectional.topEnd]). When set it is used instead of
  /// [alignment].
  ///
  /// ```dart
  /// FxBadge(
  ///   count: n,
  ///   directionalAlignment: AlignmentDirectional.topEnd,
  ///   child: bell,
  /// );
  /// ```
  final AlignmentDirectional? directionalAlignment;

  /// When set, a badge that is no longer shown (the count dropped to 0)
  /// shrinks and fades away over this long, still showing its last number.
  /// A new count during the exit pops straight from the start with the new
  /// number. `null` (the default) removes it at once.
  ///
  /// ```dart
  /// FxBadge(
  ///   count: n,
  ///   hideDuration: const Duration(milliseconds: 200),
  ///   child: bell,
  /// );
  /// ```
  final Duration? hideDuration;

  @override
  State<FxBadge> createState() => _FxBadgeState();
}

class _FxBadgeState extends State<FxBadge>
    with TickerProviderStateMixin, FxMotionAware {
  static const Duration _defaultPop = Duration(milliseconds: 360);

  late final AnimationController _controller;

  /// The exit of a badge that is no longer shown; null until first needed.
  AnimationController? _hide;

  /// The count to label a badge with while it exits.
  int _shownCount = 0;

  bool get _visible => widget.count > 0 || widget.showZero;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.popDuration ?? _defaultPop,
    );
    if (_visible) {
      _controller.value = 1;
      _shownCount = widget.count;
    }
  }

  @override
  void didUpdateWidget(covariant FxBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.popDuration ?? _defaultPop;
    final wasVisible = oldWidget.count > 0 || oldWidget.showZero;
    if (_visible) {
      _shownCount = widget.count;
      _hide?.value = 0;
      if (oldWidget.count != widget.count) {
        if (reduceMotion) {
          _controller.value = 1;
        } else {
          _controller.forward(from: 0);
        }
      }
    } else if (wasVisible && widget.hideDuration != null && !reduceMotion) {
      final hide = _hide ??= AnimationController(vsync: this)
        ..addStatusListener(_onHideStatus);
      hide
        ..duration = widget.hideDuration
        ..forward(from: 0);
    }
  }

  void _onHideStatus(AnimationStatus status) {
    // Drop the finished badge from the tree.
    if (status == AnimationStatus.completed && mounted) setState(() {});
  }

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    if (!reduceMotion) return;
    if (_visible) _controller.value = 1;
    // Stopping fires no status change, so this doesn't rebuild mid-build;
    // the build that follows drops the stopped exit.
    _hide?.stop();
  }

  @override
  void dispose() {
    _controller.dispose();
    _hide?.dispose();
    super.dispose();
  }

  double _popScale(double v) {
    final popScale = widget.popScale;
    if (popScale == null) return 1 + math.sin(v * math.pi) * 0.35;
    return popScale.transform(v);
  }

  /// Whether a hidden badge is still on its way out.
  bool get _exiting {
    final hide = _hide;
    return !_visible && hide != null && hide.isAnimating;
  }

  @override
  Widget build(BuildContext context) {
    final a =
        widget.directionalAlignment?.resolve(Directionality.maybeOf(context)) ??
        widget.alignment;
    // A zero component (e.g. topCenter) centers the badge on that axis.
    final centerX = a.x == 0;
    final centerY = a.y == 0;
    final exiting = _exiting;
    Widget badge = Semantics(
      label: '${widget.count} items',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) =>
            Transform.scale(scale: _popScale(_controller.value), child: child),
        child: _badge(exiting ? _shownCount : widget.count),
      ),
    );
    if (exiting) {
      final hide = _hide!;
      badge = ExcludeSemantics(
        child: AnimatedBuilder(
          animation: hide,
          builder: (context, child) => Opacity(
            opacity: 1 - hide.value,
            child: Transform.scale(scale: 1 - hide.value, child: child),
          ),
          child: badge,
        ),
      );
    }
    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          widget.child,
          if (_visible || exiting)
            Positioned(
              top: a.y < 0 ? -6 : (centerY ? 0 : null),
              bottom: a.y > 0 ? -6 : (centerY ? 0 : null),
              left: a.x < 0 ? -6 : (centerX ? 0 : null),
              right: a.x > 0 ? -6 : (centerX ? 0 : null),
              child: centerX || centerY ? Center(child: badge) : badge,
            ),
        ],
      ),
    );
  }

  Widget _badge(int count) {
    final label = count > widget.maxCount ? '${widget.maxCount}+' : '$count';
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: .circular(9),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: widget.textColor,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          height: 1,
        ),
      ),
    );
  }
}

/// Sugar for wrapping a widget in an [FxBadge].
extension FxBadgeExtension on Widget {
  /// Overlay a popping count [count] badge.
  Widget badge(
    int count, {
    Color color = const Color(0xFFE53935),
    Alignment alignment = Alignment.topRight,
    bool showZero = false,
  }) => FxBadge(
    count: count,
    color: color,
    alignment: alignment,
    showZero: showZero,
    child: this,
  );
}
