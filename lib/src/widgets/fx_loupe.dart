import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// An optical loupe over [child]: a round lens that shows the real content
/// under its centre magnified, with a glowing rim and a soft shadow.
///
/// The lens samples what is actually painted beneath it (a [RawMagnifier]),
/// so the content keeps its layout, size and interactivity outside the lens.
/// Drag the lens to move it and its sampling point together. The lens sits on
/// one of [targets] — widgets inside [child] identified by their keys — and
/// glides to the centre of [selected] over [moveDuration] whenever the app
/// changes it, starting from wherever the lens is. Dragging the lens over
/// another target reports it through [onTargetChanged]. After a size change
/// (e.g. a rotation or a narrower window) the lens re-centres on [selected].
/// The lens's centre is kept inside [child].
///
/// The lens is decorative and hidden from screen readers; [child] reads as
/// usual. Under reduced motion it jumps straight to a new target.
///
/// ```dart
/// FxLoupe(
///   targets: codeKeys,
///   selected: selected,
///   onTargetChanged: (i) => setState(() => selected = i),
///   child: CouponTable(codeKeys: codeKeys),
/// );
/// ```
class FxLoupe extends StatefulWidget {
  /// Creates a loupe over [child].
  ///
  /// ```dart
  /// FxLoupe(targets: keys, selected: 1, child: table);
  /// ```
  const FxLoupe({
    super.key,
    required this.child,
    required this.targets,
    this.selected = 0,
    this.onTargetChanged,
    this.diameter = 121,
    this.magnification = 1.78,
    this.moveDuration = const Duration(milliseconds: 370),
    this.rimColor = const Color(0xFF448AFF),
  }) : assert(magnification > 0, 'magnification must be positive');

  /// The content the lens magnifies.
  ///
  /// ```dart
  /// FxLoupe(targets: keys, child: const CouponTable());
  /// ```
  final Widget child;

  /// Keys of the widgets inside [child] that the lens can sit on, in order.
  ///
  /// ```dart
  /// final keys = List.generate(5, (_) => GlobalKey());
  /// FxLoupe(targets: keys, child: table);
  /// ```
  final List<GlobalKey> targets;

  /// Index into [targets] the lens sits on. Changing it moves the lens.
  ///
  /// ```dart
  /// FxLoupe(selected: 1, targets: keys, child: table);
  /// ```
  final int selected;

  /// Called when a drag brings the lens's centre onto another target.
  ///
  /// ```dart
  /// FxLoupe(onTargetChanged: (i) => setState(() => selected = i), targets: keys, child: t);
  /// ```
  final ValueChanged<int>? onTargetChanged;

  /// The lens's diameter. It grows when needed so that a (text-scaled)
  /// target still fits inside it magnified.
  ///
  /// ```dart
  /// FxLoupe(diameter: 140, targets: keys, child: table);
  /// ```
  final double diameter;

  /// How much the lens magnifies.
  ///
  /// ```dart
  /// FxLoupe(magnification: 2, targets: keys, child: table);
  /// ```
  final double magnification;

  /// How long the lens takes to glide to a newly [selected] target.
  ///
  /// ```dart
  /// FxLoupe(moveDuration: const Duration(milliseconds: 250), targets: keys, child: t);
  /// ```
  final Duration moveDuration;

  /// Colour of the lens's glowing rim.
  ///
  /// ```dart
  /// FxLoupe(rimColor: const Color(0xFFFFC542), targets: keys, child: table);
  /// ```
  final Color rimColor;

  @override
  State<FxLoupe> createState() => _FxLoupeState();
}

