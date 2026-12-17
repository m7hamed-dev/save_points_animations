import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// Drives an [FxScratchCard] from code: reveal it, cover it again, or read how
/// much of it has been scratched.
///
/// ```dart
/// final controller = FxScratchCardController();
/// FxScratchCard(controller: controller, child: prize);
/// controller.reveal(); // later
/// ```
class FxScratchCardController {
  _FxScratchCardState? _state;

  /// Scratches the whole card away in a zigzag, then fades out what is left
  /// (under reduced motion: just the fade). Does nothing once revealed.
  void reveal() => _state?._reveal();

  /// Puts the full cover back and forgets every scratch, so the next scratch
  /// starts from a clean card.
  void reset() => _state?._reset();

  /// The share of the card scratched clear so far, 0 to 1. A spot counts once
  /// however often it is scratched.
  double get clearedFraction => _state?._clearedFraction ?? 0;

  /// Whether the card has been revealed (by scratching past
  /// [FxScratchCard.revealThreshold] or by [reveal]).
  bool get isRevealed => _state?._decided ?? false;
}

/// A scratch-to-reveal card — drag across the cover to erase it and reveal
/// [child] beneath (scratch cards, coupons, spoilers).
///
/// Set [revealThreshold] to clear the rest of the cover automatically once
/// that share of the card has been scratched (checked when the finger
/// lifts), and use a [controller] to reveal or reset from code.
///
/// ```dart
/// FxScratchCard(child: const Text('You won!'));
/// ```
class FxScratchCard extends StatefulWidget {
  const FxScratchCard({
    super.key,
    required this.child,
    this.coverColor = const Color(0xFFB0B0B0),
    this.brushSize = 28,
    this.revealThreshold,
    this.onRevealed,
    this.controller,
    this.fadeDuration = const Duration(milliseconds: 280),
    this.autoScratchDuration = const Duration(milliseconds: 1240),
    this.semanticsLabel,
  }) : assert(
         revealThreshold == null ||
             (revealThreshold > 0 && revealThreshold <= 1),
       );

  final Widget child;
  final Color coverColor;
  final double brushSize;

  /// The share of the card (0 to 1) that must be scratched clear, measured
  /// when the finger lifts, for the rest of the cover to fade away. Null (the
  /// default) never clears it automatically.
  ///
  /// ```dart
  /// FxScratchCard(revealThreshold: 0.46, child: prize);
  /// ```
  final double? revealThreshold;

  /// Called once when the card is revealed — scratched past
  /// [revealThreshold] or revealed by the [controller] — as the rest of the
  /// cover starts to fade. Called again only after a reset.
  ///
  /// ```dart
  /// FxScratchCard(onRevealed: () => claim(coupon), child: prize);
  /// ```
  final VoidCallback? onRevealed;

  /// Reveals or resets the card from code.
  ///
  /// ```dart
  /// FxScratchCard(controller: controller, child: prize);
  /// ```
  final FxScratchCardController? controller;

  /// How long the rest of the cover takes to fade once the card is revealed
  /// (default 280ms; 150ms under reduced motion).
  ///
  /// ```dart
  /// FxScratchCard(fadeDuration: const Duration(milliseconds: 200), child: c);
  /// ```
  final Duration fadeDuration;

  /// How long [FxScratchCardController.reveal]'s zigzag scratch takes
  /// (default 1240ms). Skipped under reduced motion.
  ///
  /// ```dart
  /// FxScratchCard(autoScratchDuration: const Duration(seconds: 1), child: c);
  /// ```
  final Duration autoScratchDuration;

  /// What a screen reader says for the cover before the card is revealed,
  /// such as "Scratch card, use the reveal button". Null (the default) says
  /// nothing.
  ///
  /// ```dart
  /// FxScratchCard(semanticsLabel: 'Scratch card', child: prize);
  /// ```
  final String? semanticsLabel;

  @override
  State<FxScratchCard> createState() => _FxScratchCardState();
}

