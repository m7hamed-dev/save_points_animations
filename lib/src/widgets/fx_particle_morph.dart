import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// Glowing dots that spell [from] (e.g. `20%`) and reassemble into [to]
/// (e.g. `SAVE20`).
///
/// Both texts are rendered once off-screen and sampled into dots on a grid
/// fine enough for at least three dots across a stroke; the two sets are
/// balanced to the same count and each particle gets a fixed start and end
/// point (both sets sorted by x, then y). A tap calls [onChanged]; when the
/// app flips [morphed], every particle travels over [duration] — starting
/// within the first [staggerWindow] — along a spiral around the touch point
/// that widens mid-way and closes again, shifting from [fromColor] to
/// [toColor]. Reversing replays the same mapping from the current progress.
/// The samples only change when the size or text does; at rest nothing
/// repaints.
///
/// Until the samples are ready the texts are drawn as plain glyphs, so both
/// rest states are always readable. The texts are announced through
/// [semanticsFrom] / [semanticsTo]; the dots are hidden from screen readers.
/// Under reduced motion the two dotted texts cross-fade.
///
/// ```dart
/// FxParticleMorph(
///   from: '20%',
///   to: 'SAVE20',
///   morphed: revealed,
///   onChanged: (v) => setState(() => revealed = v),
/// );
/// ```
class FxParticleMorph extends StatefulWidget {
  /// Creates a particle morph from [from] to [to].
  ///
  /// ```dart
  /// FxParticleMorph(from: '20%', to: 'SAVE20', morphed: false);
  /// ```
  const FxParticleMorph({
    super.key,
    required this.from,
    required this.to,
    required this.morphed,
    this.onChanged,
    this.style = const TextStyle(fontSize: 72, fontWeight: FontWeight.w900),
    this.duration = const Duration(milliseconds: 1590),
    this.staggerWindow = 0.16,
    this.fromColor = const Color(0xFF7DF3C8),
    this.toColor = const Color(0xFFFFE7A3),
    this.semanticsFrom,
    this.semanticsTo,
  }) : assert(staggerWindow >= 0 && staggerWindow < 1);

  /// The text the dots spell at rest before the morph.
  ///
  /// ```dart
  /// FxParticleMorph(from: '20%', to: 'SAVE20', morphed: false);
  /// ```
  final String from;

  /// The text the dots spell after the morph.
  ///
  /// ```dart
  /// FxParticleMorph(from: '20%', to: 'SAVE20', morphed: true);
  /// ```
  final String to;

  /// Whether the dots spell [to] (`true`) or [from], owned by the app.
  ///
  /// ```dart
  /// FxParticleMorph(from: 'A', to: 'B', morphed: done);
  /// ```
  final bool morphed;

  /// Called with the requested state on a tap (or Enter / Space). `null`
  /// disables interaction.
  ///
  /// ```dart
  /// FxParticleMorph(from: 'A', to: 'B', morphed: m, onChanged: (v) => setState(() => m = v));
  /// ```
  final ValueChanged<bool>? onChanged;

  /// The glyph style sampled into dots; its colour is ignored. The font
  /// follows the ambient text scale and shrinks so the wider text fits.
  ///
  /// ```dart
  /// FxParticleMorph(from: 'A', to: 'B', morphed: false, style: const TextStyle(fontSize: 56));
  /// ```
  final TextStyle style;

  /// How long a full morph takes.
  ///
  /// ```dart
  /// FxParticleMorph(from: 'A', to: 'B', morphed: false, duration: const Duration(seconds: 1));
  /// ```
  final Duration duration;

  /// The share of [duration] over which the particles' start delays are
  /// spread.
  ///
  /// ```dart
  /// FxParticleMorph(from: 'A', to: 'B', morphed: false, staggerWindow: 0.3);
  /// ```
  final double staggerWindow;

  /// The dots' colour at rest on [from].
  ///
  /// ```dart
  /// FxParticleMorph(from: 'A', to: 'B', morphed: false, fromColor: const Color(0xFF80DEEA));
  /// ```
  final Color fromColor;

  /// The dots' colour at rest on [to].
  ///
  /// ```dart
  /// FxParticleMorph(from: 'A', to: 'B', morphed: false, toColor: const Color(0xFFFFD54F));
  /// ```
  final Color toColor;

  /// What screen readers say for [from]; defaults to [from].
  ///
  /// ```dart
  /// FxParticleMorph(from: '20%', to: 'SAVE20', morphed: false, semanticsFrom: 'خصم 20%');
  /// ```
  final String? semanticsFrom;

