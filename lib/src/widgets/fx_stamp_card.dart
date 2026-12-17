import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// A loyalty card whose empty slots are stamped with a falling wooden stamp
/// and a round ink mark.
///
/// The app owns which slots are [stamped]. Tapping an empty slot (or pressing
/// Enter on it) drops a stamp from above that straightens as it nears the
/// paper. At [impactAt] the stamp head squashes, the card dips 2 px, the ink
/// mark appears — tilted by a fixed per-slot angle — and [onStamp] is called:
/// **once per slot, at the moment of impact**, not at the tap. The stamp then
/// lifts and fades, gone at [duration]. A slot that is stamped, or already
/// being stamped, ignores taps; different slots may be stamped in parallel.
/// When the stamp that fills the last slot lands, [onCompleted] follows
/// [onStamp].
///
/// Under reduced motion there is no falling stamp: the mark fades in and
/// [onStamp] is called right away.
///
/// ```dart
/// FxStampCard(
///   stamped: stamped,
///   onStamp: (i) => setState(() => stamped = {...stamped, i}),
///   onCompleted: () => setState(() => reward = true),
/// );
/// ```
class FxStampCard extends StatefulWidget {
  /// Creates a stamp card with [slots] slots.
  ///
  /// ```dart
  /// FxStampCard(stamped: const {0, 1, 2}, onStamp: print);
  /// ```
  const FxStampCard({
    super.key,
    required this.stamped,
    required this.onStamp,
    this.onCompleted,
    this.slots = 6,
    this.columns = 3,
    this.slotSize = 56,
    this.impactAt = const Duration(milliseconds: 382),
    this.duration = const Duration(milliseconds: 800),
    this.inkColor = const Color(0xFFB23A48),
    this.slotColor = const Color(0x22000000),
    this.slotSemanticsLabel,
  }) : assert(slots > 0),
       assert(columns > 0),
       assert(impactAt < duration);

  /// The stamped slot indexes (0-based), owned by the app.
  ///
  /// ```dart
  /// FxStampCard(stamped: const {0, 1, 2}, onStamp: print);
  /// ```
  final Set<int> stamped;

  /// Called with a slot's index at the moment its stamp hits the paper —
  /// the commit. Add the index to [stamped] in response.
  ///
  /// ```dart
  /// FxStampCard(stamped: s, onStamp: (i) => setState(() => s = {...s, i}));
  /// ```
  final ValueChanged<int> onStamp;

  /// Called right after the [onStamp] that fills the last empty slot.
  ///
  /// ```dart
  /// FxStampCard(stamped: s, onStamp: add, onCompleted: () => debugPrint('free coffee'));
  /// ```
  final VoidCallback? onCompleted;

  /// How many slots the card has.
  ///
  /// ```dart
  /// FxStampCard(stamped: const {}, onStamp: print, slots: 8, columns: 4);
  /// ```
  final int slots;

  /// Slots per row. Rows follow the reading direction.
  ///
  /// ```dart
  /// FxStampCard(stamped: const {}, onStamp: print, columns: 2);
  /// ```
  final int columns;

  /// Each slot's diameter, in logical pixels (it does not scale with text).
  ///
  /// ```dart
  /// FxStampCard(stamped: const {}, onStamp: print, slotSize: 48);
  /// ```
  final double slotSize;

  /// When, after the tap, the stamp hits the paper and [onStamp] fires.
  ///
  /// ```dart
  /// FxStampCard(stamped: const {}, onStamp: print, impactAt: const Duration(milliseconds: 300));
  /// ```
  final Duration impactAt;

  /// The whole stamp animation; the stamp is gone at its end.
  ///
  /// ```dart
  /// FxStampCard(stamped: const {}, onStamp: print, duration: const Duration(milliseconds: 700));
  /// ```
  final Duration duration;

  /// The ink mark's colour (use a lighter ink on dark backgrounds).
  ///
  /// ```dart
  /// FxStampCard(stamped: const {}, onStamp: print, inkColor: const Color(0xFFFF8A80));
  /// ```
  final Color inkColor;

