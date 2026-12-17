import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// A sealed envelope that opens in stages to present a gift [card].
///
/// Opening ([openDuration], 1470 ms by default) runs on one progress value:
///
/// * 0–17 %: the seal lifts 8 px, turns 20° and fades;
/// * 9–53 %: the flap turns about its top edge to 178° — crossing 90° it
///   moves from in front of the envelope to behind the card — while the
///   envelope body lowers 74 px;
/// * 40–97 %: the card rises ≈136 px with a slight −3° tilt, overshoots a
///   little and settles.
///
/// Layers, back to front: envelope back, card, envelope front, so the card
/// never shows through the front; the opened flap sits behind the card, so it
/// never covers the gift's value. Closing ([closeDuration]) plays the same
/// stages backwards. A tap mid-flight reverses from the current progress.
///
/// The app owns [isOpen]: a tap on the closed envelope (or anywhere while it
/// moves) calls [onChanged] with the other state, and a tap on the presented
/// card asks to close it. [onOpened] fires when the opening has finished.
/// Under reduced motion the opened envelope appears with the card faded in,
/// without turning or rising.
///
/// ```dart
/// FxGiftEnvelope(
///   isOpen: open,
///   onChanged: (v) => setState(() => open = v),
///   card: const Text('SAR 50 · GIFT50'),
/// );
/// ```
class FxGiftEnvelope extends StatefulWidget {
  /// Creates a gift envelope around [card].
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: false, onChanged: print, card: const Text('50'));
  /// ```
  const FxGiftEnvelope({
    super.key,
    required this.isOpen,
    required this.card,
    this.onChanged,
    this.onOpened,
    this.width = 260,
    this.openDuration = const Duration(milliseconds: 1470),
    this.closeDuration = const Duration(milliseconds: 1130),
    this.color = const Color(0xFF6A3FB5),
    this.sealColor = const Color(0xFFD4A537),
    this.cardColor = const Color(0xFFFFFBF2),
    this.openLabel = 'Open the gift',
    this.closeLabel = 'Close the envelope',
  });

  /// Whether the envelope is open, owned by the app.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: true, card: const Text('50'));
  /// ```
  final bool isOpen;

  /// The gift card's content, laid out in the card's fixed box (keep it
  /// flexible — e.g. wrap text in a `FittedBox` — for large text). Excluded
  /// from screen readers until the envelope is open.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, card: const Center(child: Text('GIFT50')));
  /// ```
  final Widget card;

  /// Called with the requested state when the user opens, closes or
  /// reverses the envelope. `null` makes it display-only.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, onChanged: (v) => setState(() => open = v), card: card);
  /// ```
  final ValueChanged<bool>? onChanged;

  /// Called when an opening has finished animating.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, onOpened: () => debugPrint('shown'), card: card);
  /// ```
  final VoidCallback? onOpened;

  /// The envelope's width; its height and the travel distances scale with
  /// it (the reference values are for 260 px). Shrinks to fit narrower
  /// constraints.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, width: 220, card: card);
  /// ```
  final double width;

  /// How long a full opening takes.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, openDuration: const Duration(seconds: 1), card: card);
  /// ```
  final Duration openDuration;

  /// How long a full closing takes; a partial closing takes its share.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, closeDuration: const Duration(seconds: 1), card: card);
  /// ```
  final Duration closeDuration;

  /// The envelope's colour.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, color: const Color(0xFF4A2A8A), card: card);
  /// ```
  final Color color;

  /// The wax seal's colour.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, sealColor: const Color(0xFFE0B84E), card: card);
  /// ```
  final Color sealColor;

  /// The gift card's background colour.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, cardColor: const Color(0xFF2B2440), card: card);
  /// ```
  final Color cardColor;

  /// The screen-reader label of the closed envelope's action.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, openLabel: 'افتح الهدية', card: card);
  /// ```
  final String openLabel;

  /// The screen-reader label of the open envelope's action.
  ///
  /// ```dart
  /// FxGiftEnvelope(isOpen: open, closeLabel: 'أغلق الظرف', card: card);
  /// ```
  final String closeLabel;

  @override
  State<FxGiftEnvelope> createState() => _FxGiftEnvelopeState();
}

