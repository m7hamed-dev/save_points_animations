import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// Peels or re-covers an [FxStickerPeel] from code, via
/// [FxStickerPeel.controller].
///
/// ```dart
/// final peel = FxStickerPeelController();
/// FxStickerPeel(controller: peel, cover: sticker, child: reward);
/// peel.reveal();
/// ```
class FxStickerPeelController {
  _FxStickerPeelState? _state;

  /// Whether the sticker is peeled off (settled revealed).
  bool get isRevealed => _state?._revealed ?? false;

  /// Peels the sticker off all the way.
  void reveal() => _state?._settleTo(1);

  /// Lays the sticker back down.
  void cover() => _state?._settleTo(0);
}

/// A stiff sticker over [child] that the user peels back by its [corner]:
/// the sticker folds along a line that follows the finger diagonally, the
/// folded flap is drawn mirrored over the rest with a light gradient, and
/// the fold casts a shadow. [child] itself never moves.
///
/// On release the peel completes past [revealThreshold] and falls back
/// otherwise. Dragging a revealed sticker back over the card keeps it
/// revealed only while more than [keepOpenThreshold] of it stays peeled.
/// Settling takes [settleBase] plus [settlePerUnit] times the distance left.
/// Tapping a revealed card lays the sticker back down. For keyboards and
/// screen readers the card is one button: "reveal", then "cover again".
///
/// Unlike `FxScratchCard`, which erases a layer bit by bit, the sticker
/// stays whole and only folds.
///
/// ```dart
/// FxStickerPeel(
///   cover: const ColoredBox(color: Color(0xFFFFC857)),
///   onRevealed: () => print('PICK30'),
///   child: const Center(child: Text('PICK30 — 30% off')),
/// );
/// ```
class FxStickerPeel extends StatefulWidget {
  /// Creates a peelable sticker [cover] over [child].
  const FxStickerPeel({
    super.key,
    required this.cover,
    required this.child,
    this.corner = Alignment.topRight,
    this.revealThreshold = 0.26,
    this.keepOpenThreshold = 0.76,
    this.settleBase = const Duration(milliseconds: 280),
    this.settlePerUnit = const Duration(milliseconds: 560),
    this.cornerTip = 28,
    this.backColor = const Color(0xFFF4F1EA),
    this.controller,
    this.onRevealed,
    this.onCovered,
    this.revealLabel = 'Reveal',
    this.coverLabel = 'Cover again',
  }) : assert(revealThreshold >= 0 && revealThreshold <= 1),
       assert(keepOpenThreshold >= 0 && keepOpenThreshold <= 1);

  /// The sticker: what the user sees before peeling.
  ///
  /// ```dart
  /// FxStickerPeel(cover: const Text('Surprise'), child: reward);
  /// ```
  final Widget cover;

  /// What lies under the sticker. It never moves.
  ///
  /// ```dart
  /// FxStickerPeel(cover: sticker, child: const Text('PICK30'));
  /// ```
  final Widget child;

  /// The corner the sticker is peeled from: one of the four corner
  /// [Alignment]s (default [Alignment.topRight]). Physical, so it does not
  /// flip in right-to-left text.
  ///
  /// ```dart
  /// FxStickerPeel(corner: Alignment.bottomLeft, cover: s, child: c);
  /// ```
  final Alignment corner;

  /// How much of the diagonal a covered sticker must be peeled when let go
  /// to come off completely (default 0.26).
  ///
  /// ```dart
  /// FxStickerPeel(revealThreshold: 0.3, cover: sticker, child: reward);
  /// ```
  final double revealThreshold;

  /// When a revealed sticker is dragged back, how much must stay peeled when
  /// let go for it to stay revealed (default 0.76).
  ///
  /// ```dart
  /// FxStickerPeel(keepOpenThreshold: 0.7, cover: sticker, child: reward);
  /// ```
  final double keepOpenThreshold;

