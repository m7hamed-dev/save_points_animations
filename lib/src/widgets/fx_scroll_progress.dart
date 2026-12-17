import 'package:flutter/widgets.dart';

/// A thin bar that fills to reflect how far a scroll view has been scrolled —
/// the "reading progress" indicator for articles and long pages.
///
/// Pass a [controller], or place it inside/near a [Scrollable] and it finds the
/// nearest one.
///
/// ```dart
/// FxScrollProgress(controller: _scrollController);
/// ```
class FxScrollProgress extends StatefulWidget {
  const FxScrollProgress({
    super.key,
    this.controller,
    this.height = 4,
    this.color = const Color(0xFF448AFF),
    this.backgroundColor = const Color(0x22448AFF),
    this.borderRadius = 0,
  });

  final ScrollController? controller;
  final double height;
  final Color color;
  final Color backgroundColor;
  final double borderRadius;

  @override
  State<FxScrollProgress> createState() => _FxScrollProgressState();
}

class _FxScrollProgressState extends State<FxScrollProgress> {
  /// The nearest enclosing [Scrollable]'s position (used without a controller).
  ScrollPosition? _ancestor;
  bool _retryScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ancestor = Scrollable.maybeOf(context)?.position;
  }

  /// The position being tracked right now. With a [FxScrollProgress.controller]
  /// it is resolved on every build, so a scroll view attached after the bar
  /// (e.g. a bar placed above its list) is still picked up.
  ScrollPosition? get _position {
    final controller = widget.controller;
    if (controller == null) return _ancestor;
    return controller.hasClients ? controller.positions.first : null;
  }

  double get _fraction {
    final pos = _position;
    if (pos == null || !pos.hasContentDimensions || !pos.hasPixels) return 0;
    final max = pos.maxScrollExtent;
    return max <= 0 ? 0.0 : (pos.pixels / max).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (controller != null && !controller.hasClients && !_retryScheduled) {
      // The scroll view may attach later this frame: re-read once it has, so
      // a non-zero initial offset shows without waiting for a scroll.
      _retryScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _retryScheduled = false;
        if (mounted && (widget.controller?.hasClients ?? false)) {
          setState(() {});
        }
      });
    }
    Widget buildBar() => ClipRRect(
      borderRadius: .circular(widget.borderRadius),
      child: SizedBox(
        height: widget.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: widget.backgroundColor),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: _fraction,
                // Align loosens the height; keep the fill as tall as the bar.
                heightFactor: 1,
                child: ColoredBox(color: widget.color),
              ),
            ),
          ],
        ),
      ),
    );
    // A controller notifies for whichever position is attached to it.
    final Listenable? listenable = controller ?? _ancestor;
    return RepaintBoundary(
      child: listenable == null
          ? buildBar()
          : AnimatedBuilder(
              animation: listenable,
              builder: (context, _) => buildBar(),
            ),
    );
  }
}
