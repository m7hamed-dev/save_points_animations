import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// Builds the error state of an [FxSkeletonSwitcher].
typedef FxSkeletonErrorBuilder =
    Widget Function(BuildContext context, Object error);

/// Switches a list of rows between their content, shimmering skeletons while
/// [loading], and an error, without flicker or layout jumps.
///
/// - **No flash for a fast answer.** When [loading] turns on, the current
///   rows stay for [flickerGuard]. If loading ends within it, no skeleton is
///   ever shown and the rows refresh with a light 150 ms fade.
/// - **Skeletons.** After the guard, each row is replaced by
///   [skeletonBuilder]'s placeholder (build it with the same size as the
///   row, e.g. from `FxSkeleton` with `shimmerDuration` 1100 ms). Once shown,
///   skeletons stay at least [minVisible].
/// - **Reveal.** When loading ends, rows reveal one after another,
///   [stagger] apart: each goes from 6 px blur, 30 % opacity and 0.96 scale
///   to sharp, opaque and full size over [revealDuration], eased with
///   [FxCurves.glide], while its skeleton fades out underneath.
/// - **Error.** When loading ends with an [error], the skeletons (and their
///   shimmer) are replaced in the same frame by [errorBuilder].
///
/// Skeletons are excluded from the semantics tree; while they show, a single
/// live region reads [loadingLabel]. No ticker keeps running once the reveal
/// is done. Under reduced motion the skeletons do not shimmer and every row
/// is revealed together with a light 150 ms fade.
///
/// ```dart
/// FxSkeletonSwitcher(
///   loading: _loading,
///   error: _error,
///   itemCount: offers.length,
///   itemBuilder: (context, i) => OfferCard(offers[i]),
///   skeletonBuilder: (context, i) => const OfferSkeleton(),
///   errorBuilder: (context, error) => RetryBox(onRetry: _load),
/// );
/// ```
class FxSkeletonSwitcher extends StatefulWidget {
  /// Creates a skeleton/content/error switcher for [itemCount] rows.
  ///
  /// ```dart
  /// FxSkeletonSwitcher(
  ///   loading: loading,
  ///   itemCount: 3,
  ///   itemBuilder: buildRow,
  ///   skeletonBuilder: buildSkeleton,
  /// );
  /// ```
  const FxSkeletonSwitcher({
    super.key,
    required this.loading,
    required this.itemCount,
    required this.itemBuilder,
    required this.skeletonBuilder,
    this.error,
    this.errorBuilder,
    this.spacing = 12,
    this.flickerGuard = const Duration(milliseconds: 150),
    this.minVisible = const Duration(milliseconds: 300),
    this.revealDuration = const Duration(milliseconds: 450),
    this.stagger = const Duration(milliseconds: 75),
    this.loadingLabel,
    this.onRevealEnd,
  });

  /// Whether the data is loading. App-owned: flip it when the request starts
  /// and ends.
  final bool loading;

  /// The number of rows (and of skeletons while loading).
  final int itemCount;

  /// Builds row `index` of the content.
  final IndexedWidgetBuilder itemBuilder;

  /// Builds the placeholder of row `index`. Give it the row's size.
  final IndexedWidgetBuilder skeletonBuilder;

  /// The failure of the last load, shown when [loading] is `false`. `null`
  /// means success.
  final Object? error;

  /// Builds the error state. Without it an error shows nothing.
  final FxSkeletonErrorBuilder? errorBuilder;

  /// The gap between rows.
  final double spacing;

  /// How long a load may take before skeletons appear.
  final Duration flickerGuard;

  /// The least time skeletons stay once shown.
  final Duration minVisible;

  /// How long one row takes to reveal.
  final Duration revealDuration;

  /// The delay between the reveal starts of consecutive rows.
  final Duration stagger;

  /// What the loading live region says (e.g. "Loading offers").
  final String? loadingLabel;

  /// Called when the reveal animation has finished (not when data arrived).
  final VoidCallback? onRevealEnd;

  @override
  State<FxSkeletonSwitcher> createState() => _FxSkeletonSwitcherState();
}

enum _Phase { content, guarding, skeleton, revealing, fading, error }