  /// The empty slot's outline colour.
  ///
  /// ```dart
  /// FxStampCard(stamped: const {}, onStamp: print, slotColor: const Color(0x33FFFFFF));
  /// ```
  final Color slotColor;

  /// Screen-reader label of slot `index` (0-based); `stamped` tells whether
  /// it already has its mark. Defaults to "Stamp slot N" / "Stamped".
  ///
  /// ```dart
  /// FxStampCard(
  ///   stamped: const {},
  ///   onStamp: print,
  ///   slotSemanticsLabel: (i, done) => done ? 'مختومة' : 'اختم الخانة ${i + 1}',
  /// );
  /// ```
  final String Function(int index, bool stamped)? slotSemanticsLabel;

  /// The fixed tilt of slot [index]'s ink mark, in degrees (−10…10): a
  /// deterministic hash, so it never changes between rebuilds.
  ///
  /// ```dart
  /// final degrees = FxStampCard.inkTiltDegrees(4);
  /// ```
  static int inkTiltDegrees(int index) {
    var h = (index + 1) * 0x9E3779B1;
    h = (h ^ (h >> 15)) & 0x7fffffff;
    return h % 21 - 10;
  }

  @override
  State<FxStampCard> createState() => FxStampCardState();
}

/// The state of an [FxStampCard]; reach it through a `GlobalKey` to stamp a
/// slot from code (e.g. a demo's play button).
///
/// ```dart
/// final key = GlobalKey<FxStampCardState>();
/// // ...
/// key.currentState?.stamp(4);
/// ```

