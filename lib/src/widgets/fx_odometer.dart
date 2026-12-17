import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// A rolling-digit number display — each digit scrolls vertically to its new
/// value when [value] changes (odometer / slot-machine style).
///
/// ```dart
/// FxOdometer(value: score);
/// ```
///
/// With [directionFromTotal] only the digits that changed move, each in a
/// window one line tall: when the number grows the old digit leaves upward
/// and the new one enters from below; when it shrinks they go the other
/// way. [digitStagger] delays each place by its position from the ones
/// digit. A change mid-roll continues from where each digit is drawn. The
/// digits always read left-to-right, the window follows the real line
/// height (large text included), and screen readers hear the whole number
/// once. Under reduced motion a changed digit cross-fades (150 ms).
///
/// ```dart
/// FxOdometer(
///   value: total,
///   directionFromTotal: true,
///   digitStagger: const Duration(milliseconds: 30),
///   duration: const Duration(milliseconds: 465),
///   curve: FxCurves.glide,
/// );
/// ```
class FxOdometer extends StatelessWidget {
  const FxOdometer({
    super.key,
    required this.value,
    this.textStyle = const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
    this.duration = const Duration(milliseconds: 600),
    this.curve = Curves.easeOutCubic,
    this.digitStagger = Duration.zero,
    this.directionFromTotal = false,
    this.semanticsLabel,
  });

  final int value;
  final TextStyle textStyle;
  final Duration duration;
  final Curve curve;

  /// Extra delay per place, counted from the ones digit (ones start at 0,
  /// tens after one stagger, hundreds after two...).
  final Duration digitStagger;

  /// Whether changed digits roll one step in the direction of the whole
  /// number's change (up when it grows, down when it shrinks), leaving
  /// unchanged digits still. See the class docs.
  final bool directionFromTotal;

  /// What screen readers hear instead of the digits. With
  /// [directionFromTotal] it defaults to the number itself.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    if (directionFromTotal) {
      return _RollingOdometer(
        value: value,
        style: textStyle,
        duration: duration,
        curve: curve,
        stagger: digitStagger,
        semanticsLabel: semanticsLabel ?? '$value',
      );
    }
    final odometer = _build(context);
    final label = semanticsLabel;
    if (label == null) return odometer;
    return Semantics(label: label, excludeSemantics: true, child: odometer);
  }

  Widget _build(BuildContext context) {
    final fontSize = textStyle.fontSize ?? 26;
    final height = fontSize * 1.25;
    final width = fontSize * 0.62;
    final chars = value.toString().split('');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Keyed by place value (counted from the right), so when the number
        // gains or loses a digit each place keeps rolling from its own old
        // digit instead of inheriting its left neighbour's.
        for (var i = 0; i < chars.length; i++)
          if (_isDigit(chars[i]))
            _OdometerDigit(
              key: ValueKey<int>(chars.length - i),
              digit: int.parse(chars[i]),
              height: height,
              width: width,
              style: textStyle,
              duration: duration + digitStagger * (chars.length - 1 - i),
              curve: _staggered(digitStagger * (chars.length - 1 - i)),
            )
          else
            Text(
              chars[i],
              key: ValueKey<int>(chars.length - i),
              style: textStyle,
            ),
      ],
    );
  }

  /// [curve], held back by [delay] within a `duration + delay` run.
  Curve _staggered(Duration delay) {
    if (delay <= Duration.zero) return curve;
    final total = (duration + delay).inMicroseconds;
    return Interval(delay.inMicroseconds / total, 1, curve: curve);
  }
}

bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;

class _RollingOdometer extends StatefulWidget {
  const _RollingOdometer({
    required this.value,
    required this.style,
    required this.duration,
    required this.curve,
    required this.stagger,
    required this.semanticsLabel,
  });

  final int value;
  final TextStyle style;
  final Duration duration;
  final Curve curve;
  final Duration stagger;
  final String semanticsLabel;

  @override
  State<_RollingOdometer> createState() => _RollingOdometerState();
}

class _RollingOdometerState extends State<_RollingOdometer> {
  int _direction = 1;

  @override
  void didUpdateWidget(_RollingOdometer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _direction = widget.value > oldWidget.value ? 1 : -1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scaler =
        MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    var width = 0.0;
    var height = 0.0;
    for (var d = 0; d < 10; d++) {
      final painter = TextPainter(
        text: TextSpan(text: '$d', style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      width = math.max(width, painter.width);
      height = math.max(height, painter.height);
      painter.dispose();
    }
    width = width.ceilToDouble();
    height = height.ceilToDouble();
    final chars = widget.value.toString().split('');
    return Semantics(
      label: widget.semanticsLabel,
      excludeSemantics: true,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < chars.length; i++)
              if (_isDigit(chars[i]))
                _RollingDigit(
                  key: ValueKey<int>(chars.length - i),
                  digit: int.parse(chars[i]),
                  direction: _direction,
                  delay: widget.stagger * (chars.length - 1 - i),
                  duration: widget.duration,
                  curve: widget.curve,
                  width: width,
                  height: height,
                  style: style,
                )
              else
                Text(
                  chars[i],
                  key: ValueKey<int>(chars.length - i),
                  style: style,
                ),
          ],
        ),
      ),
    );
  }
}