  /// What screen readers say for [to]; defaults to [to].
  ///
  /// ```dart
  /// FxParticleMorph(from: '20%', to: 'SAVE20', morphed: true, semanticsTo: 'الرمز SAVE20');
  /// ```
  final String? semanticsTo;

  @override
  State<FxParticleMorph> createState() => _FxParticleMorphState();
}

/// The grid points of an RGBA image ([width] × [height]) whose alpha is at
/// least half, sampled every [step] pixels (cell centres).
@visibleForTesting
List<Offset> fxSampleAlphaMask(
  Uint8List rgba,
  int width,
  int height,
  double step,
) {
  final out = <Offset>[];
  for (var y = step / 2; y < height; y += step) {
    final py = y.floor();
    for (var x = step / 2; x < width; x += step) {
      final px = x.floor();
      if (rgba[(py * width + px) * 4 + 3] >= 128) out.add(Offset(x, y));
    }
  }
  return out;
}

/// Pairs two point sets one-to-one: both are sorted by x then y, and the
/// smaller one repeats its points evenly until the counts match.
@visibleForTesting
(List<Offset>, List<Offset>) fxBalanceParticles(
  List<Offset> a,
  List<Offset> b,
) {
  int byXY(Offset p, Offset q) {
    final c = p.dx.compareTo(q.dx);
    return c != 0 ? c : p.dy.compareTo(q.dy);
  }

  final sa = [...a]..sort(byXY);
  final sb = [...b]..sort(byXY);
  final n = math.max(sa.length, sb.length);
  if (sa.isEmpty || sb.isEmpty) return (const [], const []);
  List<Offset> stretch(List<Offset> s) =>
      s.length == n ? s : [for (var i = 0; i < n; i++) s[i * s.length ~/ n]];
  return (stretch(sa), stretch(sb));
}

/// The fixed particle mapping of an [FxParticleMorph]: start and end points
/// and per-particle start delays. Positions are pure functions of progress,
/// so reversing retraces the same paths.
@visibleForTesting
class FxMorphParticles {
  /// Pairs [from] and [to] (see [fxBalanceParticles]).
  FxMorphParticles(
    List<Offset> from,
    List<Offset> to, {
    required this.size,
    required this.dot,
    required double staggerWindow,
  }) : assert(from.length == to.length),
       from = List.unmodifiable(from),
       to = List.unmodifiable(to),
       delays = List.unmodifiable([
         for (var i = 0; i < from.length; i++) staggerWindow * _hash01(i),
       ]);

  /// Start points.
  final List<Offset> from;

  /// [from] as packed x, y pairs, for drawing the rest state.
  late final Float32List fromRaw = _pack(from);

  /// [to] as packed x, y pairs, for drawing the rest state.
  late final Float32List toRaw = _pack(to);

  static Float32List _pack(List<Offset> points) {
    final out = Float32List(points.length * 2);
    for (var i = 0; i < points.length; i++) {
      out[i * 2] = points[i].dx;
      out[i * 2 + 1] = points[i].dy;
    }
    return out;
  }

  /// End points.
  final List<Offset> to;

  /// Start delays, as fractions of the duration.
  final List<double> delays;

  /// The area the points live in.
  final Size size;

  /// The grid step the texts were sampled with (also the dot size).
  final double dot;

  /// How many particles there are.
  int get length => from.length;

  /// The largest sideways swing of a particle's spiral, in logical pixels.
  static const double maxSwing = 40;

  static double _hash01(int i) {
    var h = (i + 1) * 0x45d9f3b;
    h = ((h >> 16) ^ h) * 0x45d9f3b & 0x7fffffff;
    h = (h >> 16) ^ h;
    return (h & 0xffff) / 0x10000;
  }

  /// Particle [i]'s own progress (0…1) at overall progress [t].
  double localProgress(int i, double t) {
    final d = delays[i];
    return ((t - d) / (1 - d)).clamp(0.0, 1.0);
  }

  /// Particle [i]'s position at overall progress [t] for a spiral around
  /// [touch], turning clockwise when [direction] is 1.
  Offset positionAt(int i, double t, Offset touch, double direction) {
    final u = localProgress(i, t);
    final e = FxCurves.glide.transform(u);
    final base = Offset.lerp(from[i], to[i], e)!;
    if (u <= 0 || u >= 1) return base;
    final away = base - touch;
    final len = away.distance;
    final n = len < 1e-6 ? const Offset(1, 0) : away / len;
    final a = 2 * math.pi * u * direction;
    final turned = Offset(
      n.dx * math.cos(a) - n.dy * math.sin(a),
      n.dx * math.sin(a) + n.dy * math.cos(a),
    );
    return base + turned * (maxSwing * math.sin(math.pi * u));
  }
}

