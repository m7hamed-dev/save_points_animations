import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// A target that leans toward the pointer while hovered (desktop/web) and
/// springs back to center when the pointer leaves — a "magnetic" button feel.
/// On touch it simply forwards taps. With an [onTap] it is also a keyboard-
/// focusable button (Enter / Space activate it; focus lifts it like a hover).
///
/// ```dart
/// FxMagneticButton(onTap: go, child: myButton);
/// ```
///
/// The pull can follow the pointer proportionally, within separate caps per
/// axis, from an attraction area larger than the button, and also follow a
/// finger. For example, 42% / 44% of the pointer's distance from the center,
/// capped at 62 / 52 px, from 60px around the button:
///
/// ```dart
/// FxMagneticButton(
///   onTap: save,
///   ratio: const Offset(0.42, 0.44),
///   maxOffset: const Size(62, 52),
///   attractionPadding: const EdgeInsets.all(60),
///   followDuration: const Duration(milliseconds: 160),
///   followCurve: FxCurves.glide,
///   returnDuration: const Duration(milliseconds: 520),
///   returnCurve: FxCurves.springBack,
///   followTouch: true,
///   child: saveButton,
/// );
/// ```
///
/// Moving the pointer never activates the button; only a tap does. Under
/// the OS "reduce motion" setting the button does not move.
class FxMagneticButton extends StatefulWidget {
  const FxMagneticButton({
    super.key,
    required this.child,
    this.onTap,
    this.strength = 18,
    this.scaleOnHover = 1.06,
    this.ratio,
    this.maxOffset,
    this.attractionPadding = EdgeInsets.zero,
    this.followDuration = const Duration(milliseconds: 90),
    this.followCurve = Curves.easeOut,
    this.returnDuration = const Duration(milliseconds: 420),
    this.returnCurve = Curves.elasticOut,
    this.followTouch = false,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Maximum pull, in logical pixels, toward the pointer.
  final double strength;
  final double scaleOnHover;

  /// When set, the pull is this share of the pointer's distance from the
  /// button's center, per axis (then capped by [maxOffset]). `null` (the
  /// default) scales the pull by how close the pointer is to the edge, up
  /// to [strength].
  ///
  /// ```dart
  /// FxMagneticButton(onTap: go, ratio: const Offset(0.42, 0.44), child: b);
  /// ```
  final Offset? ratio;

  /// The largest pull per axis, in logical pixels, when [ratio] is set.
  /// `null` uses [strength] on both axes.
  ///
  /// ```dart
  /// FxMagneticButton(
  ///   onTap: go,
  ///   ratio: const Offset(0.42, 0.44),
  ///   maxOffset: const Size(62, 52),
  ///   child: b,
  /// );
  /// ```
  final Size? maxOffset;

  /// Extra room around the button that also attracts the pointer. It is
  /// part of this widget's size (the button sits inside it), but only the
  /// button itself takes taps. Defaults to none.
  ///
  /// ```dart
  /// FxMagneticButton(
  ///   onTap: go,
  ///   attractionPadding: const EdgeInsets.all(60),
  ///   child: b,
  /// );
  /// ```
  final EdgeInsets attractionPadding;

  /// How long the button takes to catch up with the pointer; each pointer
  /// move restarts the catch-up from where the button is. Defaults to 90ms.
  ///
  /// ```dart
  /// FxMagneticButton(
  ///   onTap: go,
  ///   followDuration: const Duration(milliseconds: 160),
  ///   child: b,
  /// );
  /// ```
  final Duration followDuration;

  /// The easing of the catch-up. Defaults to [Curves.easeOut].
  ///
  /// ```dart
  /// FxMagneticButton(onTap: go, followCurve: FxCurves.glide, child: b);
  /// ```
  final Curve followCurve;

  /// How long the button takes to return to center once the pointer
  /// leaves. Defaults to 420ms.
  ///
  /// ```dart
  /// FxMagneticButton(
  ///   onTap: go,
  ///   returnDuration: const Duration(milliseconds: 520),
  ///   child: b,
  /// );
  /// ```
  final Duration returnDuration;

  /// The easing of the return. Defaults to [Curves.elasticOut].
  ///
  /// ```dart
  /// FxMagneticButton(onTap: go, returnCurve: FxCurves.springBack, child: b);
  /// ```
  final Curve returnCurve;

  /// Whether a finger touching the attraction area pulls the button too
  /// (it returns when the finger lifts). Defaults to `false`: touch only
  /// taps.
  ///
  /// ```dart
  /// FxMagneticButton(onTap: go, followTouch: true, child: b);
  /// ```
  final bool followTouch;

  @override
  State<FxMagneticButton> createState() => _FxMagneticButtonState();
}

class _FxMagneticButtonState extends State<FxMagneticButton>
    with FxMotionAware {
  // Drives the transform without rebuilding widget.child on every move.
  final ValueNotifier<_MagneticState> _state = ValueNotifier(
    const _MagneticState(offset: Offset.zero, hovering: false),
  );

  /// Whether any of the tuning parameters is in use; the default layout is
  /// kept exactly as it was otherwise.
  bool get _tuned =>
      widget.ratio != null ||
      widget.attractionPadding != EdgeInsets.zero ||
      widget.followTouch;

  void _onHover(PointerHoverEvent event) => _follow(event.localPosition);

  void _follow(Offset localPosition) {
    if (reduceMotion) return;
    // The laid-out size of the target (the hover position is local to it),
    // not the incoming constraints, which are only an upper bound.
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) return;
    final padding = widget.attractionPadding;
    final size = padding.deflateSize(box.size);
    if (size.isEmpty) return;
    final center = Offset(
      padding.left + size.width / 2,
      padding.top + size.height / 2,
    );
    final delta = localPosition - center;
    final ratio = widget.ratio;
    final Offset offset;
    if (ratio == null) {
      // Normalize by half-size so the pull saturates near the edges.
      final nx = (delta.dx / (size.width / 2)).clamp(-1.0, 1.0);
      final ny = (delta.dy / (size.height / 2)).clamp(-1.0, 1.0);
      offset = Offset(nx * widget.strength, ny * widget.strength);
    } else {
      final max = widget.maxOffset ?? Size.square(widget.strength);
      offset = Offset(
        (delta.dx * ratio.dx).clamp(-max.width, max.width),
        (delta.dy * ratio.dy).clamp(-max.height, max.height),
      );
    }
    _state.value = _MagneticState(offset: offset, hovering: true);
  }

  void _reset() {
    _state.value = const _MagneticState(offset: Offset.zero, hovering: false);
  }

  void _onPointerDown(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse) _follow(event.localPosition);
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.kind != PointerDeviceKind.mouse) _follow(event.localPosition);
  }

  void _onPointerEnd(PointerEvent event) {
    if (event.kind != PointerDeviceKind.mouse) _reset();
  }

  @override
  void onReduceMotionChanged(bool reduce) {
    if (reduce) _reset();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  Widget _moving(bool showFocus, {VoidCallback? onTapInside}) {
    return ValueListenableBuilder<_MagneticState>(
      valueListenable: _state,
      child: widget.child,
      builder: (context, state, child) {
        // Keyboard focus lifts the target like a hover (no pull),
        // instantly under reduced motion.
        final lifted = state.hovering || showFocus;
        Widget scaled = AnimatedScale(
          scale: lifted ? widget.scaleOnHover : 1,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 180),
          child: child,
        );
        if (onTapInside != null) {
          // Inside the moving transform, so a tap lands on the button where
          // it is drawn now — anywhere in its box.
          scaled = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTapInside,
            child: scaled,
          );
        }
        return TweenAnimationBuilder<Offset>(
          tween: Tween<Offset>(end: state.offset),
          duration: state.hovering
              ? widget.followDuration
              : widget.returnDuration,
          curve: state.hovering ? widget.followCurve : widget.returnCurve,
          builder: (context, offset, child) =>
              Transform.translate(offset: offset, child: child),
          child: scaled,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final interactive = onTap != null;
    final Widget region;
    if (!_tuned) {
      region = MouseRegion(
        onHover: _onHover,
        onExit: (_) => _reset(),
        // Without an onTap this is a purely decorative wrapper (the child may
        // be its own button), so it only becomes a focusable button with one.
        child: FxFocusableControl(
          enabled: interactive,
          onActivate: onTap,
          builder: (context, showFocus) =>
              GestureDetector(onTap: onTap, child: _moving(showFocus)),
        ),
      );
    } else {
      Widget area = MouseRegion(
        onHover: _onHover,
        onExit: (_) => _reset(),
        child: Padding(
          padding: widget.attractionPadding,
          child: FxFocusableControl(
            enabled: interactive,
            onActivate: onTap,
            builder: (context, showFocus) =>
                _moving(showFocus, onTapInside: onTap),
          ),
        ),
      );
      if (widget.followTouch) {
        area = Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerEnd,
          onPointerCancel: _onPointerEnd,
          child: area,
        );
      }
      region = area;
    }
    // Kept in the tree either way so toggling onTap doesn't remount the child.
    return Semantics(
      button: interactive ? true : null,
      enabled: interactive ? true : null,
      child: region,
    );
  }
}

class _MagneticState {
  const _MagneticState({required this.offset, required this.hovering});

  final Offset offset;
  final bool hovering;
}
