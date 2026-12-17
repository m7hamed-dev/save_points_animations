import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// Pushes an [FxPendulum] from outside, e.g. from a «play» button.
///
/// ```dart
/// final pendulum = FxPendulumController();
/// FxPendulum(controller: pendulum, child: card);
/// // pendulum.push(3); // swing right at 3 rad/s
/// ```
class FxPendulumController {
  _FxPendulumState? _state;

  void _attach(_FxPendulumState state) => _state = state;

  void _detach(_FxPendulumState state) {
    if (identical(_state, state)) _state = null;
  }

  /// Adds [angularVelocity] (rad/s, positive swings right) to the card and
  /// lets it swing. Ignored while the card is held or under reduced motion.
  ///
  /// ```dart
  /// pendulum.push(-2); // a nudge to the left
  /// ```
  void push([double angularVelocity = 2]) => _state?._push(angularVelocity);
}

/// Hangs [child] from a fixed pin on a string of constant [length] and lets
/// the user grab, drag and fling it like a real pendulum.
///
/// The string's top end never moves; the hole at its lower end travels on an
/// arc of radius [length] around the pin. Dragging sideways swings the card
/// with growing resistance towards [maxAngle]. On release the swing is
/// simulated in real time from the finger's angular velocity:
/// `α = −gravity·sin θ − damping·ω` (θ in radians, t in seconds), integrated
/// in fixed 1/240 s steps. The card body lags the string slightly, and a
/// shadow underneath shifts and narrows with the swing. The simulation stops
/// (and [onRest] fires) once the card has been still for 200 ms; grabbing it
/// mid-swing picks it up exactly where it is.
///
/// Under reduced motion there is no free swing: the card follows the finger
/// and goes straight back to rest when released.
///
/// The arrow keys push a focused card left or right; Enter / Space call
/// [onTap].
///
/// ```dart
/// FxPendulum(
///   onTap: showCode,
///   child: const CouponCard(code: 'WEEK40'),
/// );
/// ```
class FxPendulum extends StatefulWidget {
  /// Creates a pendulum that hangs [child] from a string.
  ///
  /// ```dart
  /// FxPendulum(length: 90, child: const Text('WEEK40'));
  /// ```
  const FxPendulum({
    super.key,
    required this.child,
    this.length = 72,
    this.gravity = 48,
    this.damping = 2.62,
    this.maxAngle = math.pi / 3,
    this.stringColor = const Color(0xFF9AA0A6),
    this.shadowColor = const Color(0x33000000),
    this.controller,
    this.onTap,
    this.onRest,
  }) : assert(length > 0, 'length must be positive'),
       assert(maxAngle > 0, 'maxAngle must be positive');

  /// The card that hangs from the string. Its top-centre is the hole.
  ///
  /// ```dart
  /// FxPendulum(child: Image.asset('coupon.png'));
  /// ```
  final Widget child;

  /// String length from the fixed pin to the hole, in logical pixels.
  ///
  /// ```dart
  /// FxPendulum(length: 72, child: card);
  /// ```
  final double length;

  /// The restoring term `g` of `α = −g·sin θ − c·ω`, in 1/s². The default
  /// 48 gives a period of about 0.91 s.
  ///
  /// ```dart
  /// FxPendulum(gravity: 30, child: card); // a slower swing
  /// ```
  final double gravity;

  /// The damping term `c` of `α = −g·sin θ − c·ω`, in 1/s. The default 2.62
  /// is a damping ratio of about 0.19.
  ///
  /// ```dart
  /// FxPendulum(damping: 4, child: card); // settles sooner
  /// ```
  final double damping;

  /// The angle (radians) a drag approaches but never reaches; resistance
  /// grows towards it.
  ///
  /// ```dart
  /// FxPendulum(maxAngle: math.pi / 4, child: card);
  /// ```
  final double maxAngle;

  /// Colour of the string, pin and hole eyelet.
  ///
  /// ```dart
  /// FxPendulum(stringColor: const Color(0xFFB0B4BA), child: card);
  /// ```
  final Color stringColor;

  /// Colour of the soft shadow under the card.
  ///
  /// ```dart
  /// FxPendulum(shadowColor: const Color(0x55000000), child: card);
  /// ```
  final Color shadowColor;

  /// Optional controller to push the card from outside.
  ///
  /// ```dart
  /// FxPendulum(controller: pendulum, child: card);
  /// ```
  final FxPendulumController? controller;

  /// Called on a tap on the card, or Enter / Space while it has focus.
  ///
  /// ```dart
  /// FxPendulum(onTap: () => setState(() => showCode = true), child: card);
  /// ```
  final VoidCallback? onTap;