class _FxScratchCardState extends State<FxScratchCard>
    with TickerProviderStateMixin {
  /// Every scratch, one list of points per stroke.
  final List<List<Offset>> _strokes = [];

  // Bumped whenever a point is added so the painter (via `repaint:`) redraws
  // without rebuilding the whole Stack — which would rebuild widget.child too.
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  /// 0 = full cover, 1 = cover faded away.
  late final AnimationController _fade = AnimationController(vsync: this);

  /// Progress of the zigzag auto-scratch.
  late final AnimationController _auto = AnimationController(vsync: this)
    ..addListener(_autoTick);

  // Minimum distance between consecutive stored points. Skipping closer moves
  // caps the unbounded growth of the strokes (and the per-frame re-pathing
  // cost) while staying dense enough for a smooth stroke at typical brushes.
  static const double _minSpacing = 4;

  /// Side of one cell of the cleared-area mask, in logical pixels.
  static const double _cell = 4;

  Size _size = Size.zero;
  Uint8List _mask = Uint8List(0);
  int _cols = 0;
  int _rows = 0;
  int _cleared = 0;

  /// Revealed (or on its way): scratching is over.
  bool _decided = false;

  List<Offset> _zigzag = const [];
  double _zigzagLength = 0;
  double _autoDone = 0;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(covariant FxScratchCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
    if (oldWidget.brushSize != widget.brushSize) _remask();
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _revision.dispose();
    _fade.dispose();
    _auto.dispose();
    super.dispose();
  }

  bool get _scratched => _strokes.isNotEmpty;

  double get _clearedFraction => _mask.isEmpty ? 0 : _cleared / _mask.length;

  // ── Mask ──────────────────────────────────────────────────────────────

  void _resize(Size size) {
    if (size == _size) return;
    _size = size;
    _remask();
  }

  void _remask() {
    _cols = (_size.width / _cell).ceil();
    _rows = (_size.height / _cell).ceil();
    _mask = Uint8List(_cols * _rows);
    _cleared = 0;
    for (final stroke in _strokes) {
      for (var i = 0; i < stroke.length; i++) {
        _markSegment(i == 0 ? stroke[i] : stroke[i - 1], stroke[i]);
      }
    }
  }

  /// Marks every mask cell whose center the brush covers along [a]–[b].
  void _markSegment(Offset a, Offset b) {
    if (_mask.isEmpty) return;
    final r = widget.brushSize / 2;
    final ab = b - a;
    final len2 = ab.distanceSquared;
    final c0 = ((a.dx < b.dx ? a.dx : b.dx) - r) ~/ _cell;
    final c1 = ((a.dx > b.dx ? a.dx : b.dx) + r) ~/ _cell;
    final r0 = ((a.dy < b.dy ? a.dy : b.dy) - r) ~/ _cell;
    final r1 = ((a.dy > b.dy ? a.dy : b.dy) + r) ~/ _cell;
    for (var row = r0 < 0 ? 0 : r0; row <= r1 && row < _rows; row++) {
      for (var col = c0 < 0 ? 0 : c0; col <= c1 && col < _cols; col++) {
        final i = row * _cols + col;
        if (_mask[i] == 1) continue;
        final p = Offset((col + 0.5) * _cell, (row + 0.5) * _cell);
        var t = len2 == 0
            ? 0.0
            : ((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2;
        t = t.clamp(0.0, 1.0);
        if ((p - (a + ab * t)).distanceSquared <= r * r) {
          _mask[i] = 1;
          _cleared++;
        }
      }
    }
  }

  // ── Scratching ────────────────────────────────────────────────────────

  void _startStroke(Offset p) {
    if (_decided) return;
    final first = !_scratched;
    _strokes.add([p]);
    _markSegment(p, p);
    // First scratch: expose the (now partly revealed) child to semantics.
    if (first && widget.revealThreshold == null) setState(() {});
    _revision.value++;
  }

  void _add(Offset p) {
    if (_decided) return;
    if (_strokes.isEmpty) return _startStroke(p);
    final stroke = _strokes.last;
    final last = stroke.last;
    if ((p - last).distanceSquared < _minSpacing * _minSpacing) return;
    stroke.add(p);
    _markSegment(last, p);
    _revision.value++;
  }

  void _endStroke() {
    final threshold = widget.revealThreshold;
    if (_decided || threshold == null) return;
    if (_clearedFraction > threshold) _decide();
  }

  // ── Reveal and reset ──────────────────────────────────────────────────

  bool get _reduceMotion => fxReduceMotion(context);

  /// The card counts as revealed: fade the rest of the cover away.
  void _decide() {
    if (_decided) return;
    _auto.stop();
    setState(() => _decided = true);
    _fade.animateTo(
      1,
      duration: _reduceMotion
          ? const Duration(milliseconds: 150)
          : widget.fadeDuration,
      curve: FxCurves.smoothStep,
    );
    widget.onRevealed?.call();
  }

  void _reveal() {
    if (_decided || _auto.isAnimating) return;
    if (_reduceMotion || _size.isEmpty) return _decide();
    _zigzag = _zigzagPath(_size);
    _zigzagLength = 0;
    for (var i = 1; i < _zigzag.length; i++) {
      _zigzagLength += (_zigzag[i] - _zigzag[i - 1]).distance;
    }
    _autoDone = 0;
    _strokes.add([_zigzag.first]);
    _markSegment(_zigzag.first, _zigzag.first);
    if (widget.revealThreshold == null && _strokes.length == 1) {
      setState(() {});
    }
    _auto.duration = widget.autoScratchDuration;
    _auto.forward(from: 0).whenCompleteOrCancel(() {
      if (mounted && _auto.value >= 1) _decide();
    });
  }

  /// Five rows back and forth, starting at the reading-start side.
  List<Offset> _zigzagPath(Size size) {
    const rows = 5;
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final inset = widget.brushSize / 2;
    final from = rtl ? size.width - inset : inset;
    final to = rtl ? inset : size.width - inset;
    return [
      for (var k = 0; k < rows; k++) ...[
        Offset(k.isEven ? from : to, size.height * (k + 0.5) / rows),
        Offset(k.isEven ? to : from, size.height * (k + 0.5) / rows),
      ],
    ];
  }

  void _autoTick() {
    if (_zigzag.isEmpty || _strokes.isEmpty) return;
    final target = _auto.value * _zigzagLength;
    final stroke = _strokes.last;
    var walked = 0.0;
    for (var i = 1; i < _zigzag.length; i++) {
      final a = _zigzag[i - 1];
      final b = _zigzag[i];
      final seg = (b - a).distance;
      final segEnd = walked + seg;
      if (segEnd > _autoDone && walked < target) {
        final upTo = target < segEnd ? target : segEnd;
        final p = seg == 0 ? b : Offset.lerp(a, b, (upTo - walked) / seg)!;
        final last = stroke.last;
        stroke.add(p);
        _markSegment(last, p);
      }
      walked = segEnd;
    }
    _autoDone = target;
    _revision.value++;
  }

  void _reset() {
    _auto.stop();
    _fade.stop();
    _zigzag = const [];
    setState(() {
      _strokes.clear();
      _decided = false;
      _fade.value = 0;
      _remask();
    });
    _revision.value++;
  }

  @override
  Widget build(BuildContext context) {
    final hideChild = widget.revealThreshold == null ? !_scratched : !_decided;
    final Widget paint = LayoutBuilder(
      builder: (context, constraints) {
        _resize(constraints.biggest);
        return CustomPaint(
          painter: _ScratchPainter(
            strokes: _strokes,
            coverColor: widget.coverColor,
            brushSize: widget.brushSize,
            fade: _fade,
            repaint: Listenable.merge([_revision, _fade]),
          ),
        );
      },
    );
    final label = widget.semanticsLabel;
    final cover = Positioned.fill(
      child: label != null && !_decided
          ? Semantics(container: true, label: label, child: paint)
          : paint,
    );
    return GestureDetector(
      onPanStart: (d) => _startStroke(d.localPosition),
      onPanUpdate: (d) => _add(d.localPosition),
      onPanEnd: (_) => _endStroke(),
      onPanCancel: _endStroke,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          // Fully covered content is hidden from screen readers too, so the
          // prize isn't announced before the user starts scratching.
          ExcludeSemantics(excluding: hideChild, child: widget.child),
          cover,
        ],
      ),
    );
  }
}

class _ScratchPainter extends CustomPainter {
  _ScratchPainter({
    required this.strokes,
    required this.coverColor,
    required this.brushSize,
    required this.fade,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final List<List<Offset>> strokes;
  final Color coverColor;
  final double brushSize;
  final Animation<double> fade;

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = 1 - fade.value;
    if (opacity <= 0) return;
    final rect = Offset.zero & size;
    canvas.saveLayer(
      rect,
      Paint()..color = const Color(0xFF000000).withValues(alpha: opacity),
    );
    canvas.drawRect(rect, Paint()..color = coverColor);

    final erase = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = brushSize;
    final dot = Paint()..blendMode = BlendMode.clear;
    for (final points in strokes) {
      if (points.isEmpty) continue;
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas
        ..drawPath(path, erase)
        ..drawCircle(points.first, brushSize / 2, dot)
        ..drawCircle(points.last, brushSize / 2, dot);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScratchPainter oldDelegate) =>
      oldDelegate.strokes != strokes ||
      oldDelegate.coverColor != coverColor ||
      oldDelegate.brushSize != brushSize;
}
