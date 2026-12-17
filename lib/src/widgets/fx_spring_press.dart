import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// One key pose of [FxSpringPress]'s release bounce.
///
/// ```dart
/// const FxPressKeyframe(0.30, scale: 1.085, offset: -7);
/// ```
@immutable
class FxPressKeyframe {
  /// A pose reached at [at] (0 → 1) of the release.
  const FxPressKeyframe(this.at, {required this.scale, this.offset = 0});

  /// When the pose is reached, as a fraction of the release duration.
  final double at;

  /// The scale at this pose (1 = natural size).
  final double scale;

  /// The vertical offset at this pose, in logical pixels (positive = down).
  final double offset;

  @override
  bool operator ==(Object other) =>
      other is FxPressKeyframe &&
      other.at == at &&
      other.scale == scale &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(at, scale, offset);
}

/// Wraps [child] in a springy press: it sinks and shrinks while held, then
/// bounces back past its size and settles when released.
///
/// * **Press** (pointer down, or Space / Enter key down): moves
///   [pressedOffset] px down and scales to [pressedScale] over
///   [pressDuration], then holds there as long as the finger stays down.
/// * **Release inside** (a confirmed tap, or key up): bounces through
///   [releaseKeyframes] over [releaseDuration] and calls [onPressed] — once
///   per confirmed tap.
/// * **Cancel** (the finger slides outside the child plus the touch slop, a
///   scroll takes over, or the system cancels the touch): eases back to rest
///   over [cancelDuration] with no bounce, and [onPressed] is not called.
///
/// A new press during the bounce starts from the current pose. Under
/// reduced motion the press and the return are instant, with no bounce;
/// [onPressed] is unaffected. Pass a `null` [onPressed] to disable it.
///
/// ```dart
/// FxSpringPress(
///   onPressed: () => setState(() => points += 5),
///   child: const GiftButton(),
/// );
/// ```
class FxSpringPress extends StatefulWidget {
  /// Creates a spring press around [child].
  const FxSpringPress({
    super.key,
    required this.child,
    this.onPressed,
    this.pressedOffset = 7,
    this.pressedScale = 0.90,
    this.pressDuration = const Duration(milliseconds: 120),
    this.releaseDuration = const Duration(milliseconds: 590),
    this.cancelDuration = const Duration(milliseconds: 200),
    this.releaseKeyframes = defaultReleaseKeyframes,
    this.semanticLabel,
  });

  /// The bounce after a confirmed release: 1.085 and 7 px up at 30 %,
  /// 0.974 at 55 %, 1.018 at 78 %, rest at 100 %.
  static const List<FxPressKeyframe> defaultReleaseKeyframes = [
    FxPressKeyframe(0.30, scale: 1.085, offset: -7),
    FxPressKeyframe(0.55, scale: 0.974),
    FxPressKeyframe(0.78, scale: 1.018),
    FxPressKeyframe(1.0, scale: 1.0),
  ];

  /// The pressed-on content.
  final Widget child;

  /// Called once per confirmed press (release inside, or key up).
  final VoidCallback? onPressed;

  /// How far the child sinks while held, in logical pixels.
  final double pressedOffset;

  /// The scale while held.
  final double pressedScale;

  /// How long sinking takes.
  final Duration pressDuration;

  /// How long the release bounce takes.
  final Duration releaseDuration;

  /// How long the return after a cancel takes.
  final Duration cancelDuration;

  /// Poses of the release bounce, in order of [FxPressKeyframe.at]. It starts
  /// from the pose the child is in when released and eases between poses.
  final List<FxPressKeyframe> releaseKeyframes;

  /// Screen-reader label.
  final String? semanticLabel;

  @override
  State<FxSpringPress> createState() => _FxSpringPressState();
}

enum _Phase { rest, press, release, cancel }

