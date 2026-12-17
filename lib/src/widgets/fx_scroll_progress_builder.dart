import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Signature for [FxScrollProgressBuilder.builder]: [progress] is how far the
/// scroll view has been scrolled, from `0` (top) to `1` (bottom).
typedef FxScrollProgressWidgetBuilder =
    Widget Function(BuildContext context, double progress);

/// Rebuilds [builder] with the scroll progress of [controller], for scroll
/// linked decorations (a reading-progress header, a rotating ornament, a
/// "45%" label).
///
/// The progress is `offset / maxScrollExtent`, clamped to `0..1`. It is `0`
/// when the content fits the viewport (`maxScrollExtent <= 0`) and while no
/// scroll view is attached, so it never divides by zero. It is a pure
/// function of the position: scrolling back to an offset gives back the same
/// value, and no curve or timer is involved.
///
/// The value is recomputed on every scroll, when the window resizes, and
/// whenever this widget rebuilds, so a change in `maxScrollExtent` (a
/// narrower screen, more content) is picked up on the next frame.
///
/// For a plain bar, `FxScrollProgress` is simpler.
///
/// ```dart
/// FxScrollProgressBuilder(
///   controller: _scroll,
///   builder: (context, p) => Text('${(p * 100).round()}%'),
/// );
/// ```
class FxScrollProgressBuilder extends StatefulWidget {
  /// Creates a builder driven by [controller]'s scroll progress.
  ///
  /// ```dart
  /// FxScrollProgressBuilder(
  ///   controller: _scroll,
  ///   builder: (context, p) => Opacity(opacity: p, child: const Text('Done')),
  /// );
  /// ```
  const FxScrollProgressBuilder({
    super.key,
    required this.controller,
    required this.builder,
  });

  /// The scroll view to follow. Its first attached position is read.
  final ScrollController controller;

  /// Builds the decoration for the current progress (`0..1`).
  final FxScrollProgressWidgetBuilder builder;

  /// The progress of [position]: `pixels / maxScrollExtent` clamped to
  /// `0..1`, or `0` when there is nothing to scroll or no metrics yet.
  ///
  /// ```dart
  /// final p = FxScrollProgressBuilder.progressOf(controller.position);
  /// ```
  static double progressOf(ScrollPosition? position) {
    if (position == null ||
        !position.hasContentDimensions ||
        !position.hasPixels) {
      return 0;
    }
    final max = position.maxScrollExtent - position.minScrollExtent;
    if (max <= 0) return 0;
    final p = (position.pixels - position.minScrollExtent) / max;
    if (p.isNaN) return 0;
    return p.clamp(0.0, 1.0);
  }

  @override
  State<FxScrollProgressBuilder> createState() =>
      _FxScrollProgressBuilderState();
}

class _FxScrollProgressBuilderState extends State<FxScrollProgressBuilder> {
  double _progress = 0;
  bool _checkScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_recompute);
    _progress = _read();
  }

  @override
  void didUpdateWidget(FxScrollProgressBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_recompute);
      widget.controller.addListener(_recompute);
      _progress = _read();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_recompute);
    super.dispose();
  }

  double _read() {
    final c = widget.controller;
    return FxScrollProgressBuilder.progressOf(
      c.hasClients ? c.positions.first : null,
    );
  }

  void _recompute() {
    if (!mounted) return;
    final next = _read();
    if (next != _progress) setState(() => _progress = next);
  }

  /// Re-reads the metrics after this frame's layout: the scroll view may
  /// attach, or its extent change (a resize), after this widget built.
  void _scheduleCheck() {
    if (_checkScheduled) return;
    _checkScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      _recompute();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Depend on the window size so a resize (which changes maxScrollExtent
    // without scrolling) rebuilds us and triggers a post-layout re-read.
    MediaQuery.maybeSizeOf(context);
    _scheduleCheck();
    return widget.builder(context, _progress);
  }
}