  /// The fixed part of a settle's duration (default 280ms).
  ///
  /// ```dart
  /// FxStickerPeel(settleBase: const Duration(milliseconds: 200), cover: s, child: c);
  /// ```
  final Duration settleBase;

  /// The settle time per full diagonal still to cover (default 560ms).
  ///
  /// ```dart
  /// FxStickerPeel(settlePerUnit: const Duration(milliseconds: 400), cover: s, child: c);
  /// ```
  final Duration settlePerUnit;

  /// How far the [corner] is already lifted at rest, along the diagonal in
  /// logical pixels, inviting a peel (default 28).
  ///
  /// ```dart
  /// FxStickerPeel(cornerTip: 20, cover: sticker, child: reward);
  /// ```
  final double cornerTip;

  /// The color of the sticker's back, seen on the folded flap.
  ///
  /// ```dart
  /// FxStickerPeel(backColor: const Color(0xFF2A2A2E), cover: s, child: c);
  /// ```
  final Color backColor;

  /// Peels or re-covers the sticker from code.
  ///
  /// ```dart
  /// FxStickerPeel(controller: peel, cover: sticker, child: reward);
  /// ```
  final FxStickerPeelController? controller;

  /// Called once each time the sticker settles fully peeled off.
  ///
  /// ```dart
  /// FxStickerPeel(onRevealed: () => claim('PICK30'), cover: s, child: c);
  /// ```
  final VoidCallback? onRevealed;

  /// Called once each time a revealed sticker settles back down.
  ///
  /// ```dart
  /// FxStickerPeel(onCovered: () => setState(() {}), cover: s, child: c);
  /// ```
  final VoidCallback? onCovered;

  /// The button label while the sticker is down (default 'Reveal').
  ///
  /// ```dart
  /// FxStickerPeel(revealLabel: 'اكشف الخصم', cover: sticker, child: reward);
  /// ```
  final String revealLabel;

  /// The button label once revealed (default 'Cover again').
  ///
  /// ```dart
  /// FxStickerPeel(coverLabel: 'أعد الغطاء', cover: sticker, child: reward);
  /// ```
  final String coverLabel;

  @override
  State<FxStickerPeel> createState() => _FxStickerPeelState();
}