/// The flap's angle, in degrees, at opening progress [t] (0…1).
@visibleForTesting
double fxGiftEnvelopeFlapAngle(double t) =>
    178 * FxCurves.glide.transform(_interval(t, 0.09, 0.53));

/// Whether the flap is drawn behind the card at flap angle [degrees].
@visibleForTesting
bool fxGiftEnvelopeFlapBehindCard(double degrees) => degrees > 90;

double _interval(double t, double begin, double end) =>
    ((t - begin) / (end - begin)).clamp(0.0, 1.0);

class _FxGiftEnvelopeState extends State<FxGiftEnvelope>
    with TickerProviderStateMixin {
  // Reference geometry, for a 260 px wide envelope.
  static const double _refWidth = 260;
  static const double _drop = 74;
  static const double _lift = 136;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.openDuration,
    reverseDuration: widget.closeDuration,
    value: widget.isOpen ? 1 : 0,
  )..addStatusListener(_onStatus);

  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    value: 1,
  );

  @override
  void didUpdateWidget(FxGiftEnvelope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _c.duration = widget.openDuration;
    _c.reverseDuration = widget.closeDuration;
    if (oldWidget.isOpen == widget.isOpen) return;
    if (fxReduceMotion(context)) {
      _c.value = widget.isOpen ? 1 : 0;
      // Setting the value reports `completed`, which calls onOpened.
      if (widget.isOpen) _fade.forward(from: 0);
      return;
    }
    // From the current progress, either way.
    if (widget.isOpen) {
      _c.forward();
    } else {
      _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _fade.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    // A jump to open under reduced motion completes during the build;
    // report it after the frame so the app may call setState.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _c.isCompleted) widget.onOpened?.call();
      });
    } else {
      widget.onOpened?.call();
    }
  }

  void _toggle() => widget.onChanged?.call(!widget.isOpen);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = math.min(
          widget.width,
          constraints.hasBoundedWidth ? constraints.maxWidth : widget.width,
        );
        final k = w / _refWidth;
        final h = w * 0.62;
        final top = 70 * k; // room above for the risen card
        final total = Size(w, top + h + _drop * k);
        final enabled = widget.onChanged != null;
        return Semantics(
          button: enabled,
          label: widget.isOpen ? widget.closeLabel : widget.openLabel,
          child: FxFocusableControl(
            enabled: enabled,
            onActivate: _toggle,
            builder: (context, showFocus) => FxFocusRing(
              visible: showFocus,
              color: widget.sealColor,
              borderRadius: BorderRadius.circular(12),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // The settled open envelope closes from its card only.
                onTap: enabled
                    ? () {
                        if (_c.isAnimating || !widget.isOpen) _toggle();
                      }
                    : null,
                child: SizedBox.fromSize(
                  size: total,
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (context, _) =>
                        _layers(w, h, top, k, widget.isOpen && _c.value > 0.4),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _layers(double w, double h, double top, double k, bool cardLive) {
    final t = _c.value;
    final reduce = fxReduceMotion(context);
    final bodyY =
        top + _drop * k * FxCurves.glide.transform(_interval(t, 0.09, 0.53));
    final flap = fxGiftEnvelopeFlapAngle(t);
    final behind = fxGiftEnvelopeFlapBehindCard(flap);
    final cardU = _interval(t, 0.40, 0.97);
    final rise = _lift * k * FxCurves.springBack.transform(cardU);
    final tilt = reduce ? 0.0 : -3 * math.pi / 180 * math.sin(math.pi * cardU);
    final sealU = FxCurves.glide.transform(_interval(t, 0, 0.17));
    final inset = 12 * k;
    final cardH = h - 16 * k;

    final flapLayer = Positioned(
      key: const ValueKey('fx-gift-flap'),
      left: 0,
      top: bodyY,
      width: w,
      height: h * 0.56,
      child: Transform(
        alignment: Alignment.topCenter,
        transform: Matrix4.identity()..setEntry(3, 2, 0.0015),
        child: Transform(
          key: const ValueKey('fx-gift-flap-turn'),
          alignment: Alignment.topCenter,
          transform: Matrix4.rotationX(-flap * math.pi / 180),
          child: CustomPaint(
            painter: _FlapPainter(color: widget.color, inner: flap > 90),
          ),
        ),
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          top: bodyY,
          width: w,
          height: h,
          child: CustomPaint(painter: _BackPainter(widget.color)),
        ),
        if (behind) flapLayer,
        Positioned(
          key: const ValueKey('fx-gift-card'),
          left: inset,
          top: bodyY + 8 * k - rise,
          width: w - inset * 2,
          height: cardH,
          child: Transform.rotate(
            angle: tilt,
            child: FadeTransition(
              opacity: _fade,
              child: ExcludeSemantics(
                excluding: !cardLive,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: cardLive && widget.onChanged != null ? _toggle : null,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: widget.cardColor,
                      borderRadius: BorderRadius.circular(10 * k),
                      boxShadow: const [
                        BoxShadow(color: Color(0x33000000), blurRadius: 8),
                      ],
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(10 * k),
                      child: widget.card,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          key: const ValueKey('fx-gift-front'),
          left: 0,
          top: bodyY,
          width: w,
          height: h,
          child: CustomPaint(painter: _FrontPainter(widget.color)),
        ),
        if (!behind) flapLayer,
        if (sealU < 1)
          Positioned(
            left: w / 2 - 18 * k,
            top: bodyY + h * 0.56 - 22 * k - 8 * k * sealU,
            width: 36 * k,
            height: 36 * k,
            child: Opacity(
              opacity: 1 - sealU,
              child: Transform.rotate(
                angle: 20 * math.pi / 180 * sealU,
                child: CustomPaint(painter: _SealPainter(widget.sealColor)),
              ),
            ),
          ),
      ],
    );
  }
}

Color _shade(Color c, double amount) => Color.lerp(
  c,
  amount < 0 ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
  amount.abs(),
)!;

class _BackPainter extends CustomPainter {
  _BackPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)),
      Paint()..color = _shade(color, -0.28),
    );
  }

  @override
  bool shouldRepaint(_BackPainter old) => old.color != color;
}

/// The pocket: the whole body minus a V notch at the top that the closed
/// flap covers.
class _FrontPainter extends CustomPainter {
  _FrontPainter(this.color);

  final Color color;

  /// The size last painted at, for hit testing.
  Size _size = Size.zero;

  Path _shape(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width / 2, s.height * 0.5)
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height - 8)
    ..quadraticBezierTo(s.width, s.height, s.width - 8, s.height)
    ..lineTo(8, s.height)
    ..quadraticBezierTo(0, s.height, 0, s.height - 8)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    _size = size;
    canvas.drawPath(_shape(size), Paint()..color = color);
    // Side folds.
    final fold = Paint()
      ..color = _shade(color, -0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width * 0.42, size.height * 0.46),
      fold,
    );
    canvas.drawLine(
      Offset(size.width, size.height),
      Offset(size.width * 0.58, size.height * 0.46),
      fold,
    );
  }

  @override
  bool? hitTest(Offset position) => _shape(_size).contains(position);

  @override
  bool shouldRepaint(_FrontPainter old) => old.color != color;
}

class _FlapPainter extends CustomPainter {
  _FlapPainter({required this.color, required this.inner});

  final Color color;
  final bool inner;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2 + 10, size.height - 6)
      ..quadraticBezierTo(
        size.width / 2,
        size.height + 2,
        size.width / 2 - 10,
        size.height - 6,
      )
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = inner ? _shade(color, 0.18) : _shade(color, -0.08),
    );
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_FlapPainter old) =>
      old.color != color || old.inner != inner;
}

class _SealPainter extends CustomPainter {
  _SealPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final wax = Path();
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8;
      final rr = i.isEven ? r : r * 0.9;
      final p = c + Offset(math.cos(a), math.sin(a)) * rr;
      if (i == 0) {
        wax.moveTo(p.dx, p.dy);
      } else {
        wax.lineTo(p.dx, p.dy);
      }
    }
    wax.close();
    canvas.drawPath(wax, Paint()..color = color);
    canvas.drawCircle(
      c,
      r * 0.58,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.12
        ..color = _shade(color, -0.25),
    );
  }

  @override
  bool shouldRepaint(_SealPainter old) => old.color != color;
}
