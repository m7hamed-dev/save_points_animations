import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// Press and hold to confirm — a ring fills while held and fires [onConfirmed]
/// when complete; releasing early rewinds it. Good for destructive actions.
///
/// From the keyboard, focus it and hold Enter / Space. A screen reader's
/// activate action confirms directly (it cannot express a hold).
///
/// Only a hold that lasts the full [holdDuration] confirms. Lifting early,
/// a pointer cancel, losing focus or the app leaving the foreground rewinds
/// the ring without confirming. The hold time stays the same under reduced
/// motion.
///
/// ```dart
/// FxHoldButton(onConfirmed: delete, child: const Icon(Icons.delete));
/// ```
class FxHoldButton extends StatefulWidget {
  const FxHoldButton({
    super.key,
    required this.child,
    required this.onConfirmed,
    this.holdDuration = const Duration(milliseconds: 1200),
    this.size = 64,
    this.color = const Color(0xFF448AFF),
    this.backgroundColor = const Color(0x22448AFF),
    this.strokeWidth = 4,
    this.pressedScale = 1.0,
    this.releaseDuration,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback onConfirmed;
  final Duration holdDuration;
  final double size;
  final Color color;
  final Color backgroundColor;
  final double strokeWidth;

  /// The scale [child] shrinks to (over 120ms) while the button is held,
  /// such as 0.92. The default, 1.0, keeps it still. Ignored under reduced
  /// motion.
  ///
  /// ```dart
  /// FxHoldButton(pressedScale: 0.92, onConfirmed: claim, child: label);
  /// ```
  final double pressedScale;

  /// How long the ring takes to empty from wherever it is when the hold ends
  /// early. Null (the default) rewinds at the fill speed.
  ///
  /// ```dart
  /// FxHoldButton(
  ///   releaseDuration: const Duration(milliseconds: 210),
  ///   onConfirmed: claim,
  ///   child: label,
  /// );
  /// ```
  final Duration? releaseDuration;

  /// When false the button ignores presses, keys and screen-reader taps,
  /// for example after a one-time reward was claimed. Defaults to true.
  ///
  /// ```dart
  /// FxHoldButton(enabled: !claimed, onConfirmed: claim, child: label);
  /// ```
  final bool enabled;

  @override
  State<FxHoldButton> createState() => _FxHoldButtonState();
}

class _FxHoldButtonState extends State<FxHoldButton>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;

  /// 0 at rest, 1 while pressed: shrinks [FxHoldButton.child].
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: widget.holdDuration,
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _release();
        HapticFeedback.mediumImpact();
        widget.onConfirmed();
        _controller.reset();
      }
    });
  }

  @override
  void didUpdateWidget(covariant FxHoldButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.holdDuration != oldWidget.holdDuration) {
      _controller.duration = widget.holdDuration;
      // Re-issue an in-flight fill/rewind so it continues at the new speed.
      if (_controller.status == AnimationStatus.forward) {
        _controller.forward();
      } else if (_controller.status == AnimationStatus.reverse) {
        _controller.reverse();
      }
    }
  }

  void _start() {
    if (!widget.enabled) return;
    if (widget.pressedScale != 1 && !fxReduceMotion(context)) {
      _press.forward();
    }
    _controller.forward();
  }

  void _release() {
    if (_press.value > 0) _press.reverse();
  }

  void _cancel() {
    _release();
    if (_controller.isCompleted) return;
    final release = widget.releaseDuration;
    if (release == null) {
      _controller.reverse();
    } else if (_controller.value > 0) {
      _controller.animateBack(0, duration: release);
    } else {
      // Released before the fill's first frame: just stop it.
      _controller.stop();
    }
  }

  // Leaving the foreground mid-hold (a call, the app switcher) never
  // delivers the pointer-up: rewind instead of confirming later.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _cancel();
  }

  // Assistive technologies can't express "press and hold", and activating a
  // focused element with one is already a deliberate action, so the semantic
  // tap confirms directly.
  void _confirmNow() {
    if (!widget.enabled) return;
    _controller.stop();
    HapticFeedback.mediumImpact();
    widget.onConfirmed();
    _controller.value = 0;
  }

  // Keyboard mirrors the pointer: holding Enter / Space fills the ring and
  // releasing early rewinds it.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.enter &&
        key != LogicalKeyboardKey.numpadEnter &&
        key != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) {
      _start();
    } else if (event is KeyUpEvent) {
      _cancel();
    }
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _press.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget child = widget.child;
    if (widget.pressedScale != 1) {
      child = ScaleTransition(
        scale: _press.drive(
          Tween<double>(
            begin: 1,
            end: widget.pressedScale,
          ).chain(CurveTween(curve: Curves.easeOut)),
        ),
        child: child,
      );
    }
    return Semantics(
      button: true,
      enabled: widget.enabled,
      onTap: widget.enabled ? _confirmNow : null,
      child: FxFocusableControl(
        enabled: widget.enabled,
        onKeyEvent: _onKey,
        // Losing focus mid-hold never delivers the key-up: rewind instead.
        onFocusChange: (focused) {
          if (!focused) _cancel();
        },
        builder: (context, showFocus) => RepaintBoundary(
          child: GestureDetector(
            // Semantics come from the explicit onTap above; the raw
            // down/up handlers would just start and immediately rewind.
            excludeFromSemantics: true,
            onTapDown: (_) => _start(),
            onTapUp: (_) => _cancel(),
            onTapCancel: _cancel,
            child: FxFocusRing(
              visible: showFocus,
              color: widget.color,
              circle: true,
              child: SizedBox.square(
                dimension: widget.size,
                child: CustomPaint(
                  painter: _HoldRingPainter(
                    repaint: _controller,
                    animation: _controller,
                    color: widget.color,
                    backgroundColor: widget.backgroundColor,
                    strokeWidth: widget.strokeWidth,
                  ),
                  child: Center(child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HoldRingPainter extends CustomPainter {
  _HoldRingPainter({
    required super.repaint,
    required this.animation,
    required this.color,
    required this.backgroundColor,
    required this.strokeWidth,
  });

  final Animation<double> animation;
  final Color color;
  final Color backgroundColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final progress = animation.value;
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..color = backgroundColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
    if (progress > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = strokeWidth,
      );
    }
  }

  @override
  bool shouldRepaint(_HoldRingPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