class _FxStickerPeelState extends State<FxStickerPeel>
    with TickerProviderStateMixin {
  /// The peel, 0 (down) to 1 (off).
  late final AnimationController _peel = AnimationController(vsync: this);

  /// The sticker's opacity; fades instead of folding under reduced motion.
  late final AnimationController _opacity = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 150),
  );

  bool _revealed = false;
  Size _size = Size.zero;
  Offset _dragStart = Offset.zero;
  double _peelAtStart = 0;

  /// A touch stopped a settle and has not dragged yet.
  bool _held = false;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(covariant FxStickerPeel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _peel.dispose();
    _opacity.dispose();
    super.dispose();
  }

  /// From [FxStickerPeel.corner] toward the opposite corner, unit length.
  Offset get _axis {
    final from = widget.corner.alongSize(_size);
    final to = (-widget.corner).alongSize(_size);
    final d = to - from;
    return d.distance == 0 ? Offset.zero : d / d.distance;
  }

  double get _diagonal =>
      _size.longestSide == 0 ? 1 : Offset(_size.width, _size.height).distance;

  /// A touch stops a settle where it is; the drag carries on from there.
  void _onPanDown(DragDownDetails d) {
    if (!_peel.isAnimating && _opacity.value == 1) return;
    _peel.stop();
    _opacity
      ..stop()
      ..value = 1;
    _held = true;
  }

  /// A touch that stopped a settle but never dragged: settle again.
  void _onPanCancel() {
    if (_held) _release();
  }

  void _onPanStart(DragStartDetails d) {
    _peel.stop();
    _opacity
      ..stop()
      ..value = 1;
    _held = false;
    _dragStart = d.localPosition;
    _peelAtStart = _peel.value;
  }

  void _onPanUpdate(DragUpdateDetails d) {
    final delta = d.localPosition - _dragStart;
    final along = delta.dx * _axis.dx + delta.dy * _axis.dy;
    // Follows the finger directly: no curve while tracking.
    _peel.value = (_peelAtStart + along / _diagonal).clamp(0.0, 1.0);
  }

  void _onPanEnd(DragEndDetails _) => _release();

  void _release() {
    _held = false;
    final p = _peel.value;
    // The threshold depends on where the sticker last settled.
    final open = _revealed
        ? p > widget.keepOpenThreshold
        : p > widget.revealThreshold;
    _settleTo(open ? 1 : 0);
  }

  void _onTap() {
    if (_held) return _release();
    if (_revealed && !_peel.isAnimating) _settleTo(0);
  }

  /// How long settling from the current peel to [target] takes.
  Duration _settleDuration(double target) =>
      widget.settleBase + widget.settlePerUnit * (target - _peel.value).abs();

  void _settleTo(double target) {
    if (!mounted) return;
    if (fxReduceMotion(context)) {
      // A light fade instead of a fold.
      _peel.stop();
      if (target == 1) {
        unawaited(
          _opacity.animateTo(0).whenComplete(() {
            if (!mounted) return;
            _peel.value = 1;
            _opacity.value = 1;
            _commit(1);
          }),
        );
      } else {
        _peel.value = 0;
        _opacity.value = 0;
        _commit(0);
        _opacity.animateTo(1);
      }
      return;
    }
    unawaited(
      _peel
          .animateTo(
            target,
            duration: _settleDuration(target),
            curve: FxCurves.glide,
          )
          .whenComplete(() {
            if (mounted && _peel.value == target) _commit(target);
          }),
    );
  }

  void _commit(double target) {
    final revealed = target == 1;
    if (revealed == _revealed) return;
    setState(() => _revealed = revealed);
    (revealed ? widget.onRevealed : widget.onCovered)?.call();
  }

  @override
  Widget build(BuildContext context) {
    final geometry = _PeelGeometry(
      peel: _peel,
      corner: widget.corner,
      tip: widget.cornerTip,
    );
    return FxFocusableControl(
      enabled: true,
      onActivate: () => _settleTo(_revealed ? 0 : 1),
      builder: (context, showFocus) => Semantics(
        button: true,
        label: _revealed ? widget.coverLabel : widget.revealLabel,
        onTap: () => _settleTo(_revealed ? 0 : 1),
        child: FxFocusRing(
          visible: showFocus,
          color: widget.backColor,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            // Measure from where the finger landed, slop included.
            dragStartBehavior: DragStartBehavior.down,
            onPanDown: _onPanDown,
            onPanCancel: _onPanCancel,
            onPanStart: _onPanStart,
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            onTap: _onTap,
            child: LayoutBuilder(
              builder: (context, constraints) {
                _size = constraints.biggest;
                return Stack(
                  fit: StackFit.passthrough,
                  clipBehavior: Clip.none,
                  children: [
                    ExcludeSemantics(
                      excluding: !_revealed,
                      // Its own node, announced as it is revealed.
                      child: Semantics(
                        container: true,
                        liveRegion: _revealed,
                        child: widget.child,
                      ),
                    ),
                    Positioned.fill(
                      child: ExcludeSemantics(
                        excluding: _revealed,
                        child: FadeTransition(
                          opacity: _opacity,
                          child: ClipPath(
                            clipper: _RemainingClipper(geometry),
                            child: widget.cover,
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: FadeTransition(
                          opacity: _opacity,
                          child: CustomPaint(
                            painter: _FlapPainter(
                              geometry,
                              backColor: widget.backColor,
                              dark:
                                  MediaQuery.maybePlatformBrightnessOf(
                                    context,
                                  ) ==
                                  Brightness.dark,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The fold for a size and the current peel: the sticker splits along a
/// line perpendicular to the diagonal from [corner].
class _PeelGeometry {
  const _PeelGeometry({
    required this.peel,
    required this.corner,
    required this.tip,
  });

  final Animation<double> peel;
  final Alignment corner;
  final double tip;

  /// Corner, unit axis and fold distance along it for [size].
  (Offset, Offset, double) frame(Size size) {
    final from = corner.alongSize(size);
    final to = (-corner).alongSize(size);
    final d = to - from;
    final length = d.distance;
    if (length == 0) return (from, Offset.zero, 0);
    final axis = d / length;
    final lift = tip.clamp(0.0, length);
    final p = peel.value;
    return (from, axis, p >= 1 ? length : lift + p * (length - lift));
  }

  /// The card's rectangle cut by the fold: the part still lying flat
  /// ([flat]) or the part lifted off ([flat] false).
  List<Offset> part(Size size, {required bool flat}) {
    final (c, u, f) = frame(size);
    double side(Offset x) => (x - c).dx * u.dx + (x - c).dy * u.dy - f;
    final rect = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(size.width, size.height),
      Offset(0, size.height),
    ];
    final out = <Offset>[];
    for (var i = 0; i < rect.length; i++) {
      final a = rect[i];
      final b = rect[(i + 1) % rect.length];
      final sa = flat ? side(a) : -side(a);
      final sb = flat ? side(b) : -side(b);
      if (sa >= 0) out.add(a);
      if ((sa >= 0) != (sb >= 0)) {
        out.add(Offset.lerp(a, b, sa / (sa - sb))!);
      }
    }
    return out;
  }

  /// [x] mirrored across the fold line.
  Offset mirror(Offset x, Size size) {
    final (c, u, f) = frame(size);
    final s = (x - c).dx * u.dx + (x - c).dy * u.dy;
    return x + u * (2 * (f - s));
  }
}

Path _polygon(List<Offset> points) {
  final path = Path();
  if (points.length < 3) return path;
  path.addPolygon(points, true);
  return path;
}

class _RemainingClipper extends CustomClipper<Path> {
  _RemainingClipper(this.geometry) : super(reclip: geometry.peel);

  final _PeelGeometry geometry;

  @override
  Path getClip(Size size) => _polygon(geometry.part(size, flat: true));

  @override
  bool shouldReclip(_RemainingClipper oldClipper) =>
      oldClipper.geometry.corner != geometry.corner ||
      oldClipper.geometry.tip != geometry.tip;
}

class _FlapPainter extends CustomPainter {
  _FlapPainter(this.geometry, {required this.backColor, required this.dark})
    : super(repaint: geometry.peel);

  final _PeelGeometry geometry;
  final Color backColor;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final (c, u, f) = geometry.frame(size);
    if (u == Offset.zero || geometry.peel.value >= 1) return;
    final lifted = geometry.part(size, flat: false);
    if (lifted.length < 3) return;
    final flat = geometry.part(size, flat: true);
    final foldPoint = c + u * f;

    // The fold's shadow on the sticker still lying flat; wider and softer
    // in the dark.
    if (flat.length >= 3) {
      final reach = dark ? 22.0 : 14.0;
      canvas
        ..save()
        ..clipPath(_polygon(flat))
        ..drawRect(
          Offset.zero & size,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Color(dark ? 0x40000000 : 0x55000000),
                const Color(0x00000000),
              ],
            ).createShader(Rect.fromPoints(foldPoint, foldPoint + u * reach)),
        )
        ..restore();
    }

    // The lifted flap, mirrored across the fold and kept on the card.
    final flap = _polygon([for (final p in lifted) geometry.mirror(p, size)]);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawShadow(flap, const Color(0xFF000000), 4, false)
      ..drawPath(flap, Paint()..color = backColor)
      ..drawPath(
        flap,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0x33FFFFFF), Color(0x26000000)],
          ).createShader(Rect.fromPoints(foldPoint, foldPoint + u * f)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_FlapPainter oldDelegate) =>
      oldDelegate.backColor != backColor ||
      oldDelegate.dark != dark ||
      oldDelegate.geometry.corner != geometry.corner ||
      oldDelegate.geometry.tip != geometry.tip;
}