/// One place of a [_RollingOdometer]: a one-line window over a short tape of
/// glyphs. Position `p` on the tape is drawn at the window's top; a roll
/// moves `p` toward the target glyph's slot.
class _RollingDigit extends StatefulWidget {
  const _RollingDigit({
    super.key,
    required this.digit,
    required this.direction,
    required this.delay,
    required this.duration,
    required this.curve,
    required this.width,
    required this.height,
    required this.style,
  });

  final int digit;
  final int direction;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final double width;
  final double height;
  final TextStyle style;

  @override
  State<_RollingDigit> createState() => _RollingDigitState();
}

class _RollingDigitState extends State<_RollingDigit>
    with SingleTickerProviderStateMixin, FxMotionAware {
  static const Duration _lightFade = Duration(milliseconds: 150);

  late final AnimationController _controller = AnimationController(vsync: this);

  // Tape slot → glyph.
  late Map<int, int> _tape = {0: widget.digit};
  double _start = 0;
  double _target = 0;
  Duration _delay = Duration.zero;
  Duration _run = Duration.zero;

  // Reduced motion: the glyph fading out.
  int? _fadingFrom;

  double get _progress {
    if (!_controller.isAnimating && _controller.value >= 1) return 1;
    final total = (_delay + _run).inMicroseconds;
    if (total <= 0) return 1;
    final elapsed = _controller.value * total;
    final run = _run.inMicroseconds;
    if (run <= 0) return elapsed >= _delay.inMicroseconds ? 1 : 0;
    return ((elapsed - _delay.inMicroseconds) / run).clamp(0.0, 1.0);
  }

  double get _position {
    final t = widget.curve.transform(_progress);
    return _start + (_target - _start) * t;
  }

  @override
  void didUpdateWidget(_RollingDigit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.digit != oldWidget.digit) _rollTo(widget.digit);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _rollTo(int digit) {
    if (reduceMotion) {
      final p = _position.round();
      _fadingFrom = _tape[p];
      _tape = {0: digit};
      _start = _target = 0;
      _delay = Duration.zero;
      _run = _lightFade;
      _controller
        ..duration = _lightFade
        ..forward(from: 0);
      return;
    }
    _fadingFrom = null;
    final p = _position;
    final low = p.floorToDouble();
    final high = p.ceilToDouble();
    final up = widget.direction >= 0;
    double target;
    if (up) {
      if (high > p && _tape[high.toInt()] == digit) {
        target = high;
      } else {
        target = high + 1;
        if (high == p) target = p + 1;
      }
    } else {
      if (low < p && _tape[low.toInt()] == digit) {
        target = low;
      } else {
        target = low - 1;
        if (low == p) target = p - 1;
      }
    }
    final from = math.min(low, target).toInt();
    final to = math.max(high, target).toInt();
    _tape = {
      for (final e in _tape.entries)
        if (e.key >= from && e.key <= to) e.key: e.value,
      target.toInt(): digit,
    };
    _start = p;
    _target = target;
    _delay = widget.delay;
    _run = widget.duration;
    _controller
      ..duration = _delay + _run
      ..forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final glyphs = {
      for (final e in _tape.entries)
        e.key: SizedBox(
          width: widget.width,
          height: widget.height,
          child: Center(child: Text('${e.value}', style: widget.style)),
        ),
    };
    final fading = _fadingFrom;
    final fadingGlyph = fading == null
        ? null
        : SizedBox(
            width: widget.width,
            height: widget.height,
            child: Center(child: Text('$fading', style: widget.style)),
          );
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            if (fadingGlyph != null) {
              final t = FxCurves.smoothStep.transform(_progress);
              return Stack(
                children: [
                  if (t < 1) Opacity(opacity: 1 - t, child: fadingGlyph),
                  Opacity(opacity: t, child: glyphs[0]),
                ],
              );
            }
            final p = _position;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (final e in glyphs.entries)
                  if ((e.key - p).abs() < 1)
                    Transform.translate(
                      key: ValueKey<int>(e.key),
                      offset: Offset(0, (e.key - p) * widget.height),
                      child: e.value,
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OdometerDigit extends StatelessWidget {
  const _OdometerDigit({
    super.key,
    required this.digit,
    required this.height,
    required this.width,
    required this.style,
    required this.duration,
    required this.curve,
  });

  final int digit;
  final double height;
  final double width;
  final TextStyle style;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRect(
        // The 10-digit strip is taller than the single-digit window, so give
        // it unbounded height (top-aligned) and slide it with the transform;
        // the ClipRect keeps only the active digit visible.
        child: OverflowBox(
          minHeight: 0,
          maxHeight: double.infinity,
          alignment: Alignment.topCenter,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: digit.toDouble()),
            duration: duration,
            curve: curve,
            builder: (context, v, child) => Transform.translate(
              offset: Offset(0, -v * height),
              child: child,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 10; i++)
                  SizedBox(
                    width: width,
                    height: height,
                    child: Center(child: Text('$i', style: style)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
