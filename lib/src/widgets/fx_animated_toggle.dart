import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// A custom animated switch — the thumb slides and the track colour morphs.
/// It is keyboard-focusable; Enter / Space flip it.
///
/// ```dart
/// FxAnimatedToggle(value: on, onChanged: (v) => setState(() => on = v));
/// ```
///
/// The thumb and the track can be timed separately, and the thumb can
/// squash and stretch on the way (an "elastic" switch). Flipping it again
/// mid-way sends the thumb back from where it is:
///
/// ```dart
/// FxAnimatedToggle(
///   value: on,
///   onChanged: (v) => setState(() => on = v),
///   thumbDuration: const Duration(milliseconds: 480),
///   curve: FxCurves.glide,
///   colorDuration: const Duration(milliseconds: 300),
///   colorCurve: FxCurves.smoothStep,
///   thumbStretch: const Size(1.38, 0.82),
///   stretchDuration: const Duration(milliseconds: 490),
/// );
/// ```
///
/// Under the OS "reduce motion" setting the switch flips at once, without
/// stretching.
class FxAnimatedToggle extends StatelessWidget {
  const FxAnimatedToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 52,
    this.height = 30,
    this.activeColor = const Color(0xFF448AFF),
    this.inactiveColor = const Color(0xFFBDBDBD),
    this.thumbColor = const Color(0xFFFFFFFF),
    this.duration = const Duration(milliseconds: 220),
    this.thumbDuration,
    this.colorDuration,
    this.curve = Curves.easeOut,
    this.colorCurve = Curves.easeOut,
    this.thumbStretch,
    this.stretchDuration,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final double width;
  final double height;
  final Color activeColor;
  final Color inactiveColor;
  final Color thumbColor;
  final Duration duration;

  /// How long the thumb takes to cross the track. `null` uses [duration].
  ///
  /// ```dart
  /// FxAnimatedToggle(
  ///   value: on,
  ///   onChanged: onChanged,
  ///   thumbDuration: const Duration(milliseconds: 480),
  /// );
  /// ```
  final Duration? thumbDuration;

  /// How long the track takes to change colour. `null` uses [duration].
  ///
  /// ```dart
  /// FxAnimatedToggle(
  ///   value: on,
  ///   onChanged: onChanged,
  ///   colorDuration: const Duration(milliseconds: 300),
  /// );
  /// ```
  final Duration? colorDuration;

  /// The easing of the thumb's slide. Defaults to [Curves.easeOut].
  ///
  /// ```dart
  /// FxAnimatedToggle(value: on, onChanged: onChanged, curve: FxCurves.glide);
  /// ```
  final Curve curve;

  /// The easing of the track's colour change. Defaults to [Curves.easeOut].
  ///
  /// ```dart
  /// FxAnimatedToggle(
  ///   value: on,
  ///   onChanged: onChanged,
  ///   colorCurve: FxCurves.smoothStep,
  /// );
  /// ```
  final Curve colorCurve;

  /// When set, the thumb squashes and stretches as it moves: its width and
  /// height reach these factors of its diameter at 35% of [stretchDuration],
  /// then spring back to a circle by the end. The stretch is centred on the
  /// thumb. A flip mid-way sends the thumb from where it is, in a time
  /// proportional to the distance left (at least 160ms), and starts a new
  /// stretch from the current shape. `null` (the default) keeps a round
  /// thumb.
  ///
  /// ```dart
  /// FxAnimatedToggle(
  ///   value: on,
  ///   onChanged: onChanged,
  ///   thumbStretch: const Size(1.38, 0.82),
  /// );
  /// ```
  final Size? thumbStretch;

  /// How long one squash-and-stretch takes. `null` uses the thumb's slide
  /// time.
  ///
  /// ```dart
  /// FxAnimatedToggle(
  ///   value: on,
  ///   onChanged: onChanged,
  ///   thumbStretch: const Size(1.38, 0.82),
  ///   stretchDuration: const Duration(milliseconds: 490),
  /// );
  /// ```
  final Duration? stretchDuration;

  void _toggle() {
    HapticFeedback.lightImpact();
    onChanged(!value);
  }

