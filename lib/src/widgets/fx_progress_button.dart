import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/core/fx_motion_specs.dart';
import 'package:save_points_animations/src/widgets/fx_animated_check.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';
import 'package:save_points_animations/src/widgets/fx_loaders.dart';

/// The visual state of an [FxProgressButton].
enum FxButtonState { idle, loading, success, error }

/// A button that morphs into a loading spinner, then a success check (or error
/// cross), driven by [state]. Great for form submits. It is keyboard-focusable;
/// Enter / Space press it while [state] is idle.
///
/// ```dart
/// FxProgressButton(
///   state: _state,
///   onPressed: _submit,
///   child: const Text('Submit'),
/// );
/// ```
///
/// By default every state but idle is a circle. The optional parameters
/// shape a fuller save flow — a 50 px waiting circle, results shown at full
/// width, a pulse on success and a shake plus a retry label on error:
///
/// ```dart
/// FxProgressButton(
///   state: _state,
///   onPressed: _save, // also retries from the error state
///   duration: const Duration(milliseconds: 360),
///   curve: FxCurves.glide,
///   collapsedDiameter: 50,
///   collapsedStates: const {FxButtonState.loading},
///   successPulse: true,
///   errorShake: true,
///   retryChild: const Text('Retry'),
///   child: const Text('Save coupon'),
/// );
/// ```
class FxProgressButton extends StatelessWidget {
  const FxProgressButton({
    super.key,
    required this.state,
    required this.onPressed,
    required this.child,
    this.color = const Color(0xFF448AFF),
    this.successColor = const Color(0xFF43A047),
    this.errorColor = const Color(0xFFE53935),
    this.height = 48,
    this.borderRadius = 12,
    this.duration = const Duration(milliseconds: 300),
    this.curve = Curves.easeInOut,
    this.collapsedDiameter,
    this.collapsedStates,
    this.successChild,
    this.retryChild,
    this.successPulse = false,
    this.errorShake = false,
    this.switchInCurve = Curves.linear,
    this.switchOutCurve = Curves.linear,
    this.loadingLabel = 'Loading',
    this.successLabel = 'Success',
    this.errorLabel = 'Error',
  });

  /// The horizontal offsets of [errorShake], in logical pixels.
  static const List<double> errorShakeOffsets = [0, 7, -6, 5, -4, 3, -2, 0];

  /// How long [errorShake] takes.
  static const Duration errorShakeDuration = Duration(milliseconds: 420);

  final FxButtonState state;
  final VoidCallback onPressed;
  final Widget child;
  final Color color;
  final Color successColor;
  final Color errorColor;
  final double height;
  final double borderRadius;
  final Duration duration;

  /// The easing of the width / shape change.
  final Curve curve;

  /// The circle's diameter in the collapsed states; never less than
  /// [height]. Defaults to [height].
  final double? collapsedDiameter;

  /// The states drawn as a circle. Defaults to every state but idle; a state
  /// left out keeps the full width.
  final Set<FxButtonState>? collapsedStates;

  /// Content of the success state. Defaults to an animated check.
  final Widget? successChild;

  /// Content of the error state. When set, the error state is pressable, so
  /// [onPressed] can retry. Defaults to a cross, not pressable.
  final Widget? retryChild;

  /// Whether the success content pulses once (0.72 → 1.13 → 1, 360 ms) when
  /// the state turns to success, after the button has finished expanding.
  /// Skipped under reduced motion.
  final bool successPulse;

  /// Whether the button shakes sideways ([errorShakeOffsets] over
  /// [errorShakeDuration]) when the state turns to error, after it has
  /// finished expanding. Skipped under reduced motion.
  final bool errorShake;

  /// Easing of the incoming content's fade (e.g. an `Interval` to delay the
  /// spinner).
  final Curve switchInCurve;

  /// Easing of the outgoing content's fade, applied as the fade runs from 1
  /// down to 0.
  final Curve switchOutCurve;

  /// Screen-reader label while loading.
  final String loadingLabel;

  /// Screen-reader label on success.
  final String successLabel;

  /// Screen-reader label on error.
  final String errorLabel;

  static const Set<FxButtonState> _defaultCollapsed = {
    FxButtonState.loading,
    FxButtonState.success,
    FxButtonState.error,
  };

  bool _isCircle(FxButtonState s) =>
      (collapsedStates ?? _defaultCollapsed).contains(s);

  Color get _bg => switch (state) {
    FxButtonState.success => successColor,
    FxButtonState.error => errorColor,
    _ => color,
  };

  String get _semanticLabel => switch (state) {
    FxButtonState.loading => loadingLabel,
    FxButtonState.success => successLabel,
    FxButtonState.error => errorLabel,
    FxButtonState.idle => '',
  };