  /// Called when a swing has died out and the simulation stops.
  ///
  /// ```dart
  /// FxPendulum(onRest: () => debugPrint('still'), child: card);
  /// ```
  final VoidCallback? onRest;

  @override
  State<FxPendulum> createState() => _FxPendulumState();
}

/// The pose shared by the transforms and painters, so a frame only
/// repaints / re-transforms instead of rebuilding [FxPendulum.child].
class _Pose extends ChangeNotifier {
  double theta = 0;
  double phi = 0;

  void changed() => notifyListeners();
}

class _FxPendulumState extends State<FxPendulum>
    with SingleTickerProviderStateMixin, FxMotionAware {
  static const double _step = 1 / 240;
  static const double _maxFrame = 1 / 20;
  static const double _bodyLag = 0.06;
  static const double _keyPush = 2;

  final _Pose _pose = _Pose();
  late final Ticker _ticker = createTicker(_tick);

  double _omega = 0;
  double _phiVelocity = 0;
  double _accumulator = 0;
  double _still = 0;
  Duration _last = Duration.zero;

  /// True from the moment a finger lands on the card until it lifts.
  bool _held = false;
  double _grabTheta = 0;
  double _grabU = 0;
  Offset _grabHole = Offset.zero;
  Offset _lastFinger = Offset.zero;
  Offset _hole = Offset.zero;
  double _u = 0;

  double get _theta => _pose.theta;

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    if (reduceMotion && !_held) _settle(notify: true);
  }

  @override
  void initState() {
    super.initState();
    widget.controller?._attach(this);
  }

  @override
  void didUpdateWidget(covariant FxPendulum oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _ticker.dispose();
    _pose.dispose();
    super.dispose();
  }

  void _start() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _accumulator = 0;
    _still = 0;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, _maxFrame);
    _last = elapsed;
    _accumulator += dt;
    var resting = false;
    while (_accumulator >= _step) {
      _accumulator -= _step;
      if (_advance(_step)) {
        resting = true;
        break;
      }
    }
    if (resting) {
      _settle(notify: true);
    } else {
      _pose.changed();
    }
  }

  /// One fixed integration step; returns true once the card is at rest.
  bool _advance(double h) {
    final pose = _pose;
    if (!_held) {
      final alpha =
          -widget.gravity * math.sin(pose.theta) - widget.damping * _omega;
      _omega += alpha * h;
      pose.theta += _omega * h;
    }
    // The body follows the string through a critically damped spring.
    const k = 1 / _bodyLag;
    final phiAcc = k * k * (pose.theta - pose.phi) - 2 * k * _phiVelocity;
    _phiVelocity += phiAcc * h;
    pose.phi += _phiVelocity * h;

    if (_held) return false;
    if (pose.theta.abs() < 0.002 &&
        _omega.abs() < 0.02 &&
        (pose.phi - pose.theta).abs() < 0.002) {
      _still += h;
      return _still >= 0.2;
    }
    _still = 0;
    return false;
  }

  void _settle({required bool notify}) {
    final wasMoving =
        _ticker.isActive || _pose.theta != 0 || _pose.phi != 0 || _omega != 0;
    _ticker.stop();
    _omega = 0;
    _phiVelocity = 0;
    _pose
      ..theta = 0
      ..phi = 0;
    _pose.changed();
    if (notify && wasMoving) widget.onRest?.call();
  }

  // ── Gestures ──────────────────────────────────────────────────────────

  Offset _local(Offset global) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(global);

  double _atanh(double x) => 0.5 * math.log((1 + x) / (1 - x));

  double _tanh(double x) {
    final e = math.exp(2 * x.clamp(-20.0, 20.0));
    return (e - 1) / (e + 1);
  }

  void _onDown(DragDownDetails details) {
    // Catch the card where it is: the free swing stops this frame.
    _held = true;
    _omega = 0;
  }

  void _onStart(DragStartDetails details) {
    _held = true;
    _omega = 0;
    final max = widget.maxAngle;
    _grabTheta = _theta;
    _grabU = max * _atanh((_theta / max).clamp(-0.999, 0.999));
    _u = _grabU;
    _grabHole = Offset(math.sin(_theta), math.cos(_theta)) * widget.length;
    _hole = _grabHole;
    _lastFinger = _local(details.globalPosition);
    if (!reduceMotion) _start();
  }

  void _onUpdate(DragUpdateDetails details) {
    // Follow the finger's movement (not its absolute position), so the
    // card keeps the offset it was grabbed at. Measured in this widget's
    // own (unrotated) space, not in the swinging card's.
    final finger = _local(details.globalPosition);
    _hole += finger - _lastFinger;
    _lastFinger = finger;
    final raw = math.atan2(_hole.dx, _hole.dy);
    final max = widget.maxAngle;
    _u = _grabU + (raw - _grabTheta);
    _pose.theta = max * _tanh(_u / max);
    if (reduceMotion) _pose.phi = _pose.theta;
    _pose.changed();
  }

  void _onEnd(DragEndDetails details) {
    final v = details.velocity.pixelsPerSecond;
    final r2 = _hole.distanceSquared;
    var omega = 0.0;
    if (r2 > 1e-6) {
      final raw = (_hole.dy * v.dx - _hole.dx * v.dy) / r2;
      final t = _tanh(_u / widget.maxAngle);
      omega = raw * (1 - t * t);
    }
    _release(omega);
  }

  void _onCancel() => _release(0);

  void _release(double omega) {
    if (!_held) return;
    _held = false;
    if (reduceMotion) {
      _settle(notify: true);
      return;
    }
    _omega = omega;
    _start();
  }

  void _push(double angularVelocity) {
    if (!mounted || reduceMotion || _held) return;
    _omega += angularVelocity;
    _start();
  }

  @override
  Widget build(BuildContext context) {
    final length = widget.length;
    Widget card(bool showFocus) => AnimatedBuilder(
      animation: _pose,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onPanDown: _onDown,
        onPanStart: _onStart,
        onPanUpdate: _onUpdate,
        onPanEnd: _onEnd,
        onPanCancel: _onCancel,
        child: FxFocusRing(
          visible: showFocus,
          color: const Color(0xFF448AFF),
          borderRadius: BorderRadius.circular(12),
          child: widget.child,
        ),
      ),
      builder: (context, child) {
        final theta = _pose.theta;
        return Transform.translate(
          offset: Offset(
            length * math.sin(theta),
            length * math.cos(theta) - length,
          ),
          child: Transform.rotate(
            angle: -_pose.phi,
            alignment: Alignment.topCenter,
            child: child,
          ),
        );
      },
    );

    return FxFocusableControl(
      enabled: true,
      onActivate: widget.onTap,
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.arrowLeft):
            FxAdjustIntent.decrease(),
        SingleActivator(LogicalKeyboardKey.arrowRight):
            FxAdjustIntent.increase(),
      },
      actions: {
        FxAdjustIntent: CallbackAction<FxAdjustIntent>(
          onInvoke: (intent) {
            _push(intent.increase ? _keyPush : -_keyPush);
            return null;
          },
        ),
      },
      builder: (context, showFocus) => CustomPaint(
        painter: _ShadowPainter(
          pose: _pose,
          length: length,
          color: widget.shadowColor,
        ),
        foregroundPainter: _StringPainter(
          pose: _pose,
          length: length,
          color: widget.stringColor,
        ),
        child: Padding(
          padding: EdgeInsets.only(top: length, bottom: _shadowGap),
          child: card(showFocus),
        ),
      ),
    );
  }
}