class FxStampCardState extends State<FxStampCard>
    with SingleTickerProviderStateMixin {
  static const double _gap = 14;
  static const double _nudge = 2;

  late final Ticker _ticker = createTicker(_onTick);
  final ValueNotifier<Duration> _now = ValueNotifier<Duration>(Duration.zero);

  /// Slots being stamped → when their stamp started (null until the next
  /// tick).
  final Map<int, Duration?> _starts = {};

  /// Slots committed by this card whose index the app has not echoed back
  /// into [FxStampCard.stamped] yet.
  final Set<int> _committed = {};
  bool _completionSent = false;

  @override
  void didUpdateWidget(FxStampCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _committed.removeWhere(widget.stamped.contains);
    if (widget.stamped.length < oldWidget.stamped.length) {
      // A new card: forget what was committed on the old one.
      _committed.clear();
      _completionSent = false;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _now.dispose();
    // Leaving before impact still stamps: the intent was clear. Report it
    // after the tree is unlocked.
    final pending = [
      for (final i in _starts.keys)
        if (!_isMarked(i)) i,
    ];
    if (pending.isNotEmpty) {
      final onStamp = widget.onStamp;
      scheduleMicrotask(() => pending.forEach(onStamp));
    }
    super.dispose();
  }

  bool _isMarked(int i) => widget.stamped.contains(i) || _committed.contains(i);

  void _commit(int i) {
    if (_isMarked(i)) return;
    _committed.add(i);
    widget.onStamp(i);
    final filled = {...widget.stamped, ..._committed}.length;
    if (filled >= widget.slots && !_completionSent) {
      _completionSent = true;
      widget.onCompleted?.call();
    }
    if (mounted) setState(() {});
  }

  /// Stamps slot [index] exactly as a tap on it would: ignored if it is
  /// stamped or already being stamped, or out of range.
  ///
  /// ```dart
  /// key.currentState?.stamp(3);
  /// ```
  void stamp(int index) {
    if (index < 0 || index >= widget.slots) return;
    _tap(index);
  }

  void _tap(int i) {
    if (_isMarked(i) || _starts.containsKey(i)) return;
    if (fxReduceMotion(context)) {
      _commit(i);
      return;
    }
    setState(() => _starts[i] = null);
    if (!_ticker.isActive) {
      _now.value = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    _now.value = elapsed;
    final done = <int>[];
    for (final i in _starts.keys.toList()) {
      final start = _starts[i] ??= elapsed;
      final t = elapsed - start;
      if (t >= widget.impactAt) _commit(i);
      if (t >= widget.duration) done.add(i);
    }
    if (done.isNotEmpty) setState(() => done.forEach(_starts.remove));
    if (_starts.isEmpty) _ticker.stop();
  }

  Offset _slotOrigin(int i, double width, bool rtl) {
    final cols = math.min(widget.columns, widget.slots);
    final row = i ~/ cols, col = i % cols;
    final x = col * (widget.slotSize + _gap);
    return Offset(
      rtl ? width - x - widget.slotSize : x,
      row * (widget.slotSize + _gap),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final reduce = fxReduceMotion(context);
    final cols = math.min(widget.columns, widget.slots);
    final rows = (widget.slots / cols).ceil();
    final width = cols * widget.slotSize + (cols - 1) * _gap;
    final height = rows * widget.slotSize + (rows - 1) * _gap;
    final grid = SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          for (var i = 0; i < widget.slots; i++)
            Positioned(
              left: _slotOrigin(i, width, rtl).dx,
              top: _slotOrigin(i, width, rtl).dy,
              width: widget.slotSize,
              height: widget.slotSize,
              child: _slot(i, reduce),
            ),
        ],
      ),
    );
    // The same tree shape with or without stamps in flight, so the slots
    // keep their state (focus) when a stamp starts or ends.
    return ValueListenableBuilder<Duration>(
      valueListenable: _now,
      child: grid,
      builder: (context, now, child) {
        var dip = 0.0;
        final stamps = <Widget>[];
        for (final entry in _starts.entries) {
          final t = now - (entry.value ?? now);
          dip = math.max(dip, _dipAt(t));
          final o = _slotOrigin(entry.key, width, rtl);
          stamps.add(
            Positioned(
              left: o.dx,
              top: o.dy,
              width: widget.slotSize,
              height: widget.slotSize,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _StampPainter(
                    t: t,
                    impactAt: widget.impactAt,
                    duration: widget.duration,
                    slotSize: widget.slotSize,
                  ),
                ),
              ),
            ),
          );
        }
        return Transform.translate(
          offset: Offset(0, dip),
          child: Stack(clipBehavior: Clip.none, children: [child!, ...stamps]),
        );
      },
    );
  }

  /// The card's 2 px dip right after an impact, back by +90 ms.
  double _dipAt(Duration t) {
    const back = Duration(milliseconds: 90);
    final since = t - widget.impactAt;
    if (since.isNegative || since >= back) return 0;
    final u = since.inMicroseconds / back.inMicroseconds;
    return _nudge * math.sin(math.pi * u);
  }

  Widget _slot(int i, bool reduce) {
    final marked = _isMarked(i);
    final busy = _starts.containsKey(i);
    final label =
        widget.slotSemanticsLabel?.call(i, marked) ??
        (marked ? 'Stamped' : 'Stamp slot ${i + 1}');
    Widget mark = CustomPaint(
      painter: _SlotPainter(
        marked: marked,
        ink: widget.inkColor,
        outline: widget.slotColor,
        tilt: FxStampCard.inkTiltDegrees(i) * math.pi / 180,
      ),
      child: const SizedBox.expand(),
    );
    if (reduce && marked) {
      mark = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 150),
        curve: FxCurves.smoothStep,
        child: mark,
        builder: (context, v, child) => Opacity(opacity: v, child: child),
      );
    }
    final enabled = !marked && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: FxFocusableControl(
        enabled: enabled,
        onActivate: () => _tap(i),
        builder: (context, showFocus) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => _tap(i) : null,
          child: FxFocusRing(
            visible: showFocus,
            color: widget.inkColor,
            circle: true,
            child: mark,
          ),
        ),
      ),
    );
  }
}

class _SlotPainter extends CustomPainter {
  _SlotPainter({
    required this.marked,
    required this.ink,
    required this.outline,
    required this.tilt,
  });

