import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// Animates every [FxLayoutMorphItem] below it from where it was drawn to
/// where the new layout puts it, each time [layoutKey] changes (FLIP).
///
/// Use it to switch the same items between two arrangements — a list and a
/// grid, say — while the eye keeps track of each one. Before the switch the
/// rect of every item is measured by its `id`; the new layout is built and
/// measured; then each item's box moves and resizes from the old rect to the
/// new one over [duration]. The item's content is laid out at the box's
/// current width in every frame, pinned to its top-start corner and clipped
/// to the box, so text and icons keep their natural size and never stretch.
///
/// Switching again mid-flight starts from the rect each item is drawn at
/// right now. Under reduced motion the layout changes at once and the
/// content fades in lightly instead.
///
/// ```dart
/// FxLayoutMorph(
///   layoutKey: _grid,
///   child: _grid
///       ? Wrap(children: [for (final c in coupons) _cell(c)])
///       : Column(children: [for (final c in coupons) _cell(c)]),
/// );
///
/// Widget _cell(Coupon c) => FxLayoutMorphItem(id: c.code, child: CouponCard(c));
/// ```
class FxLayoutMorph extends StatefulWidget {
  /// Creates a layout morph around [child].
  const FxLayoutMorph({
    super.key,
    required this.layoutKey,
    required this.child,
    this.duration = const Duration(milliseconds: 520),
    this.curve = FxCurves.glide,
  });

  /// Identifies the current arrangement. Change it (together with [child])
  /// to morph to a new layout.
  final Object layoutKey;

  /// The laid-out items. Wrap each one in an [FxLayoutMorphItem].
  final Widget child;

  /// How long one morph takes.
  final Duration duration;

  /// The easing of the morph.
  final Curve curve;

  @override
  State<FxLayoutMorph> createState() => _FxLayoutMorphState();
}

class _FxLayoutMorphState extends State<FxLayoutMorph>
    with TickerProviderStateMixin, FxMotionAware {
  late final FxFlipController _flip = FxFlipController(
    vsync: this,
    duration: widget.duration,
    curve: widget.curve,
  );

  // A light fade of the content, used instead of the move under reduced
  // motion. Rests at 1.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    value: 1,
  );
  late final Animation<double> _fadeCurve = _fade.drive(
    CurveTween(curve: FxCurves.smoothStep),
  );

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    _flip.enabled = !reduceMotion;
  }

  @override
  void didUpdateWidget(FxLayoutMorph oldWidget) {
    super.didUpdateWidget(oldWidget);
    _flip
      ..duration = widget.duration
      ..curve = widget.curve;
    if (oldWidget.layoutKey != widget.layoutKey) {
      _flip.capture();
      if (reduceMotion) _fade.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _FxFlipScope(
      controller: _flip,
      child: FadeTransition(
        opacity: _fadeCurve,
        child: FxFlipRoot(controller: _flip, child: widget.child),
      ),
    );
  }
}

/// One item of an [FxLayoutMorph], identified across layouts by [id].
///
/// Its box moves and resizes from its old rect to its new one; [child] is
/// laid out at the box's current size (at least as tall as the box, taller if
/// its content needs it), pinned to the top-start corner and clipped to the
/// box with [borderRadius].
///
/// ```dart
/// FxLayoutMorphItem(
///   id: coupon.code,
///   borderRadius: BorderRadius.circular(16),
///   child: CouponCard(coupon),
/// );
/// ```
class FxLayoutMorphItem extends StatelessWidget {
  /// Creates a morphing item.
  const FxLayoutMorphItem({
    super.key,
    required this.id,
    required this.child,
    this.borderRadius = BorderRadius.zero,
  });

  /// Identifies this item across layouts. Unique within its [FxLayoutMorph].
  final Object id;

  /// The item's box, usually a card.
  final Widget child;

  /// Corners of the clip applied while the box is moving.
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_FxFlipScope>();
    return FxFlipItem(
      id: id,
      controller: scope?.controller,
      borderRadius: borderRadius,
      child: child,
    );
  }
}

class _FxFlipScope extends InheritedWidget {
  const _FxFlipScope({required this.controller, required super.child});

  final FxFlipController controller;

  @override
  bool updateShouldNotify(_FxFlipScope oldWidget) =>
      oldWidget.controller != controller;
}

// ---------------------------------------------------------------------------
// FLIP engine (internal; shared with FxSmartList, not exported).
// ---------------------------------------------------------------------------

