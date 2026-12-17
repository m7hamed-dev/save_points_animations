import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// One layer of an [FxScrollParallaxHeader].
///
/// ```dart
/// const FxScrollLayer(ratio: 0.75, child: Sun());
/// ```
@immutable
class FxScrollLayer {
  /// Creates a layer compensated by [ratio] of the scroll offset.
  ///
  /// ```dart
  /// const FxScrollLayer(ratio: 0.52, fade: true, decorative: false,
  ///     child: Text('Offers'));
  /// ```
  const FxScrollLayer({
    required this.child,
    required this.ratio,
    this.fade = false,
    this.decorative = true,
  });

  /// The layer's content. It fills the header.
  final Widget child;

  /// How much of the scroll offset the layer is pushed back down by, inside
  /// the header: `0` moves with the header, `1` stays put on screen. A
  /// higher ratio moves slower and so reads as further away.
  final double ratio;

  /// Whether the layer fades out over the header's
  /// [FxScrollParallaxHeader.fadeUntil] (typically the title).
  final bool fade;

  /// Whether the layer is decoration only. Decorative layers are excluded
  /// from the semantics tree; keep text such as a title non-decorative so a
  /// screen reader reads it once.
  final bool decorative;
}

/// A multi-layer header that sits at the top of a scroll view and gives it
/// depth: as the list scrolls up by `s`, the header moves with it, and inside
/// it each layer is pushed back down by `ratio × min(s, clampAt)`.
///
/// The offset of every layer is a pure function of the scroll position (no
/// accumulated deltas), so scrolling back to `0` puts every layer back
/// exactly where it started. Over-scroll above the top counts as `0`. Past
/// [clampAt] the compensation stops growing and the header moves as one
/// piece. A [FxScrollLayer.fade] layer fades out over the first [fadeUntil]
/// pixels.
///
/// Place it as the first item of the scroll view it follows. With no
/// [controller] it follows the nearest enclosing [Scrollable].
///
/// Under reduced motion the list scrolls normally and the layers move with
/// the header as one piece, with no compensation and no fade.
///
/// ```dart
/// ListView(
///   controller: _scroll,
///   children: [
///     FxScrollParallaxHeader(
///       controller: _scroll,
///       layers: const [
///         FxScrollLayer(ratio: 0.75, child: Sun()),
///         FxScrollLayer(ratio: 0.43, child: FarHills()),
///         FxScrollLayer(ratio: 0.09, child: NearHills()),
///         FxScrollLayer(ratio: 0.52, fade: true, decorative: false,
///             child: Title()),
///       ],
///     ),
///     ...offers,
///   ],
/// );
/// ```
class FxScrollParallaxHeader extends StatefulWidget {
  /// Creates a scroll-compensated layered header.
  ///
  /// ```dart
  /// FxScrollParallaxHeader(layers: layers, height: 240);
  /// ```
  const FxScrollParallaxHeader({
    super.key,
    required this.layers,
    this.controller,
    this.height = 240,
    this.fadeUntil = 150,
    this.clampAt = 214,
    this.clipBehavior = Clip.hardEdge,
  });

  /// The layers, painted in order (the first is at the back).
  final List<FxScrollLayer> layers;

  /// The scroll view to follow. Defaults to the nearest [Scrollable].
  final ScrollController? controller;

  /// The header's height. It is fixed, so larger text wraps inside it.
  final double height;

  /// Scroll distance over which fading layers go from opaque to invisible.
  final double fadeUntil;

  /// Scroll distance after which the compensation stops growing.
  final double clampAt;

  /// How the layers are clipped to the header, so a compensated layer never
  /// paints over the list.
  final Clip clipBehavior;

  /// The on-screen offset of a layer within the header for a scroll [offset]:
  /// `ratio × clamp(offset, 0, clampAt)`.
  ///
  /// ```dart
  /// FxScrollParallaxHeader.layerShift(100, 0.75); // 75
  /// ```
  static double layerShift(
    double offset,
    double ratio, {
    double clampAt = 214,
  }) => ratio * offset.clamp(0.0, clampAt);

  /// The opacity of a fading layer for a scroll [offset]:
  /// `1 − clamp(offset / fadeUntil, 0, 1)`.
  ///
  /// ```dart
  /// FxScrollParallaxHeader.fadeOpacity(75); // 0.5
  /// ```
  static double fadeOpacity(double offset, {double fadeUntil = 150}) {
    if (fadeUntil <= 0) return offset > 0 ? 0 : 1;
    return 1 - (offset / fadeUntil).clamp(0.0, 1.0);
  }

  @override
  State<FxScrollParallaxHeader> createState() => _FxScrollParallaxHeaderState();
}

class _FxScrollParallaxHeaderState extends State<FxScrollParallaxHeader> {
  ScrollPosition? _ancestor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ancestor = Scrollable.maybeOf(context)?.position;
  }

  double get _offset {
    final controller = widget.controller;
    final ScrollPosition? pos;
    if (controller != null) {
      pos = controller.hasClients ? controller.positions.first : null;
    } else {
      pos = _ancestor;
    }
    if (pos == null || !pos.hasPixels) return 0;
    return pos.pixels;
  }

  @override
  Widget build(BuildContext context) {
    final reduce = fxReduceMotion(context);
    final Listenable? listenable = widget.controller ?? _ancestor;
    return SizedBox(
      height: widget.height,
      child: ClipRect(
        clipBehavior: widget.clipBehavior,
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (final layer in widget.layers)
              _layer(layer, listenable, reduce),
          ],
        ),
      ),
    );
  }

  Widget _layer(FxScrollLayer layer, Listenable? listenable, bool reduce) {
    Widget child = layer.decorative
        ? ExcludeSemantics(child: layer.child)
        : layer.child;
    if (reduce || listenable == null) return child;
    child = RepaintBoundary(child: child);
    return AnimatedBuilder(
      animation: listenable,
      child: child,
      builder: (context, child) {
        final s = _offset;
        final dy = FxScrollParallaxHeader.layerShift(
          s,
          layer.ratio,
          clampAt: widget.clampAt,
        );
        Widget result = Transform.translate(
          offset: Offset(0, dy),
          child: child,
        );
        if (layer.fade) {
          result = Opacity(
            opacity: FxScrollParallaxHeader.fadeOpacity(
              s,
              fadeUntil: widget.fadeUntil,
            ),
            child: result,
          );
        }
        return result;
      },
    );
  }
}
