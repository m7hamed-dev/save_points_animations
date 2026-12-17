import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// Re-arm an [FxSlideToConfirm] after it has confirmed, or nudge its thumb,
/// via [FxSlideToConfirm.controller].
///
/// ```dart
/// final slider = FxSlideToConfirmController();
/// FxSlideToConfirm(controller: slider, label: 'Slide to pay', onConfirmed: pay);
/// slider.hint(); // the thumb nudges forward and back; nothing confirms
/// ```
class FxSlideToConfirmController {
  VoidCallback? _reset;
  VoidCallback? _hint;

  void _attach(VoidCallback reset, VoidCallback hint) {
    _reset = reset;
    _hint = hint;
  }

  void _detach() {
    _reset = null;
    _hint = null;
  }

  /// Spring the thumb back to the start and re-enable dragging.
  void reset() => _reset?.call();

  /// Nudges the thumb 24px toward the end and back, as a tap does with
  /// [FxSlideToConfirm.hintOnTap]. Never confirms; does nothing while the
  /// thumb is away from the start, after confirming, or with reduced motion.
  ///
  /// ```dart
  /// slider.hint();
  /// ```
  void hint() => _hint?.call();
}

/// A "slide to confirm / unlock" control — drag the thumb to the end to fire
/// [onConfirmed]; release early and it springs back.
///
/// The thumb starts at the leading edge: on the left in left-to-right text
/// and on the right in right-to-left text, sliding toward the trailing edge.
/// [onConfirmed] fires once per confirmation; a release past the [threshold]
/// commits even if a new drag arrives while the thumb travels to the end.
///
/// ```dart
/// FxSlideToConfirm(label: const Text('Slide to pay'), onConfirmed: pay);
/// ```
class FxSlideToConfirm extends StatefulWidget {
  const FxSlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.height = 56,
    this.trackColor = const Color(0xFF448AFF),
    this.thumbColor = const Color(0xFFFFFFFF),
    this.textColor = const Color(0xFFFFFFFF),
    this.borderRadius = 28,
    this.enabled = true,
    this.controller,
    this.threshold = 0.9,
    this.completeDuration = const Duration(milliseconds: 260),
    this.returnDuration = const Duration(milliseconds: 260),
    this.completeCurve = Curves.easeOut,
    this.returnCurve = Curves.easeOut,
    this.fillColor,
    this.hintOnTap = false,
    this.confirmActionLabel,
  }) : assert(threshold > 0 && threshold <= 1);

  final Widget label;
  final VoidCallback onConfirmed;
  final double height;
  final Color trackColor;
  final Color thumbColor;
  final Color textColor;
  final double borderRadius;

  /// When false, dragging is ignored (the thumb stays put).
  final bool enabled;

  /// Optional controller exposing [FxSlideToConfirmController.reset] so the
  /// control can be re-armed after it confirms.
  final FxSlideToConfirmController? controller;

  /// The fraction of the travel the thumb must reach on release to confirm
  /// (default 0.9). Short of it, the thumb springs back.
  ///
  /// ```dart
  /// FxSlideToConfirm(threshold: 0.84, label: label, onConfirmed: pay);
  /// ```
  final double threshold;

  /// How long the thumb takes to finish its trip to the end after a release
  /// past [threshold] (default 260ms). Instant under reduced motion.
  ///
  /// ```dart
  /// FxSlideToConfirm(
  ///   completeDuration: const Duration(milliseconds: 320),
  ///   label: label,
  ///   onConfirmed: pay,
  /// );
  /// ```
  final Duration completeDuration;

  /// How long the thumb takes to spring back after a release short of
  /// [threshold] (default 260ms). Instant under reduced motion.
  ///
  /// ```dart
  /// FxSlideToConfirm(
  ///   returnDuration: const Duration(milliseconds: 410),
  ///   label: label,
  ///   onConfirmed: pay,
  /// );
  /// ```
  final Duration returnDuration;

  /// The easing of the trip to the end (default [Curves.easeOut]).
  ///
  /// ```dart
  /// FxSlideToConfirm(completeCurve: FxCurves.glide, label: l, onConfirmed: f);
  /// ```
  final Curve completeCurve;

  /// The easing of the spring back (default [Curves.easeOut]).
  ///
  /// ```dart
  /// FxSlideToConfirm(returnCurve: FxCurves.springBack, label: l, onConfirmed: f);
  /// ```
  final Curve returnCurve;

  /// When set, the track fills with this color behind the thumb as it moves.
  /// Null (the default) paints no fill.
  ///
  /// ```dart
  /// FxSlideToConfirm(fillColor: const Color(0x33FFFFFF), label: l, onConfirmed: f);
  /// ```
  final Color? fillColor;

  /// Whether a plain tap on the track nudges the thumb 24px toward the end
  /// and back (500ms), hinting that it should be dragged. A tap never
  /// confirms. Off by default.
  ///
  /// ```dart
  /// FxSlideToConfirm(hintOnTap: true, label: label, onConfirmed: pay);
  /// ```
  final bool hintOnTap;

  /// When set, the control offers an explicit way to confirm without
  /// dragging: a custom screen-reader action with this label, and Enter /
  /// Space on the focusable thumb. Null (the default) adds neither.
  ///
  /// ```dart
  /// FxSlideToConfirm(
  ///   confirmActionLabel: 'Confirm order',
  ///   label: label,
  ///   onConfirmed: pay,
  /// );
  /// ```
  final String? confirmActionLabel;

  @override
  State<FxSlideToConfirm> createState() => _FxSlideToConfirmState();
}