const double _shadowGap = 14;

class _ShadowPainter extends CustomPainter {
  _ShadowPainter({
    required this.pose,
    required this.length,
    required this.color,
  }) : super(repaint: pose);

  final _Pose pose;
  final double length;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.sin(pose.theta);
    final cardHeight = size.height - length - _shadowGap;
    final reach = length + cardHeight;
    final width = size.width * 0.8 * (1 - 0.25 * s.abs());
    final center = Offset(
      size.width / 2 + s * reach * 0.6,
      size.height - _shadowGap / 2,
    );
    final paint = Paint()
      ..color = color.withValues(alpha: color.a * (1 - 0.35 * s.abs()))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawOval(
      Rect.fromCenter(center: center, width: width, height: 10),
      paint,
    );
  }

  @override
  bool shouldRepaint(_ShadowPainter old) =>
      old.pose != pose || old.length != length || old.color != color;
}

class _StringPainter extends CustomPainter {
  _StringPainter({
    required this.pose,
    required this.length,
    required this.color,
  }) : super(repaint: pose);

  final _Pose pose;
  final double length;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width / 2, 0);
    final hole =
        pivot + Offset(math.sin(pose.theta), math.cos(pose.theta)) * length;
    canvas
      ..drawLine(
        pivot,
        hole,
        Paint()
          ..color = color
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(pivot, 4, Paint()..color = color)
      ..drawCircle(
        hole,
        4.5,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_StringPainter old) =>
      old.pose != pose || old.length != length || old.color != color;
}