/// Drives FLIP moves for a set of [FxFlipItem]s under one [FxFlipRoot].
///
/// Call [capture] *before* a rebuild that changes the layout (while the old
/// layout is still in place): it records where every item is drawn right
/// now — including any move in progress — and restarts the move, so each
/// item travels from that rect to wherever the next layout puts it.
class FxFlipController {
  /// Creates a controller; dispose it with [dispose].
  FxFlipController({
    required TickerProvider vsync,
    required Duration duration,
    this.curve = FxCurves.glide,
  }) : _animation = AnimationController(
         vsync: vsync,
         duration: duration,
         value: 1,
       );

  final AnimationController _animation;

  /// The easing of every move.
  Curve curve;

  /// When false, [capture] records nothing and items jump to their new
  /// place (reduced motion).
  bool enabled = true;

  RenderBox? _root;
  final Set<RenderFxFlipItem> _items = <RenderFxFlipItem>{};
  Map<Object, Rect> _from = const <Object, Rect>{};
  int _generation = 0;

  /// The move's linear progress (0 → 1).
  Animation<double> get animation => _animation;

  /// Sets the length of the next moves.
  set duration(Duration value) => _animation.duration = value;

  /// The eased progress of the current move.
  double get progress => curve.transform(_animation.value);

  /// Whether a move is in progress.
  bool get isMoving => _animation.isAnimating;

  /// Records every item's current visual rect and starts a new move.
  void capture() {
    final root = _root;
    final from = <Object, Rect>{};
    if (enabled && root != null && root.attached) {
      for (final item in _items) {
        final rect = item.visualRectIn(root);
        if (rect != null) from[item.id] = rect;
      }
    }
    _from = from;
    _generation++;
    if (from.isNotEmpty) {
      _animation.forward(from: 0);
    } else {
      _animation
        ..stop()
        ..value = 1;
    }
    // Every item re-reads its start rect on its next layout.
    for (final item in _items) {
      item.markNeedsLayout();
    }
  }

  /// Releases the ticker.
  void dispose() => _animation.dispose();
}

/// Marks the coordinate space an [FxFlipController] measures items in.
class FxFlipRoot extends SingleChildRenderObjectWidget {
  /// Creates the root for [controller].
  const FxFlipRoot({super.key, required this.controller, super.child});

  /// The controller whose items live below this root.
  final FxFlipController controller;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFxFlipRoot(controller);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderFxFlipRoot).controller = controller;
  }
}

class _RenderFxFlipRoot extends RenderProxyBox {
  _RenderFxFlipRoot(this._controller);

  FxFlipController _controller;
  set controller(FxFlipController value) {
    if (identical(value, _controller)) return;
    if (identical(_controller._root, this)) _controller._root = null;
    _controller = value;
    if (attached) _controller._root = this;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller._root = this;
  }

  @override
  void detach() {
    if (identical(_controller._root, this)) _controller._root = null;
    super.detach();
  }
}

/// One item moved by an [FxFlipController], identified by [id].
class FxFlipItem extends SingleChildRenderObjectWidget {
  /// Creates an item. With a `null` [controller] it is a plain wrapper.
  const FxFlipItem({
    super.key,
    required this.id,
    required this.controller,
    this.borderRadius = BorderRadius.zero,
    super.child,
  });

  /// Identifies the item across rebuilds and layouts.
  final Object id;

  /// The controller that moves it.
  final FxFlipController? controller;

  /// Corners of the clip applied while the item is moving.
  final BorderRadius borderRadius;

  @override
  RenderFxFlipItem createRenderObject(BuildContext context) => RenderFxFlipItem(
    id: id,
    controller: controller,
    borderRadius: borderRadius,
  );

  @override
  void updateRenderObject(BuildContext context, RenderFxFlipItem renderObject) {
    renderObject
      ..id = id
      ..controller = controller
      ..borderRadius = borderRadius;
  }
}

/// Render object of an [FxFlipItem].
///
/// Its own size is always the slot the parent gives it; while moving, its
/// child is laid out at the interpolated size and painted at the
/// interpolated position, clipped to that box.
class RenderFxFlipItem extends RenderProxyBox {
  /// Creates the render object.
  RenderFxFlipItem({
    required this._id,
    required this._controller,
    required this._borderRadius,
  });

  Object _id;