class _FxSlideToConfirmState extends State<FxSlideToConfirm>
    with SingleTickerProviderStateMixin {
  /// How far a tap hint nudges the thumb.
  static const double _hintDistance = 24;
  static const Duration _hintDuration = Duration(milliseconds: 500);

  late final AnimationController _controller;
  double _x = 0;
  double _max = 1;
  bool _confirmed = false;

  /// A release past the threshold is on its way to the end: the decision is
  /// made, so new drags are ignored until it lands.
  bool _committing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    widget.controller?._attach(_reset, _hint);
  }

  @override
  void didUpdateWidget(covariant FxSlideToConfirm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach();
      widget.controller?._attach(_reset, _hint);
    }
  }

  bool get _locked => _confirmed || _committing || !widget.enabled;

  bool get _rtl => Directionality.maybeOf(context) == TextDirection.rtl;

  Duration _duration(Duration d) => fxReduceMotion(context) ? Duration.zero : d;

  void _reset() {
    _confirmed = false;
    _committing = false;
    _animateTo(0, duration: _duration(widget.returnDuration));
  }

  void _update(DragUpdateDetails d) {
    if (_locked) return;
    _controller.stop();
    _unfollow();
    // Progress runs toward the trailing edge: leftward in RTL.
    final delta = (d.primaryDelta ?? 0) * (_rtl ? -1 : 1);
    setState(() => _x = (_x + delta).clamp(0.0, _max));
  }

  void _end(DragEndDetails d) {
    if (_locked) return;
    if (_x >= _max * widget.threshold) {
      _complete();
    } else {
      _animateTo(
        0,
        duration: _duration(widget.returnDuration),
        curve: widget.returnCurve,
      );
    }
  }

  void _complete() {
    _committing = true;
    _animateTo(
      _max,
      duration: _duration(widget.completeDuration),
      curve: widget.completeCurve,
      onDone: () {
        if (!_committing) return;
        _committing = false;
        setState(() => _confirmed = true);
        HapticFeedback.mediumImpact();
        widget.onConfirmed();
      },
    );
  }

  void _confirmNow() {
    if (_locked) return;
    _complete();
  }

  void _hint() {
    if (_locked || _controller.isAnimating || _x != 0) return;
    if (fxReduceMotion(context)) return;
    _unfollow();
    final anim = _controller.drive(
      TweenSequence<double>([
        TweenSequenceItem(
          tween: Tween<double>(
            begin: 0,
            end: _hintDistance.clamp(0.0, _max),
          ).chain(CurveTween(curve: Curves.easeOut)),
          weight: 40,
        ),
        TweenSequenceItem(
          tween: Tween<double>(
            begin: _hintDistance.clamp(0.0, _max),
            end: 0,
          ).chain(CurveTween(curve: Curves.easeInOut)),
          weight: 60,
        ),
      ]),
    );
    void listener() => setState(() => _x = anim.value);
    _follow = listener;
    _controller
      ..duration = _hintDuration
      ..addListener(listener);
    unawaited(
      _controller.forward(from: 0).whenComplete(() {
        if (_follow == listener) _unfollow();
      }),
    );
  }

  /// The listener moving [_x] for the animation in flight, if any. An
  /// interrupted animation never completes, so it is removed explicitly.
  VoidCallback? _follow;

  void _unfollow() {
    final follow = _follow;
    if (follow == null) return;
    _controller.removeListener(follow);
    _follow = null;
  }

  void _animateTo(
    double target, {
    required Duration duration,
    Curve curve = Curves.easeOut,
    VoidCallback? onDone,
  }) {
    _unfollow();
    if (duration == Duration.zero) {
      _controller.stop();
      setState(() => _x = target);
      onDone?.call();
      return;
    }
    // A chained CurveTween (unlike a CurvedAnimation) registers nothing on
    // the controller that would need disposing.
    final anim = _controller.drive(
      Tween<double>(begin: _x, end: target).chain(CurveTween(curve: curve)),
    );
    void listener() => setState(() => _x = anim.value);
    _follow = listener;
    _controller
      ..duration = duration
      ..addListener(listener);
    unawaited(
      _controller.forward(from: 0).whenComplete(() {
        if (_follow == listener) _unfollow();
        onDone?.call();
      }),
    );
  }

  @override
  void dispose() {
    widget.controller?._detach();
    _controller.dispose();
    super.dispose();
  }

  Widget _thumb(double thumb) {
    Widget face(bool showFocus) => FxFocusRing(
      visible: showFocus,
      color: widget.thumbColor,
      circle: true,
      child: Container(
        width: thumb,
        height: thumb,
        decoration: BoxDecoration(
          color: widget.thumbColor,
          shape: BoxShape.circle,
        ),
        child: CustomPaint(
          painter: _ThumbPainter(
            confirmed: _confirmed,
            color: widget.trackColor,
            mirrored: _rtl,
          ),
        ),
      ),
    );
    final Widget body = widget.confirmActionLabel == null
        ? face(false)
        : FxFocusableControl(
            enabled: !_locked,
            onActivate: _confirmNow,
            builder: (context, showFocus) => face(showFocus),
          );
    return GestureDetector(
      onHorizontalDragUpdate: _update,
      onHorizontalDragEnd: _end,
      child: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    final actionLabel = widget.confirmActionLabel;
    return Semantics(
      button: true,
      enabled: widget.enabled && !_confirmed,
      label: 'Slide to confirm',
      customSemanticsActions: actionLabel == null || _locked
          ? null
          : {CustomSemanticsAction(label: actionLabel): _confirmNow},
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final thumb = widget.height - 8;
            _max = constraints.maxWidth - thumb - 8;
            // Re-fit the thumb when the track is resized: a confirmed thumb
            // stays at the (new) end, a dragged one within the track.
            final x = _max <= 0
                ? 0.0
                : _confirmed
                ? _max
                : _x.clamp(0.0, _max);
            final progress = _max <= 0 ? 0.0 : (x / _max).clamp(0.0, 1.0);
            final fill = widget.fillColor;
            Widget track = Container(
              height: widget.height,
              decoration: BoxDecoration(
                color: widget.trackColor,
                borderRadius: .circular(widget.borderRadius),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (fill != null)
                    PositionedDirectional(
                      start: 0,
                      top: 0,
                      bottom: 0,
                      width: x + thumb + 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: fill,
                          borderRadius: .circular(widget.borderRadius),
                        ),
                      ),
                    ),
                  Opacity(
                    opacity: 1 - progress,
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        color: widget.textColor,
                        fontWeight: FontWeight.w600,
                      ),
                      child: widget.label,
                    ),
                  ),
                  PositionedDirectional(
                    start: 4 + x,
                    top: 4,
                    child: _thumb(thumb),
                  ),
                ],
              ),
            );
            if (widget.hintOnTap) {
              track = RawGestureDetector(
                excludeFromSemantics: true,
                gestures: {
                  TapGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        TapGestureRecognizer
                      >(TapGestureRecognizer.new, (r) => r.onTap = _hint),
                },
                child: track,
              );
            }
            return track;
          },
        ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter({
    required this.confirmed,
    required this.color,
    this.mirrored = false,
  });

  final bool confirmed;
  final Color color;

  /// Whether the chevron points left (right-to-left travel).
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = size.width;
    final h = size.height;
    final path = Path();
    if (confirmed) {
      path
        ..moveTo(w * 0.32, h * 0.52)
        ..lineTo(w * 0.44, h * 0.66)
        ..lineTo(w * 0.7, h * 0.36);
    } else if (mirrored) {
      path
        ..moveTo(w * 0.58, h * 0.34)
        ..lineTo(w * 0.4, h * 0.5)
        ..lineTo(w * 0.58, h * 0.66);
    } else {
      path
        ..moveTo(w * 0.42, h * 0.34)
        ..lineTo(w * 0.6, h * 0.5)
        ..lineTo(w * 0.42, h * 0.66);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ThumbPainter oldDelegate) =>
      oldDelegate.confirmed != confirmed ||
      oldDelegate.color != color ||
      oldDelegate.mirrored != mirrored;
}
