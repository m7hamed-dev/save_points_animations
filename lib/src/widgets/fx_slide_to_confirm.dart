import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Re-arm an [FxSlideToConfirm] after it has confirmed, via
/// [FxSlideToConfirm.controller].
class FxSlideToConfirmController {
  VoidCallback? _reset;

  void _attach(VoidCallback reset) => _reset = reset;

  void _detach() => _reset = null;

  /// Spring the thumb back to the start and re-enable dragging.
  void reset() => _reset?.call();
}

/// A "slide to confirm / unlock" control — drag the thumb to the end to fire
/// [onConfirmed]; release early and it springs back.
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
  });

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

  @override
  State<FxSlideToConfirm> createState() => _FxSlideToConfirmState();
}

class _FxSlideToConfirmState extends State<FxSlideToConfirm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _x = 0;
  double _max = 1;
  bool _confirmed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    widget.controller?._attach(_reset);
  }

  @override
  void didUpdateWidget(covariant FxSlideToConfirm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach();
      widget.controller?._attach(_reset);
    }
  }

  void _reset() {
    _confirmed = false;
    _animateTo(0);
  }

  void _update(DragUpdateDetails d) {
    if (_confirmed || !widget.enabled) return;
    _controller.stop();
    _unfollow();
    setState(() => _x = (_x + (d.primaryDelta ?? 0)).clamp(0.0, _max));
  }

  void _end(DragEndDetails d) {
    if (_confirmed || !widget.enabled) return;
    if (_x >= _max * 0.9) {
      _animateTo(
        _max,
        onDone: () {
          setState(() => _confirmed = true);
          HapticFeedback.mediumImpact();
          widget.onConfirmed();
        },
      );
    } else {
      _animateTo(0);
    }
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

  void _animateTo(double target, {VoidCallback? onDone}) {
    _unfollow();
    // A chained CurveTween (unlike a CurvedAnimation) registers nothing on
    // the controller that would need disposing.
    final anim = _controller.drive(
      Tween<double>(
        begin: _x,
        end: target,
      ).chain(CurveTween(curve: Curves.easeOut)),
    );
    void listener() => setState(() => _x = anim.value);
    _follow = listener;
    _controller.addListener(listener);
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

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.enabled && !_confirmed,
      label: 'Slide to confirm',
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
            return Container(
              height: widget.height,
              decoration: BoxDecoration(
                color: widget.trackColor,
                borderRadius: .circular(widget.borderRadius),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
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
                  Positioned(
                    left: 4 + x,
                    top: 4,
                    child: GestureDetector(
                      onHorizontalDragUpdate: _update,
                      onHorizontalDragEnd: _end,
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
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter({required this.confirmed, required this.color});

  final bool confirmed;
  final Color color;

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
      oldDelegate.confirmed != confirmed || oldDelegate.color != color;
}