  Widget _content() {
    switch (state) {
      case FxButtonState.idle:
        return DefaultTextStyle.merge(
          key: const ValueKey('idle'),
          style: const TextStyle(
            color: Color(0xFFFFFFFF),
            fontWeight: FontWeight.w600,
          ),
          child: child,
        );
      case FxButtonState.loading:
        return FxProgressRing(
          key: const ValueKey('loading'),
          size: height * 0.5,
          color: const Color(0xFFFFFFFF),
        );
      case FxButtonState.success:
        final success = successChild;
        if (success != null) {
          return DefaultTextStyle.merge(
            key: const ValueKey('success'),
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontWeight: FontWeight.w600,
            ),
            child: success,
          );
        }
        return FxAnimatedCheck(
          key: const ValueKey('success'),
          size: height * 0.6,
          color: const Color(0xFFFFFFFF),
        );
      case FxButtonState.error:
        final retry = retryChild;
        if (retry != null) {
          return DefaultTextStyle.merge(
            key: const ValueKey('error'),
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontWeight: FontWeight.w600,
            ),
            child: retry,
          );
        }
        return CustomPaint(
          key: const ValueKey('error'),
          size: Size.square(height * 0.5),
          painter: _CrossPainter(const Color(0xFFFFFFFF)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final circle = _isCircle(state);
    final idle =
        state == FxButtonState.idle ||
        (state == FxButtonState.error && retryChild != null);
    final diameter = (collapsedDiameter ?? height) < height
        ? height
        : (collapsedDiameter ?? height);
    final reduce = fxReduceMotion(context);
    final VoidCallback? press = idle
        ? () {
            HapticFeedback.selectionClick();
            onPressed();
          }
        : null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final fullWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 220.0;
        final radius = BorderRadius.circular(
          circle ? diameter / 2 : borderRadius,
        );
        // Effects run after the shape change, so they follow a full-width
        // result once it has finished expanding.
        final settle = circle ? Duration.zero : duration;
        Widget content = AnimatedSwitcher(
          duration: duration,
          switchInCurve: switchInCurve,
          switchOutCurve: switchOutCurve,
          child: _content(),
        );
        if (successPulse) {
          content = _OneShot(
            active: state == FxButtonState.success && !reduce,
            delay: settle,
            duration: FxMotionSpecs.pulseDuration,
            builder: (t, child) => Transform.scale(
              scale: t <= 0 || t >= 1
                  ? 1.0
                  : FxMotionSpecs.pulseScale.transform(t),
              child: child,
            ),
            child: content,
          );
        }
        Widget button(Widget child) => errorShake
            ? _OneShot(
                active: state == FxButtonState.error && !reduce,
                delay: settle,
                duration: errorShakeDuration,
                builder: (t, child) => Transform.translate(
                  offset: Offset(_shakeAt(t), 0),
                  child: child,
                ),
                child: child,
              )
            : child;
        return Semantics(
          button: true,
          enabled: idle,
          liveRegion: true,
          label: _semanticLabel.isEmpty ? null : _semanticLabel,
          child: button(
            Align(
              // Stays focusable through loading/success/error so a keyboard
              // user keeps their place; Enter / Space only press it when idle.
              child: FxFocusableControl(
                enabled: true,
                onActivate: () => press?.call(),
                builder: (context, showFocus) => GestureDetector(
                  onTap: press,
                  child: FxFocusRing(
                    visible: showFocus,
                    color: _bg,
                    borderRadius: radius,
                    child: AnimatedContainer(
                      duration: duration,
                      curve: curve,
                      width: circle ? diameter : fullWidth,
                      height: circle ? diameter : height,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _bg,
                        borderRadius: radius,
                      ),
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static double _shakeAt(double t) {
    if (t <= 0 || t >= 1) return 0;
    const offsets = errorShakeOffsets;
    final x = t * (offsets.length - 1);
    final i = x.floor();
    return offsets[i] + (offsets[i + 1] - offsets[i]) * (x - i);
  }
}

/// Plays [builder] from t = 0 to 1 once, after [delay], each time [active]
/// turns true (not when it starts out true).
class _OneShot extends StatefulWidget {
  const _OneShot({
    required this.active,
    required this.delay,
    required this.duration,
    required this.builder,
    required this.child,
  });

  final bool active;
  final Duration delay;
  final Duration duration;
  final Widget Function(double t, Widget child) builder;
  final Widget child;

  @override
  State<_OneShot> createState() => _OneShotState();
}

class _OneShotState extends State<_OneShot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);

  @override
  void didUpdateWidget(_OneShot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _controller
        ..duration = widget.delay + widget.duration
        ..forward(from: 0);
    } else if (!widget.active && oldWidget.active) {
      _controller
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final total = (widget.delay + widget.duration).inMicroseconds;
        final run = widget.duration.inMicroseconds;
        var t = 0.0;
        if (_controller.isAnimating && total > 0 && run > 0) {
          final elapsed = _controller.value * total;
          t = ((elapsed - widget.delay.inMicroseconds) / run).clamp(0.0, 1.0);
        }
        return widget.builder(t, child!);
      },
    );
  }
}

class _CrossPainter extends CustomPainter {
  _CrossPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(
        Offset(size.width * 0.25, size.height * 0.25),
        Offset(size.width * 0.75, size.height * 0.75),
        paint,
      )
      ..drawLine(
        Offset(size.width * 0.75, size.height * 0.25),
        Offset(size.width * 0.25, size.height * 0.75),
        paint,
      );
  }

  @override
  bool shouldRepaint(_CrossPainter oldDelegate) => oldDelegate.color != color;
}