class _FxSkeletonSwitcherState extends State<FxSkeletonSwitcher>
    with SingleTickerProviderStateMixin {
  static const _lightFade = Duration(milliseconds: 150);

  late final AnimationController _controller = AnimationController(vsync: this)
    ..addStatusListener(_onStatus);

  late final CurvedAnimation _fade = CurvedAnimation(
    parent: _controller,
    curve: FxCurves.smoothStep,
  );

  late _Phase _phase;
  Timer? _timer;
  Timer? _minTimer;
  bool _minElapsed = true;
  bool _revealPending = false;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    if (widget.loading) {
      _showSkeleton();
    } else {
      _phase = widget.error != null ? _Phase.error : _Phase.content;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = fxReduceMotion(context);
  }

  @override
  void didUpdateWidget(FxSkeletonSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading && !oldWidget.loading) {
      _startLoading();
    } else if (!widget.loading && oldWidget.loading) {
      _finishLoading();
    } else if (!widget.loading && widget.error != oldWidget.error) {
      _phase = widget.error != null ? _Phase.error : _Phase.content;
    }
  }

  void _startLoading() {
    _timer?.cancel();
    _revealPending = false;
    _controller.stop();
    if (widget.flickerGuard <= Duration.zero) {
      _showSkeleton();
      return;
    }
    // Keep what is on screen (content or error) during the guard.
    _phase = _Phase.guarding;
    _timer = Timer(widget.flickerGuard, () {
      if (!mounted || !widget.loading) return;
      setState(_showSkeleton);
    });
  }

  void _showSkeleton() {
    _phase = _Phase.skeleton;
    _minTimer?.cancel();
    _minElapsed = widget.minVisible <= Duration.zero;
    if (_minElapsed) return;
    _minTimer = Timer(widget.minVisible, () {
      _minElapsed = true;
      if (!mounted || !_revealPending) return;
      _revealPending = false;
      if (widget.loading || widget.error != null) return;
      setState(_reveal);
    });
  }

  void _finishLoading() {
    _timer?.cancel();
    _revealPending = false;
    if (widget.error != null) {
      // Replace the skeletons (and stop their shimmer) right away.
      _phase = _Phase.error;
      return;
    }
    switch (_phase) {
      case _Phase.guarding:
        // Fast answer: no skeleton, just a light fade of the new rows.
        _phase = _Phase.fading;
        _controller
          ..duration = _lightFade
          ..forward(from: 0);
      case _Phase.skeleton:
        if (_minElapsed) {
          _reveal();
        } else {
          // Keep the skeletons until they have been visible long enough.
          _revealPending = true;
        }
      case _Phase.content:
      case _Phase.revealing:
      case _Phase.fading:
      case _Phase.error:
        _phase = _Phase.content;
    }
  }

  Duration get _revealTotal {
    if (_reduced) return _lightFade;
    final n = widget.itemCount;
    return widget.revealDuration + widget.stagger * (n > 1 ? n - 1 : 0);
  }

  void _reveal() {
    _phase = _Phase.revealing;
    _controller
      ..duration = _revealTotal
      ..forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    final wasReveal = _phase == _Phase.revealing;
    if (_phase == _Phase.revealing || _phase == _Phase.fading) {
      setState(() => _phase = _Phase.content);
    }
    if (wasReveal) widget.onRevealEnd?.call();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _minTimer?.cancel();
    _fade.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (_phase) {
      case _Phase.error:
        final error = widget.error;
        final builder = widget.errorBuilder;
        if (error == null || builder == null) return const SizedBox.shrink();
        return builder(context, error);
      case _Phase.guarding:
        if (widget.error != null && widget.errorBuilder != null) {
          return widget.errorBuilder!(context, widget.error!);
        }
        return _rows((context, i) => widget.itemBuilder(context, i));
      case _Phase.content:
        return _rows((context, i) => widget.itemBuilder(context, i));
      case _Phase.fading:
        return FadeTransition(
          opacity: _fade,
          child: _rows((context, i) => widget.itemBuilder(context, i)),
        );
      case _Phase.skeleton:
        return Semantics(
          container: true,
          liveRegion: true,
          label: widget.loadingLabel,
          child: ExcludeSemantics(
            child: _rows((context, i) => widget.skeletonBuilder(context, i)),
          ),
        );
      case _Phase.revealing:
        return _rows(_revealRow);
    }
  }

  Widget _rows(IndexedWidgetBuilder row) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: widget.spacing,
      children: [for (var i = 0; i < widget.itemCount; i++) row(context, i)],
    );
  }

  /// Row [index]'s reveal progress (0 → 1, eased) at the controller's value.
  double _rowProgress(int index) {
    if (_reduced) return FxCurves.smoothStep.transform(_controller.value);
    final total = _revealTotal.inMicroseconds;
    if (total <= 0) return 1;
    final start = (widget.stagger * index).inMicroseconds / total;
    final end = start + widget.revealDuration.inMicroseconds / total;
    final t = ((_controller.value - start) / (end - start)).clamp(0.0, 1.0);
    return FxCurves.glide.transform(t);
  }

  Widget _revealRow(BuildContext context, int index) {
    final skeleton = ExcludeSemantics(
      child: widget.skeletonBuilder(context, index),
    );
    final content = widget.itemBuilder(context, index);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final e = _rowProgress(index);
        Widget shown;
        if (_reduced) {
          shown = Opacity(opacity: e, child: content);
        } else {
          shown = Transform.scale(scale: 0.96 + 0.04 * e, child: content);
          final sigma = 6 * (1 - e);
          if (sigma > 0.01) {
            shown = ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: shown,
            );
          }
          shown = Opacity(opacity: 0.3 + 0.7 * e, child: shown);
        }
        return Stack(
          children: [
            if (e < 1)
              Positioned.fill(
                child: Opacity(opacity: 1 - e, child: skeleton),
              ),
            shown,
          ],
        );
      },
    );
  }
}