class _FxSpringPressState extends State<FxSpringPress>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller = AnimationController(vsync: this);

  _Phase _phase = _Phase.rest;
  double _fromScale = 1;
  double _fromOffset = 0;

  int? _pointer;
  bool _cancelled = false;
  LogicalKeyboardKey? _key;

  bool get _enabled => widget.onPressed != null;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The current (scale, offset) pose.
  (double, double) get _pose {
    final v = _controller.value;
    switch (_phase) {
      case _Phase.rest:
        return (1, 0);
      case _Phase.press:
        final t = reduceMotion ? 1.0 : FxCurves.glide.transform(v);
        return (
          lerpDouble(_fromScale, widget.pressedScale, t)!,
          lerpDouble(_fromOffset, widget.pressedOffset, t)!,
        );
      case _Phase.cancel:
        final t = FxCurves.smoothStep.transform(v);
        return (lerpDouble(_fromScale, 1, t)!, lerpDouble(_fromOffset, 0, t)!);
      case _Phase.release:
        var prevAt = 0.0;
        var prevScale = _fromScale;
        var prevOffset = _fromOffset;
        for (final k in widget.releaseKeyframes) {
          if (v <= k.at) {
            final span = k.at - prevAt;
            final local = span <= 0 ? 1.0 : (v - prevAt) / span;
            final t = FxCurves.smoothStep.transform(local.clamp(0.0, 1.0));
            return (
              lerpDouble(prevScale, k.scale, t)!,
              lerpDouble(prevOffset, k.offset, t)!,
            );
          }
          prevAt = k.at;
          prevScale = k.scale;
          prevOffset = k.offset;
        }
        return (prevScale, prevOffset);
    }
  }

  void _start(_Phase phase, Duration duration) {
    final (scale, offset) = _pose;
    _fromScale = scale;
    _fromOffset = offset;
    setState(() => _phase = phase);
    _controller.duration = duration;
    _controller.forward(from: 0);
  }

  void _toRest() {
    _controller.stop();
    setState(() => _phase = _Phase.rest);
  }

  void _press() {
    _cancelled = false;
    if (reduceMotion) {
      _controller
        ..stop()
        ..value = 1;
      setState(() => _phase = _Phase.press);
      return;
    }
    _start(_Phase.press, widget.pressDuration);
  }

  void _release() {
    if (reduceMotion) {
      _toRest();
    } else {
      _start(_Phase.release, widget.releaseDuration);
    }
    widget.onPressed?.call();
  }

  void _cancel() {
    _cancelled = true;
    if (_phase == _Phase.rest) return;
    if (reduceMotion) {
      _toRest();
    } else {
      _start(_Phase.cancel, widget.cancelDuration);
    }
  }

  // --- pointer ---------------------------------------------------------------

  // A gesture can outlive the widget (the hit test keeps the old targets),
  // so every handler checks [mounted].

  void _onPointerDown(PointerDownEvent event) {
    if (!mounted || !_enabled || _pointer != null) return;
    _pointer = event.pointer;
    _press();
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!mounted || event.pointer != _pointer || _cancelled) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final bounds = (Offset.zero & box.size).inflate(kTouchSlop);
    if (!bounds.contains(event.localPosition)) _cancel();
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer == _pointer) _pointer = null;
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (!mounted || event.pointer != _pointer) return;
    _pointer = null;
    _cancel();
  }

  // The tap recognizer has no slop of its own: moving out is judged by
  // _onPointerMove; it still loses to a scroll, which cancels the press.
  void _onTap() {
    if (!mounted || !_enabled) return;
    if (_cancelled) {
      _cancelled = false;
      return;
    }
    _release();
  }

  void _onTapCancel() {
    if (mounted && _phase == _Phase.press) _cancel();
  }

  // --- keyboard --------------------------------------------------------------

  static final Set<LogicalKeyboardKey> _activators = {
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (!_activators.contains(key)) return KeyEventResult.ignored;
    if (event is KeyDownEvent) {
      if (_key == null) {
        _key = key;
        _press();
      }
      return KeyEventResult.handled;
    }
    if (event is KeyRepeatEvent) return KeyEventResult.handled;
    if (event is KeyUpEvent && key == _key) {
      _key = null;
      _release();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: FxFocusableControl(
        enabled: enabled,
        onKeyEvent: _onKey,
        builder: (context, showFocus) => Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerCancel: _onPointerCancel,
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: <Type, GestureRecognizerFactory>{
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    () => TapGestureRecognizer(
                      debugOwner: this,
                      preAcceptSlopTolerance: null,
                      postAcceptSlopTolerance: null,
                    ),
                    (recognizer) => recognizer
                      ..onTap = enabled ? _onTap : null
                      ..onTapCancel = enabled ? _onTapCancel : null,
                  ),
            },
            child: AnimatedBuilder(
              animation: _controller,
              child: FxFocusRing(
                visible: showFocus,
                color: const Color(0xFF6A5AE0),
                borderRadius: BorderRadius.circular(12),
                child: widget.child,
              ),
              builder: (context, child) {
                final (scale, offset) = _pose;
                return Transform.translate(
                  offset: Offset(0, offset),
                  child: Transform.scale(scale: scale, child: child),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
