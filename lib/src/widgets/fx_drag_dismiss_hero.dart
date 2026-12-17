import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// A detail view that opens from a source card and closes when dragged
/// down — like a photo viewer — flying back into that card.
///
/// Place it over the area it should fill (e.g. `Positioned.fill` in a
/// `Stack` above the list), and point [originKey] at the source card (or
/// give [originRect] in this widget's coordinates). [open] is app-owned.
///
/// * **Open:** the view grows from the card's rect to the whole area over
///   [openDuration].
/// * **Drag:** the view follows the finger with no easing — 19 % of the
///   horizontal and 78 % of the vertical movement — and shrinks as it is
///   pulled down, to [minScale] at half the area's height. Pulling up does
///   not shrink it.
/// * **Release:** past [dismissDistance] down, or past [flingDistance] at
///   more than [flingVelocity] px/s downward, it flies back into the card
///   over [dismissDuration] and [onDismissed] fires. Otherwise it springs
///   back to full over [returnDuration].
///
/// Touching it while it moves catches it where it is. When its content
/// scrolls, the drag starts only from the top (pulling down past it).
/// Escape and the system back button also dismiss it; setting [open] to
/// false (e.g. from a close button) flies it back too. Under reduced motion
/// opening and closing fade lightly and the return is instant; the
/// thresholds stay the same.
///
/// ```dart
/// Stack(children: [
///   GiftCard(key: _cardKey, onTap: () => setState(() => _open = true)),
///   Positioned.fill(
///     child: FxDragDismissHero(
///       open: _open,
///       originKey: _cardKey,
///       onDismissed: () => setState(() => _open = false),
///       child: const GiftDetails(),
///     ),
///   ),
/// ]);
/// ```
class FxDragDismissHero extends StatefulWidget {
  /// Creates a drag-to-dismiss detail view.
  const FxDragDismissHero({
    super.key,
    required this.open,
    required this.child,
    this.originKey,
    this.originRect,
    this.onDismissed,
    this.onAnimationEnd,
    this.dismissDistance = 70,
    this.flingDistance = 24,
    this.flingVelocity = 520,
    this.minScale = 0.75,
    this.openDuration = const Duration(milliseconds: 475),
    this.dismissDuration = const Duration(milliseconds: 370),
    this.returnDuration = const Duration(milliseconds: 460),
    this.originRadius = 20,
    this.barrierColor = const Color(0x8A000000),
  }) : assert(
         originKey != null || originRect != null,
         'Give originKey or originRect.',
       );

  /// Whether the view is open.
  final bool open;

  /// The detail content, laid out at the full size of the area.
  final Widget child;

  /// The source card; its current rect is measured when opening and closing.
  final GlobalKey? originKey;

  /// The source rect in this widget's coordinates, when there is no
  /// [originKey].
  final Rect? originRect;

  /// The user dismissed the view (drag, Escape or back). Set [open] to false.
  final VoidCallback? onDismissed;

  /// A move finished: `true` once fully open, `false` once back in the card.
  final ValueChanged<bool>? onAnimationEnd;

  /// A slow drag further down than this dismisses.
  final double dismissDistance;

  /// A fast drag further down than this dismisses...
  final double flingDistance;

  /// ...when faster than this, in logical pixels per second.
  final double flingVelocity;

  /// The smallest scale a downward drag shrinks the view to.
  final double minScale;

  /// How long opening takes.
  final Duration openDuration;

  /// How long flying back into the card takes.
  final Duration dismissDuration;

  /// How long springing back to full takes after a short drag.
  final Duration returnDuration;

  /// Corner radius at the card's rect; it eases to 0 at full size.
  final double originRadius;

  /// The dim behind the open view; it fades as the view shrinks.
  final Color barrierColor;

  @override
  State<FxDragDismissHero> createState() => _FxDragDismissHeroState();
}