class _FxLoupeState extends State<FxLoupe>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: widget.moveDuration,
  )..addListener(_onMove);

  /// The lens centre in this widget's coordinates; null until laid out.
  final ValueNotifier<Offset?> _center = ValueNotifier(null);
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  Size? _size;
  BoxConstraints? _constraints;
  double _targetHeight = 0;
  int _reported = -1;

  @override
  void initState() {
    super.initState();
    _reported = widget.selected;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // First layout, and text-scale / direction changes: re-centre.
    _afterLayout(animate: false);
  }

  @override
  void didUpdateWidget(covariant FxLoupe oldWidget) {
    super.didUpdateWidget(oldWidget);
    _move.duration = widget.moveDuration;
    if (widget.selected != oldWidget.selected) {
      // A target the lens was dragged onto is already under it; any other
      // is the app's choice: glide there (the rows were laid out last frame).
      final dragged = widget.selected == _reported;
      _reported = widget.selected;
      if (!dragged) _goToSelected(animate: true, rebuild: false);
    }
  }

  @override
  void dispose() {
    _move.dispose();
    _center.dispose();
    super.dispose();
  }

  void _afterLayout({required bool animate}) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _goToSelected(animate: animate);
    });
  }

  RenderBox? get _box {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  Rect? _targetRect(int index) {
    if (index < 0 || index >= widget.targets.length) return null;
    final box = _box;
    final target = widget.targets[index].currentContext?.findRenderObject();
    if (box == null || target is! RenderBox || !target.hasSize) return null;
    final origin = target.localToGlobal(Offset.zero, ancestor: box);
    return origin & target.size;
  }

  Offset _clamp(Offset p) {
    final size = _size ?? _box?.size;
    if (size == null) return p;
    return Offset(p.dx.clamp(0.0, size.width), p.dy.clamp(0.0, size.height));
  }

  void _goToSelected({required bool animate, bool rebuild = true}) {
    final rect = _targetRect(widget.selected);
    if (rect == null) return;
    final height = rect.height;
    if (height != _targetHeight) {
      if (rebuild) {
        setState(() => _targetHeight = height);
      } else {
        _targetHeight = height; // a build follows anyway
      }
    }
    final target = _clamp(rect.center);
    final current = _center.value;
    if (!animate || current == null || reduceMotion) {
      _move.stop();
      _center.value = target;
      return;
    }
    _from = current;
    _to = target;
    _move.forward(from: 0);
  }

  void _onMove() {
    _center.value = Offset.lerp(
      _from,
      _to,
      FxCurves.glide.transform(_move.value),
    );
  }

  void _onDragStart(DragStartDetails details) => _move.stop();

  void _onDragUpdate(DragUpdateDetails details) {
    final current = _center.value;
    if (current == null) return;
    final next = _clamp(current + details.delta);
    _center.value = next;
    for (var i = 0; i < widget.targets.length; i++) {
      final rect = _targetRect(i);
      if (rect != null && rect.contains(next) && i != _reported) {
        _reported = i;
        widget.onTargetChanged?.call(i);
        break;
      }
    }
  }

  double get _diameter =>
      math.max(widget.diameter, 1.4 * _targetHeight * widget.magnification);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // After a width change the targets moved: re-centre on [selected].
        if (_constraints != null && constraints != _constraints) {
          _afterLayout(animate: false);
        }
        _constraints = constraints;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            _SizeProbe(onSize: (size) => _size = size, child: widget.child),
            ValueListenableBuilder<Offset?>(
              valueListenable: _center,
              builder: (context, center, _) {
                if (center == null) return const SizedBox.shrink();
                final d = _diameter;
                return Positioned(
                  left: center.dx - d / 2,
                  top: center.dy - d / 2,
                  width: d,
                  height: d,
                  child: _lens(d),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _lens(double d) {
    // Translucent: a tap on the lens still reaches the row underneath, while
    // a drag that starts on it moves the lens.
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: _onDragStart,
      onPanUpdate: _onDragUpdate,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: RawMagnifier(
            size: Size.square(d),
            magnificationScale: widget.magnification,
            clipBehavior: Clip.antiAlias,
            decoration: MagnifierDecoration(
              shape: CircleBorder(
                side: BorderSide(color: widget.rimColor, width: 2.5),
              ),
              shadows: [
                BoxShadow(
                  color: widget.rimColor.withValues(alpha: 0.45),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
                const BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reports its child's laid-out size (used to keep the lens inside it).
class _SizeProbe extends SingleChildRenderObjectWidget {
  const _SizeProbe({required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  _RenderSizeProbe createRenderObject(BuildContext context) =>
      _RenderSizeProbe(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderSizeProbe renderObject) {
    renderObject.onSize = onSize;
  }
}

class _RenderSizeProbe extends RenderProxyBox {
  _RenderSizeProbe(this.onSize);

  ValueChanged<Size> onSize;

  @override
  void performLayout() {
    super.performLayout();
    onSize(size);
  }
}