class _FxParticleMorphState extends State<FxParticleMorph>
    with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.morphed ? 1 : 0,
  );
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    value: widget.morphed ? 1 : 0,
  );

  FxMorphParticles? _particles;

  /// The laid-out texts for [_layoutKey]; replaced (and disposed) when the
  /// text, style, width or text scale changes.
  (TextPainter, TextPainter, Size)? _layout;
  Object? _layoutKey;
  Object? _sampledKey;
  int _generation = 0;
  Offset? _downAt;
  Offset? _touch;

  @override
  void didUpdateWidget(FxParticleMorph oldWidget) {
    super.didUpdateWidget(oldWidget);
    _c.duration = widget.duration;
    if (oldWidget.morphed == widget.morphed) return;
    final target = widget.morphed ? 1.0 : 0.0;
    if (fxReduceMotion(context)) {
      _c.value = target;
      _fade.animateTo(target, curve: FxCurves.smoothStep);
    } else {
      _fade.value = target;
      if (widget.morphed) {
        _c.forward();
      } else {
        _c.reverse();
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _c.dispose();
    _fade.dispose();
    _disposeLayout();
    super.dispose();
  }

  void _disposeLayout() {
    final l = _layout;
    if (l == null) return;
    l.$1.dispose();
    l.$2.dispose();
    _layout = null;
  }

  void _request(Offset? at) {
    final onChanged = widget.onChanged;
    if (onChanged == null) return;
    _touch = at;
    onChanged(!widget.morphed);
  }

  /// Lays both texts out at a font size that fits [width] (cached).
  (TextPainter, TextPainter, Size) _layoutFor(double width, TextScaler scaler) {
    final key = (
      widget.from,
      widget.to,
      widget.style,
      widget.staggerWindow,
      width,
      scaler,
    );
    if (key == _layoutKey && _layout != null) return _layout!;
    _disposeLayout();
    _layoutKey = key;
    final base = widget.style.fontSize ?? 72;
    TextPainter paint(String text, double size) => TextPainter(
      text: TextSpan(
        text: text,
        style: widget.style.copyWith(
          fontSize: size,
          color: const Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    var size = scaler.scale(base);
    var a = paint(widget.from, size), b = paint(widget.to, size);
    final room = math.max(40.0, width - 32);
    final widest = math.max(a.width, b.width);
    if (widest > room) {
      a.dispose();
      b.dispose();
      size *= room / widest;
      a = paint(widget.from, size);
      b = paint(widget.to, size);
    }
    final box = Size(
      math.max(width, 1),
      (math.max(a.height, b.height) + 16).ceilToDouble(),
    );
    _sample(a, b, box, size, key);
    return _layout = (a, b, box);
  }

  /// Rasterizes both texts once and samples them into particles, off the
  /// build; a newer request or disposal discards the result.
  void _sample(
    TextPainter a,
    TextPainter b,
    Size box,
    double fontSize,
    Object key,
  ) {
    final generation = ++_generation;
    final step = (fontSize * 0.04).clamp(1.5, 4.0);
    final w = box.width.ceil(), h = box.height.ceil();
    ui.Image record(TextPainter tp) {
      final recorder = ui.PictureRecorder();
      tp.paint(
        Canvas(recorder),
        Offset((box.width - tp.width) / 2, (box.height - tp.height) / 2),
      );
      final picture = recorder.endRecording();
      final image = picture.toImageSync(w, h);
      picture.dispose();
      return image;
    }

    Future<List<Offset>> read(ui.Image image) async {
      try {
        final data = await image.toByteData();
        if (data == null) return const [];
        return fxSampleAlphaMask(data.buffer.asUint8List(), w, h, step);
      } finally {
        image.dispose();
      }
    }

    final images = [record(a), record(b)];
    Future.wait([read(images[0]), read(images[1])])
        .then((sets) {
          if (!mounted || generation != _generation) return;
          final (from, to) = fxBalanceParticles(sets[0], sets[1]);
          setState(() {
            _sampledKey = key;
            _particles = from.isEmpty
                ? null
                : FxMorphParticles(
                    from,
                    to,
                    size: box,
                    dot: step,
                    staggerWindow: widget.staggerWindow,
                  );
          });
        })
        .catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final reduce = fxReduceMotion(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 320.0;
        final (a, b, box) = _layoutFor(width, scaler);
        final particles = _sampledKey == _layoutKey ? _particles : null;
        final enabled = widget.onChanged != null;
        final morphed = widget.morphed;
        return Semantics(
          button: enabled,
          label: morphed
              ? (widget.semanticsTo ?? widget.to)
              : (widget.semanticsFrom ?? widget.from),
          excludeSemantics: true,
          child: FxFocusableControl(
            enabled: enabled,
            onActivate: () => _request(null),
            builder: (context, showFocus) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: enabled ? (d) => _downAt = d.localPosition : null,
              onTap: enabled ? () => _request(_downAt) : null,
              child: FxFocusRing(
                visible: showFocus,
                color: widget.toColor,
                borderRadius: BorderRadius.circular(8),
                child: RepaintBoundary(
                  child: CustomPaint(
                    key: const ValueKey('fx-particle-morph-paint'),
                    size: box,
                    painter: FxParticleMorphPainter(
                      progress: _c,
                      fade: _fade,
                      particles: particles,
                      fallback: particles == null
                          ? (morphed ? (b, box) : (a, box))
                          : null,
                      crossFade: reduce,
                      touch: _touch,
                      fromColor: widget.fromColor,
                      toColor: widget.toColor,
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
}

/// Paints an [FxParticleMorph]'s particles at the current progress.
@visibleForTesting
class FxParticleMorphPainter extends CustomPainter {
  /// Creates the painter; it repaints only while [progress] or [fade]
  /// change.
  FxParticleMorphPainter({
    required this.progress,
    required this.fade,
    required this.particles,
    required this.fallback,
    required this.crossFade,
    required this.touch,
    required this.fromColor,
    required this.toColor,
  }) : super(repaint: Listenable.merge([progress, fade]));

  /// The morph's progress, 0 ([FxParticleMorph.from]) to 1.
  final Animation<double> progress;

  /// The reduced-motion cross-fade, 0 to 1.
  final Animation<double> fade;

  /// The sampled particles, or `null` while sampling.
  final FxMorphParticles? particles;

  /// The plain text to draw while [particles] is `null`.
  final (TextPainter, Size)? fallback;

  /// Whether to cross-fade the two dotted texts instead of moving dots.
  final bool crossFade;

  /// The spiral's centre; `null` means the middle.
  final Offset? touch;

  /// The dots' colour on the start text.
  final Color fromColor;

  /// The dots' colour on the end text.
  final Color toColor;

  static const int _buckets = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final p = particles;
    if (p == null) {
      final f = fallback;
      if (f == null) return;
      final (tp, box) = f;
      final color = progress.value >= 0.5 ? toColor : fromColor;
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..colorFilter = ColorFilter.mode(color, BlendMode.srcIn),
      );
      tp.paint(
        canvas,
        Offset((box.width - tp.width) / 2, (box.height - tp.height) / 2),
      );
      canvas.restore();
      return;
    }
    final dot = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = p.dot * 0.85;
    final halo = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = p.dot * 1.9;
    // Each set of dots twice: a faint wide halo for the glow, then the dot.
    void draw(Float32List points, Color color, [double alpha = 1]) {
      canvas.drawRawPoints(
        ui.PointMode.points,
        points,
        halo..color = color.withValues(alpha: color.a * alpha * 0.22),
      );
      canvas.drawRawPoints(
        ui.PointMode.points,
        points,
        dot..color = color.withValues(alpha: color.a * alpha),
      );
    }

    if (crossFade) {
      final f = fade.value;
      if (f < 1) draw(p.fromRaw, fromColor, 1 - f);
      if (f > 0) draw(p.toRaw, toColor, f);
      return;
    }
    final t = progress.value;
    if (t <= 0 || t >= 1) {
      draw(t <= 0 ? p.fromRaw : p.toRaw, t <= 0 ? fromColor : toColor);
      return;
    }
    final center = size.center(Offset.zero);
    final at = touch ?? center;
    final direction = at.dx < center.dx ? -1.0 : 1.0;
    final buckets = List.generate(_buckets, (_) => <double>[]);
    for (var i = 0; i < p.length; i++) {
      final pos = p.positionAt(i, t, at, direction);
      final e = FxCurves.glide.transform(p.localProgress(i, t));
      final b = (e * (_buckets - 1)).round();
      buckets[b]
        ..add(pos.dx)
        ..add(pos.dy);
    }
    for (var b = 0; b < _buckets; b++) {
      if (buckets[b].isEmpty) continue;
      draw(
        Float32List.fromList(buckets[b]),
        Color.lerp(fromColor, toColor, b / (_buckets - 1))!,
      );
    }
  }

  @override
  bool shouldRepaint(FxParticleMorphPainter old) =>
      old.particles != particles ||
      old.fallback != fallback ||
      old.crossFade != crossFade ||
      old.touch != touch ||
      old.fromColor != fromColor ||
      old.toColor != toColor;
}