class _FxDragDismissHeroState extends State<FxDragDismissHero>
    with TickerProviderStateMixin, FxMotionAware {
  late final AnimationController _move = AnimationController(vsync: this)
    ..addStatusListener(_onMoveStatus);

  // Light fade used under reduced motion; rests at 1.
  late final AnimationController _fade =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 150),
        value: 1,
      )..addStatusListener((status) {
        if (!reduceMotion) return;
        if (status == AnimationStatus.dismissed && !_target) {
          _hide();
          widget.onAnimationEnd?.call(false);
        } else if (status == AnimationStatus.completed && _target) {
          widget.onAnimationEnd?.call(true);
        }
      });

  final FocusNode _focus = FocusNode(debugLabel: 'FxDragDismissHero');

  Size _area = Size.zero;
  bool _visible = false;
  bool _target = false; // true = open/full, false = back in the card
  Rect? _from;
  Rect? _to;
  Rect? _originCache;
  Curve _curve = FxCurves.glide;

  bool _dragging = false;
  Rect _dragBase = Rect.zero;
  Offset _dragStart = Offset.zero;
  Offset _drag = Offset.zero;

  Rect get _full => Offset.zero & _area;

  @override
  void initState() {
    super.initState();
    if (widget.open) {
      _visible = true;
      _target = true;
      _from = _to = null;
    }
  }

  @override
  void didUpdateWidget(FxDragDismissHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open == widget.open) return;
    if (widget.open) {
      _show();
    } else if (_target) {
      _close();
    }
  }

  @override
  void dispose() {
    _move.dispose();
    _fade.dispose();
    _focus.dispose();
    super.dispose();
  }

  Rect _origin() {
    final box = context.findRenderObject() as RenderBox?;
    final source = widget.originKey?.currentContext?.findRenderObject();
    if (box != null &&
        box.attached &&
        box.hasSize &&
        source is RenderBox &&
        source.attached &&
        source.hasSize) {
      final topLeft = box.globalToLocal(source.localToGlobal(Offset.zero));
      return _originCache = topLeft & source.size;
    }
    return _originCache =
        widget.originRect ??
        Rect.fromCenter(
          center: _full.center,
          width: _area.width * 0.6,
          height: _area.height * 0.3,
        );
  }

  /// Where the view is drawn right now (in this widget's coordinates).
  Rect _visual() {
    if (_dragging) return _dragged(_dragBase, _drag);
    final from = _from;
    final to = _to;
    if (from == null || to == null) {
      return _target ? _full : (_originCache ?? _origin());
    }
    return Rect.lerp(from, to, _curve.transform(_move.value))!;
  }

  Rect _dragged(Rect base, Offset drag) {
    final pull = drag.dy <= 0 || _area.height <= 0
        ? 0.0
        : (drag.dy / (0.5 * _area.height)).clamp(0.0, 1.0);
    final scale = 1 - (1 - widget.minScale) * pull;
    return Rect.fromCenter(
      center: base.center + Offset(0.19 * drag.dx, 0.78 * drag.dy),
      width: base.width * scale,
      height: base.height * scale,
    );
  }

  void _animate(Rect to, Duration duration, Curve curve) {
    _from = _visual();
    _to = to;
    _curve = curve;
    _move
      ..duration = duration
      ..forward(from: 0);
  }

  void _show() {
    _target = true;
    _dragging = false;
    if (!_visible) {
      _visible = true;
      _from = null;
    }
    if (reduceMotion) {
      _move.stop();
      _from = _to = null;
      _fade.forward(from: _fade.value >= 1 ? 0 : _fade.value);
      setState(() {});
    } else {
      _fade.value = 1;
      if (_from == null && _to == null && _area != Size.zero) {
        _from = _origin();
        _to = _from;
      }
      setState(() => _animate(_full, widget.openDuration, FxCurves.glide));
    }
    _focus.requestFocus();
  }

  void _close() {
    _target = false;
    _dragging = false;
    if (reduceMotion) {
      _move.stop();
      _fade.reverse();
      setState(() {});
      return;
    }
    setState(() => _animate(_origin(), widget.dismissDuration, FxCurves.glide));
  }

  void _dismiss() {
    if (!_target) return;
    _close();
    widget.onDismissed?.call();
  }

  void _hide() {
    if (!mounted) return;
    setState(() {
      _visible = false;
      _from = _to = null;
    });
  }

  void _onMoveStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_target) {
      widget.onAnimationEnd?.call(true);
    } else {
      _hide();
      widget.onAnimationEnd?.call(false);
    }
  }

  // --- drag ------------------------------------------------------------------

  void _grab(Offset global) {
    _dragBase = _visual();
    _move.stop();
    _dragStart = global;
    _drag = Offset.zero;
    _dragging = true;
  }

  void _onPanDown(DragDownDetails details) {
    // Touching a moving view catches it where it is.
    if (_move.isAnimating) setState(() => _grab(details.globalPosition));
  }

  void _onPanStart(DragStartDetails details) {
    if (!_dragging) setState(() => _grab(details.globalPosition));
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (!_dragging) return;
    setState(() => _drag = details.globalPosition - _dragStart);
  }

  void _onPanEnd(DragEndDetails details) =>
      _settle(details.velocity.pixelsPerSecond.dy);

  void _onPanCancel() {
    if (_dragging) _settle(0);
  }

  void _settle(double velocityY) {
    if (!_dragging) return;
    final dy = _drag.dy;
    // A view caught while flying back into the card still goes there.
    final wasOpen = _target;
    final dismiss =
        !wasOpen ||
        dy > widget.dismissDistance ||
        (dy > widget.flingDistance && velocityY > widget.flingVelocity);
    final from = _dragged(_dragBase, _drag);
    _dragging = false;
    if (dismiss) {
      _target = false;
      if (reduceMotion) {
        _from = _to = from;
        _move.stop();
        _fade.reverse();
        setState(() {});
      } else {
        setState(() {
          _from = from;
          _to = from;
          _animate(_origin(), widget.dismissDuration, FxCurves.glide);
        });
      }
      if (wasOpen) widget.onDismissed?.call();
      return;
    }
    if (reduceMotion) {
      setState(() => _from = _to = null);
      return;
    }
    setState(() {
      _from = from;
      _to = from;
      _animate(_full, widget.returnDuration, FxCurves.springBack);
    });
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is OverscrollNotification &&
        n.overscroll < 0 &&
        n.dragDetails != null) {
      final global = n.dragDetails!.globalPosition;
      if (!_dragging) {
        setState(() => _grab(global));
      } else {
        setState(() => _drag = global - _dragStart);
      }
    } else if (n is ScrollUpdateNotification &&
        _dragging &&
        n.dragDetails != null) {
      setState(() => _drag = n.dragDetails!.globalPosition - _dragStart);
    } else if (n is ScrollEndNotification && _dragging) {
      _settle(n.dragDetails?.velocity.pixelsPerSecond.dy ?? 0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _area = constraints.biggest;
        if (!_visible) return const SizedBox.shrink();
        return PopScope(
          canPop: !_target,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _dismiss();
          },
          child: Focus(
            focusNode: _focus,
            onKeyEvent: (node, event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.escape &&
                  _target) {
                _dismiss();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: AnimatedBuilder(
              animation: Listenable.merge([_move, _fade]),
              builder: _buildFrame,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: SizedBox.fromSize(size: _area, child: widget.child),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFrame(BuildContext context, Widget? child) {
    final rect = _visual();
    final full = _full;
    final origin = _originCache ?? widget.originRect ?? rect;
    final span = (full.width - origin.width).abs();
    final presence = span < 1
        ? (_target ? 1.0 : 0.0)
        : ((rect.width - origin.width) / (full.width - origin.width)).clamp(
            0.0,
            1.0,
          );
    final scale = full.width <= 0 ? 1.0 : rect.width / full.width;
    final radius = lerpDouble(widget.originRadius, 0, presence)!;
    final barrier = widget.barrierColor;
    return Opacity(
      opacity: _fade.value,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              child: ColoredBox(
                color: barrier.withValues(alpha: barrier.a * presence),
              ),
            ),
          ),
          Positioned.fill(
            child: RawGestureDetector(
              behavior: HitTestBehavior.deferToChild,
              gestures: <Type, GestureRecognizerFactory>{
                PanGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                      () => PanGestureRecognizer(debugOwner: this),
                      (recognizer) => recognizer
                        ..dragStartBehavior = DragStartBehavior.down
                        // Report the real release speed even for a short
                        // flick: the fling rule here is our own.
                        ..minFlingDistance = 0
                        ..minFlingVelocity = 0
                        ..onDown = _onPanDown
                        ..onStart = _onPanStart
                        ..onUpdate = _onPanUpdate
                        ..onEnd = _onPanEnd
                        ..onCancel = _onPanCancel,
                    ),
              },
              child: ClipPath(
                clipper: _RRectClipper(rect, radius),
                child: Transform(
                  transform: Matrix4.identity()
                    ..translateByDouble(rect.left, rect.top, 0, 1)
                    ..scaleByDouble(scale, scale, 1, 1),
                  child: OverflowBox(
                    alignment: AlignmentDirectional.topStart,
                    minWidth: full.width,
                    maxWidth: full.width,
                    minHeight: full.height,
                    maxHeight: full.height,
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RRectClipper extends CustomClipper<Path> {
  _RRectClipper(this.rect, this.radius);

  final Rect rect;
  final double radius;

  @override
  Path getClip(Size size) =>
      Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

  @override
  bool shouldReclip(_RRectClipper oldClipper) =>
      oldClipper.rect != rect || oldClipper.radius != radius;
}