  final bool marked;
  final Color ink;
  final Color outline;
  final double tilt;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = outline,
    );
    if (!marked) return;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(tilt);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = ink.withValues(alpha: ink.a * 0.9);
    canvas.drawCircle(Offset.zero, r * 0.82, ring..strokeWidth = r * 0.12);
    canvas.drawCircle(Offset.zero, r * 0.6, ring..strokeWidth = r * 0.05);
    // A coffee bean: an oval with a slanted groove.
    final fill = Paint()..color = ink.withValues(alpha: ink.a * 0.85);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.62, height: r * 0.86),
      fill,
    );
    canvas.drawLine(
      Offset(-r * 0.08, -r * 0.36),
      Offset(r * 0.08, r * 0.36),
      Paint()
        ..strokeWidth = r * 0.07
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.7),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SlotPainter old) =>
      old.marked != marked ||
      old.ink != ink ||
      old.outline != outline ||
      old.tilt != tilt;
}

/// The wooden stamp at time [t] since its tap: drops and straightens until
/// [impactAt], squashes on impact, then lifts and fades out by [duration].
class _StampPainter extends CustomPainter {
  _StampPainter({
    required this.t,
    required this.impactAt,
    required this.duration,
    required this.slotSize,
  });

  final Duration t;
  final Duration impactAt;
  final Duration duration;
  final double slotSize;

  static const double _startTilt = 12 * math.pi / 180;
  static const double _squash = 0.92;

  @override
  void paint(Canvas canvas, Size size) {
    final us = t.inMicroseconds.toDouble();
    final impact = impactAt.inMicroseconds.toDouble();
    final total = duration.inMicroseconds.toDouble();
    final dropHeight = slotSize * 1.3;
    double lift, angle, opacity = 1, squash = 1;
    if (us < impact) {
      final u = FxCurves.glide.transform((us / impact).clamp(0.0, 1.0));
      lift = dropHeight * (1 - u);
      // Straightens late, as it nears the paper.
      angle = _startTilt * (1 - u * u);
    } else {
      final u = ((us - impact) / (total - impact)).clamp(0.0, 1.0);
      angle = 0;
      lift = dropHeight * 0.7 * FxCurves.smoothStep.transform(u);
      opacity = 1 - FxCurves.smoothStep.transform(u);
      // The head squashes for the first ~70 ms after impact.
      final k = ((us - impact) / 70000).clamp(0.0, 1.0);
      squash = _squash + (1 - _squash) * k;
    }
    if (opacity <= 0) return;
    // The head's bottom rests on the slot's centre at impact; the stamp is
    // painted above the slot, outside this painter's bounds.
    final headW = slotSize * 0.92;
    final headH = slotSize * 0.28;
    final bottom = size.center(Offset.zero);
    canvas.save();
    canvas.translate(bottom.dx, bottom.dy - lift);
    canvas.rotate(angle);
    canvas.scale(1, squash);
    final alpha = opacity.clamp(0.0, 1.0);
    final wood = Paint()
      ..color = const Color(0xFF8D5A35).withValues(alpha: alpha);
    final woodDark = Paint()
      ..color = const Color(0xFF5D3A1F).withValues(alpha: alpha);
    final rubber = Paint()
      ..color = const Color(0xFF3A2A22).withValues(alpha: alpha);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-headW / 2, -headH * 0.35, headW, headH * 0.35),
        const Radius.circular(3),
      ),
      rubber,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-headW / 2, -headH, headW, headH * 0.7),
        const Radius.circular(4),
      ),
      wood,
    );
    final neckW = slotSize * 0.22;
    canvas.drawRect(
      Rect.fromLTWH(
        -neckW / 2,
        -headH - slotSize * 0.32,
        neckW,
        slotSize * 0.32,
      ),
      woodDark,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, -headH - slotSize * 0.46),
        width: slotSize * 0.46,
        height: slotSize * 0.32,
      ),
      wood,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StampPainter old) =>
      old.t != t || old.slotSize != slotSize;
}