  @override
  Widget build(BuildContext context) {
    final inset = height * 0.12;
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final reduce = fxReduceMotion(context);
    final moveDuration = reduce ? Duration.zero : (thumbDuration ?? duration);
    final thumb = Container(
      width: height - inset * 2,
      height: height - inset * 2,
      decoration: BoxDecoration(
        color: thumbColor,
        shape: BoxShape.circle,
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3)],
      ),
    );
    final stretch = thumbStretch;
    return Semantics(
      button: true,
      enabled: true,
      toggled: value,
      // Enter / Space flip the switch when it has keyboard focus.
      child: FxFocusableControl(
        enabled: true,
        onActivate: _toggle,
        builder: (context, showFocus) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggle,
          child: FxFocusRing(
            visible: showFocus,
            color: activeColor,
            borderRadius: .circular(height / 2),
            child: AnimatedContainer(
              duration: reduce ? Duration.zero : (colorDuration ?? duration),
              curve: colorCurve,
              width: width,
              height: height,
              padding: EdgeInsets.all(inset),
              decoration: BoxDecoration(
                color: value ? activeColor : inactiveColor,
                borderRadius: .circular(height / 2),
              ),
              child: stretch == null
                  ? AnimatedAlign(
                      duration: moveDuration,
                      curve: curve,
                      // "On" sits at the end side, mirrored under RTL like
                      // Switch.
                      alignment: value == rtl
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: thumb,
                    )
                  : _ElasticThumb(
                      value: value,
                      rtl: rtl,
                      reduceMotion: reduce,
                      moveDuration: thumbDuration ?? duration,
                      curve: curve,
                      stretch: stretch,
                      stretchDuration:
                          stretchDuration ?? thumbDuration ?? duration,
                      child: thumb,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The thumb of a stretching [FxAnimatedToggle]: slides between the track's
/// ends and squashes / stretches about its centre on the way.
class _ElasticThumb extends StatefulWidget {
  const _ElasticThumb({
    required this.value,
    required this.rtl,
    required this.reduceMotion,
    required this.moveDuration,
    required this.curve,
    required this.stretch,
    required this.stretchDuration,
    required this.child,
  });

  final bool value;
  final bool rtl;
  final bool reduceMotion;
  final Duration moveDuration;
  final Curve curve;
  final Size stretch;
  final Duration stretchDuration;
  final Widget child;

  @override
  State<_ElasticThumb> createState() => _ElasticThumbState();
}

class _ElasticThumbState extends State<_ElasticThumb>
    with TickerProviderStateMixin {
  /// Where the stretch peaks, as a share of its duration.
  static const double _peak = 0.35;

  /// The shortest slide after a mid-way flip.
  static const Duration _minMove = Duration(milliseconds: 160);

  /// 0 = off end, 1 = on end.
  late final AnimationController _position = AnimationController(
    vsync: this,
    value: widget.value ? 1 : 0,
  );

  /// Progress through the current squash-and-stretch; rests at 1.
  late final AnimationController _stretch = AnimationController(
    vsync: this,
    duration: widget.stretchDuration,
    value: 1,
  );

  /// The stretch amount (0 = round, 1 = fully stretched) the current
  /// stretch started from.
  double _stretchFrom = 0;

  late final Listenable _both = Listenable.merge([_position, _stretch]);

  @override
  void didUpdateWidget(covariant _ElasticThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stretchDuration != widget.stretchDuration) {
      _stretch.duration = widget.stretchDuration;
    }
    if (widget.reduceMotion && !oldWidget.reduceMotion) {
      _settle();
    }
    if (oldWidget.value != widget.value) _go();
  }

  void _settle() {
    _position.value = widget.value ? 1 : 0;
    _stretch.value = 1;
    _stretchFrom = 0;
  }

  void _go() {
    if (widget.reduceMotion) {
      _settle();
      return;
    }
    final target = widget.value ? 1.0 : 0.0;
    final remaining = (target - _position.value).abs();
    final micros = math.max(
      _minMove.inMicroseconds,
      (widget.moveDuration.inMicroseconds * remaining).round(),
    );
    _position.animateTo(
      target,
      duration: Duration(microseconds: micros),
      curve: widget.curve,
    );
    // A new stretch, starting from the current shape.
    _stretchFrom = _amount(_stretch.value);
    _stretch.forward(from: 0);
  }

  /// The stretch amount at progress [s]: rises to 1 by [_peak], then
  /// springs back through 0 (briefly overshooting into a squash).
  double _amount(double s) {
    if (s < _peak) {
      return _stretchFrom +
          (1 - _stretchFrom) * FxCurves.glide.transform(s / _peak);
    }
    return 1 - FxCurves.springBack.transform((s - _peak) / (1 - _peak));
  }

  @override
  void dispose() {
    _position.dispose();
    _stretch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _both,
      child: widget.child,
      builder: (context, child) {
        // "On" sits at the end side, mirrored under RTL like Switch.
        final x = -1 + 2 * _position.value;
        final k = _amount(_stretch.value);
        return Align(
          alignment: Alignment(widget.rtl ? -x : x, 0),
          child: Transform.scale(
            scaleX: 1 + (widget.stretch.width - 1) * k,
            scaleY: 1 + (widget.stretch.height - 1) * k,
            child: child,
          ),
        );
      },
    );
  }
}