  /// The item's identity.
  Object get id => _id;
  set id(Object value) {
    if (value == _id) return;
    _id = value;
    _seenGeneration = -1;
    markNeedsLayout();
  }

  FxFlipController? _controller;
  set controller(FxFlipController? value) {
    if (identical(value, _controller)) return;
    if (attached) _unhook();
    _controller = value;
    _seenGeneration = -1;
    if (attached) _hook();
    markNeedsLayout();
  }

  BorderRadius _borderRadius;
  set borderRadius(BorderRadius value) {
    if (value == _borderRadius) return;
    _borderRadius = value;
    markNeedsPaint();
  }

  int _seenGeneration = -1;
  Rect? _from;
  Size _boxSize = Size.zero;
  Offset _paintDelta = Offset.zero;

  void _hook() {
    final controller = _controller;
    if (controller == null) return;
    controller._items.add(this);
    controller._animation.addListener(_tick);
  }

  void _unhook() {
    final controller = _controller;
    if (controller == null) return;
    controller._items.remove(this);
    controller._animation.removeListener(_tick);
  }

  void _tick() {
    if (_from != null) markNeedsLayout();
  }

  bool get _moving {
    final controller = _controller;
    return _from != null &&
        controller != null &&
        controller._animation.value < 1;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _hook();
  }

  @override
  void detach() {
    _unhook();
    super.detach();
  }

  /// The rect this item is drawn at right now, in [root]'s coordinates, or
  /// null when it is not laid out below [root].
  Rect? visualRectIn(RenderBox root) {
    if (!attached || !hasSize || !_isBelow(root)) return null;
    final slot = MatrixUtils.transformRect(
      getTransformTo(root),
      Offset.zero & size,
    );
    if (!_moving) return slot;
    final t = _controller!.progress;
    final topLeft = Offset.lerp(_from!.topLeft, slot.topLeft, t)!;
    return topLeft & _boxSize;
  }

  bool _isBelow(RenderObject root) {
    RenderObject? node = parent;
    while (node != null) {
      if (identical(node, root)) return true;
      node = node.parent;
    }
    return false;
  }

  @override
  void performLayout() {
    final controller = _controller;
    if (controller != null && controller._generation != _seenGeneration) {
      _seenGeneration = controller._generation;
      _from = controller._from[_id];
    }
    if (controller == null || controller._animation.value >= 1) _from = null;

    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      _boxSize = size;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(child.size);
    _boxSize = size;
    final from = _from;
    if (from == null || !_moving) return;

    final t = controller!.progress;
    final w = math.max(0.0, lerpDouble(from.width, size.width, t)!);
    final h = math.max(0.0, lerpDouble(from.height, size.height, t)!);
    _boxSize = Size(w, h);
    if ((w - size.width).abs() < 0.01 && (h - size.height).abs() < 0.01) {
      return;
    }
    child.layout(
      BoxConstraints(
        minWidth: w,
        maxWidth: w,
        minHeight: h,
        maxHeight: constraints.hasBoundedHeight
            ? math.max(h, constraints.maxHeight)
            : double.infinity,
      ),
      parentUsesSize: true,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final root = _controller?._root;
    if (!_moving || root == null || !_isBelow(root)) {
      _paintDelta = Offset.zero;
      context.paintChild(child, offset);
      return;
    }
    final slot = MatrixUtils.transformPoint(getTransformTo(root), Offset.zero);
    final t = _controller!.progress;
    final at = Offset.lerp(_from!.topLeft, slot, t)!;
    _paintDelta = at - slot;
    final box = Offset.zero & _boxSize;
    final needsClip =
        child.size.width > _boxSize.width + 0.01 ||
        child.size.height > _boxSize.height + 0.01 ||
        _borderRadius != BorderRadius.zero;
    final origin = offset + _paintDelta;
    if (!needsClip) {
      context.paintChild(child, origin);
      return;
    }
    context.pushClipRRect(
      needsCompositing,
      origin,
      box,
      _borderRadius.toRRect(box),
      (context, offset) => context.paintChild(child, offset),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(_paintDelta.dx, _paintDelta.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    if (_paintDelta == Offset.zero && !_moving) {
      return child.hitTest(result, position: position);
    }
    return result.addWithPaintOffset(
      offset: _paintDelta,
      position: position,
      hitTest: (result, transformed) {
        if (!(Offset.zero & _boxSize).contains(transformed)) return false;
        return child.hitTest(result, position: transformed);
      },
    );
  }
}
