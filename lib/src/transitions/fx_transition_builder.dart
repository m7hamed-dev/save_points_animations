import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/transitions/fx_page_transition.dart';

Offset _slideBegin(AxisDirection from) {
  switch (from) {
    case AxisDirection.right:
      return const Offset(1, 0);
    case AxisDirection.left:
      return const Offset(-1, 0);
    case AxisDirection.up:
      return const Offset(0, -1);
    case AxisDirection.down:
      return const Offset(0, 1);
  }
}

/// The raw transition builder — also reusable as a `transitionsBuilder` in a
/// custom [PageRouteBuilder] or `PageTransitionsBuilder`.
///
/// [textDirection] mirrors the transitions that move "forward" along the
/// reading direction — [FxPageTransition.sharedAxisHorizontal] and
/// [FxPageTransition.cupertino] — so under [TextDirection.rtl] the new page
/// comes in from the left and the old one leaves to the right. Pass
/// `Directionality.of(context)`; `FxPageRoute` does. [slideFrom] stays a
/// physical edge in every locale.
///
/// [reduceMotion] (pass `fxReduceMotion(context)`; `FxPageRoute` does) turns
/// [FxPageTransition.fluid] into a light cross-fade. Other styles ignore it.
Widget buildFxTransition({
  required FxPageTransition transition,
  required AxisDirection slideFrom,
  required Curve curve,
  required Animation<double> animation,
  required Animation<double> secondaryAnimation,
  required Widget child,
  Alignment revealAlignment = Alignment.center,
  Rect? originRect,
  TextDirection textDirection = TextDirection.ltr,
  bool reduceMotion = false,
}) {
  // +1 when "forward" is to the left (LTR), -1 when it is to the right.
  final forward = textDirection == TextDirection.rtl ? -1.0 : 1.0;
  final opacity = animation.drive(CurveTween(curve: curve));

  switch (transition) {
    case FxPageTransition.fade:
      return FadeTransition(opacity: opacity, child: child);

    case FxPageTransition.scale:
      return FadeTransition(
        opacity: opacity,
        child: ScaleTransition(
          scale: animation.drive(
            Tween<double>(
              begin: 0.92,
              end: 1.0,
            ).chain(CurveTween(curve: curve)),
          ),
          child: child,
        ),
      );

    case FxPageTransition.zoom:
      return FadeTransition(
        opacity: opacity,
        child: ScaleTransition(
          scale: animation.drive(
            Tween<double>(begin: 0.8, end: 1.0).chain(CurveTween(curve: curve)),
          ),
          child: child,
        ),
      );

    case FxPageTransition.slide:
      return SlideTransition(
        position: animation.drive(
          Tween<Offset>(
            begin: _slideBegin(slideFrom),
            end: Offset.zero,
          ).chain(CurveTween(curve: curve)),
        ),
        child: child,
      );

    case FxPageTransition.rotation:
      return RotationTransition(
        turns: animation.drive(
          Tween<double>(begin: -0.08, end: 0.0).chain(CurveTween(curve: curve)),
        ),
        child: ScaleTransition(
          scale: animation.drive(
            Tween<double>(begin: 0.9, end: 1.0).chain(CurveTween(curve: curve)),
          ),
          child: FadeTransition(opacity: opacity, child: child),
        ),
      );

    case FxPageTransition.sharedAxisHorizontal:
      return _sharedAxis(
        Axis.horizontal,
        curve,
        animation,
        secondaryAnimation,
        child,
        forward: forward,
      );

    case FxPageTransition.sharedAxisVertical:
      return _sharedAxis(
        Axis.vertical,
        curve,
        animation,
        secondaryAnimation,
        child,
      );

    case FxPageTransition.fadeThrough:
      return _fadeThrough(curve, animation, secondaryAnimation, child);

    case FxPageTransition.cupertino:
      return _cupertino(
        curve,
        animation,
        secondaryAnimation,
        child,
        forward: forward,
      );

    case FxPageTransition.depth:
      return _depth(curve, animation, secondaryAnimation, child);

    case FxPageTransition.sheet:
      return _sheet(curve, animation, secondaryAnimation, child);

    case FxPageTransition.circularReveal:
      return _circularReveal(curve, animation, revealAlignment, child);

    case FxPageTransition.cube3D:
      return _cube(curve, animation, secondaryAnimation, child);

    case FxPageTransition.blur:
      return _blur(curve, animation, secondaryAnimation, child);

    case FxPageTransition.containerTransform:
      return _containerTransform(curve, animation, originRect, child);

    case FxPageTransition.glass:
      return _glass(curve, animation, child);

    case FxPageTransition.fadeUpwards:
      return _fadeUpwards(curve, animation, child);

    case FxPageTransition.flip:
      return _flip(
        Axis.horizontal,
        curve,
        animation,
        secondaryAnimation,
        child,
      );

    case FxPageTransition.flipVertical:
      return _flip(Axis.vertical, curve, animation, secondaryAnimation, child);

    case FxPageTransition.shrink:
      return _shrink(curve, animation, child);

    case FxPageTransition.fluid:
      return _fluid(
        curve,
        animation,
        secondaryAnimation,
        child,
        forward: forward,
        reduceMotion: reduceMotion,
      );
  }
}

/// The page below finishes its move at 520 of the incoming page's 545 ms.
const double _fluidOutgoingEnd = 520 / 545;

Widget _fluid(
  Curve curve,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child, {
  required double forward,
  required bool reduceMotion,
}) {
  if (reduceMotion) {
    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: FxCurves.smoothStep)),
      child: child,
    );
  }
  // Incoming: the widget structure stays the same at rest and in flight, so
  // the page's state is never rebuilt.
  final incoming = AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final v = animation.value;
      final t = curve.transform(v);
      final moving = v > 0 && v < 1;
      final radius = moving ? ui.lerpDouble(54, 20, t)! : 0.0;
      return FractionalTranslation(
        translation: Offset(forward * 1.03 * (1 - t), 0),
        child: ClipRRect(
          clipBehavior: moving ? Clip.antiAlias : Clip.none,
          borderRadius: BorderRadius.circular(radius),
          child: child,
        ),
      );
    },
  );

  return fxFluidOutgoing(
    curve: curve,
    secondaryAnimation: secondaryAnimation,
    forward: forward,
    child: incoming,
  );
}

/// The page-below half of [FxPageTransition.fluid]: while a newer page
/// covers it, [child] slides 38 % toward the leading edge, scales to 0.85 and
/// fades to 0.15 (done at 520 of 545 ms), and ignores touches while moving.
///
/// Internal: `FxPageRoute` also hands it to the route below as its
/// delegated transition, so that page recedes whatever its own route is.
Widget fxFluidOutgoing({
  required Curve curve,
  required Animation<double> secondaryAnimation,
  required double forward,
  required Widget child,
}) {
  final outCurve = Interval(0, _fluidOutgoingEnd, curve: curve);
  return AnimatedBuilder(
    animation: secondaryAnimation,
    child: child,
    builder: (context, child) {
      final s = outCurve.transform(secondaryAnimation.value);
      final moving =
          secondaryAnimation.status == AnimationStatus.forward ||
          secondaryAnimation.status == AnimationStatus.reverse;
      return IgnorePointer(
        ignoring: moving,
        child: FractionalTranslation(
          translation: Offset(-forward * 0.38 * s, 0),
          child: Transform.scale(
            scale: 1 - 0.15 * s,
            child: Opacity(opacity: 1 - 0.85 * s, child: child),
          ),
        ),
      );
    },
  );
}

Widget _fadeUpwards(Curve curve, Animation<double> animation, Widget child) {
  return FadeTransition(
    opacity: animation.drive(CurveTween(curve: curve)),
    child: SlideTransition(
      position: animation.drive(
        Tween<Offset>(
          begin: const Offset(0, 0.25),
          end: Offset.zero,
        ).chain(CurveTween(curve: curve)),
      ),
      child: child,
    ),
  );
}

Widget _shrink(Curve curve, Animation<double> animation, Widget child) {
  return FadeTransition(
    opacity: animation.drive(CurveTween(curve: curve)),
    child: ScaleTransition(
      scale: animation.drive(
        Tween<double>(begin: 1.08, end: 1.0).chain(CurveTween(curve: curve)),
      ),
      child: child,
    ),
  );
}

Widget _flip(
  Axis axis,
  Curve curve,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  // Incoming page swings in from edge-on (90°) to flat.
  final incoming = AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final deg = (1 - curve.transform(animation.value)) * 90;
      final matrix = Matrix4.identity()..setEntry(3, 2, 0.0015);
      if (axis == Axis.horizontal) {
        matrix.rotateY(-deg * math.pi / 180);
      } else {
        matrix.rotateX(deg * math.pi / 180);
      }
      return Transform(
        transform: matrix,
        alignment: Alignment.center,
        child: child,
      );
    },
    child: child,
  );

  // Outgoing page swings away from flat to edge-on when a newer page pushes on.
  return AnimatedBuilder(
    animation: secondaryAnimation,
    builder: (context, child) {
      final deg = curve.transform(secondaryAnimation.value) * 90;
      final matrix = Matrix4.identity()..setEntry(3, 2, 0.0015);
      if (axis == Axis.horizontal) {
        matrix.rotateY(deg * math.pi / 180);
      } else {
        matrix.rotateX(-deg * math.pi / 180);
      }
      return Transform(
        transform: matrix,
        alignment: Alignment.center,
        child: child,
      );
    },
    child: incoming,
  );
}

Widget _fadeThrough(
  Curve curve,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final inCurve = Interval(0.35, 1, curve: curve);
  final outCurve = Interval(0, 0.35, curve: curve);

  final incoming = FadeTransition(
    opacity: animation.drive(CurveTween(curve: inCurve)),
    child: ScaleTransition(
      scale: animation.drive(
        Tween<double>(begin: 0.92, end: 1).chain(CurveTween(curve: inCurve)),
      ),
      child: child,
    ),
  );

  return FadeTransition(
    opacity: secondaryAnimation.drive(
      Tween<double>(begin: 1, end: 0).chain(CurveTween(curve: outCurve)),
    ),
    child: ScaleTransition(
      scale: secondaryAnimation.drive(
        Tween<double>(begin: 1, end: 0.92).chain(CurveTween(curve: outCurve)),
      ),
      child: incoming,
    ),
  );
}

Widget _cupertino(
  Curve curve,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child, {
  double forward = 1,
}) {
  final incoming = SlideTransition(
    position: animation.drive(
      Tween<Offset>(
        begin: Offset(forward, 0),
        end: Offset.zero,
      ).chain(CurveTween(curve: curve)),
    ),
    child: child,
  );

  // Dim this page as it recedes under a newer one (native iOS feel).
  final dimmed = Stack(
    fit: StackFit.passthrough,
    children: [
      incoming,
      Positioned.fill(
        child: IgnorePointer(
          child: FadeTransition(
            opacity: secondaryAnimation.drive(
              Tween<double>(
                begin: 0,
                end: 0.12,
              ).chain(CurveTween(curve: curve)),
            ),
            child: const ColoredBox(color: Color(0xFF000000)),
          ),
        ),
      ),
    ],
  );

  return SlideTransition(
    position: secondaryAnimation.drive(
      Tween<Offset>(
        begin: Offset.zero,
        end: Offset(-0.3 * forward, 0),
      ).chain(CurveTween(curve: curve)),
    ),
    child: dimmed,
  );
}

Widget _depth(
  Curve curve,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final incoming = FadeTransition(
    opacity: animation.drive(CurveTween(curve: curve)),
    child: ScaleTransition(
      scale: animation.drive(
        Tween<double>(begin: 0.85, end: 1).chain(CurveTween(curve: curve)),
      ),
      child: child,
    ),
  );

  return FadeTransition(
    opacity: secondaryAnimation.drive(
      Tween<double>(begin: 1, end: 0).chain(CurveTween(curve: curve)),
    ),
    child: ScaleTransition(
      scale: secondaryAnimation.drive(
        Tween<double>(begin: 1, end: 1.1).chain(CurveTween(curve: curve)),
      ),
      child: incoming,
    ),
  );
}

Widget _sheet(
  Curve curve,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  // Incoming sheet slides up with rounded top corners that flatten as it
  // reaches the top (modern iOS 15+ sheet).
  final incoming = AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final t = curve.transform(animation.value);
      final radius = ui.lerpDouble(28, 0, t)!;
      return ClipRRect(
        borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
        child: SlideTransition(
          position: animation.drive(
            Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).chain(CurveTween(curve: curve)),
          ),
          child: child,
        ),
      );
    },
    child: child,
  );

  // Page behind scales down + dims, like a card sliding back in a stack.
  return ScaleTransition(
    scale: secondaryAnimation.drive(
      Tween<double>(begin: 1, end: 0.9).chain(CurveTween(curve: curve)),
    ),
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        incoming,
        Positioned.fill(
          child: IgnorePointer(
            child: FadeTransition(
              opacity: secondaryAnimation.drive(
                Tween<double>(
                  begin: 0,
                  end: 0.18,
                ).chain(CurveTween(curve: curve)),
              ),
              child: const ColoredBox(color: Color(0xFF000000)),
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _circularReveal(
  Curve curve,
  Animation<double> animation,
  Alignment alignment,
  Widget child,
) {
  return AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final t = curve.transform(animation.value);
      return ClipPath(clipper: _PageCircleClipper(t, alignment), child: child);
    },
    child: FadeTransition(opacity: animation, child: child),
  );
}

Widget _containerTransform(
  Curve curve,
  Animation<double> animation,
  Rect? originRect,
  Widget child,
) {
  return AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final t = curve.transform(animation.value);
      return LayoutBuilder(
        builder: (context, constraints) {
          final full = Offset.zero & constraints.biggest;
          final begin =
              originRect ??
              Rect.fromCenter(
                center: full.center,
                width: full.width * 0.35,
                height: full.height * 0.2,
              );
          final rect = Rect.lerp(begin, full, t)!;
          final radius = ui.lerpDouble(24, 0, t)!;
          return Opacity(
            opacity: (t * 2.5).clamp(0.0, 1.0),
            child: ClipPath(clipper: _RectClipper(rect, radius), child: child),
          );
        },
      );
    },
    child: child,
  );
}

Widget _glass(Curve curve, Animation<double> animation, Widget child) {
  return AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final t = curve.transform(animation.value);
      final sigma = math.sin(t * math.pi) * 12;
      final content = sigma < 0.1
          ? child!
          : ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: child,
            );
      return Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.98 + 0.02 * t, child: content),
      );
    },
    child: child,
  );
}

Widget _cube(
  Curve curve,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final incoming = AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final deg = (1 - curve.transform(animation.value)) * 90;
      final matrix = Matrix4.identity()
        ..setEntry(3, 2, 0.0015)
        ..rotateY(-deg * math.pi / 180);
      return Transform(
        transform: matrix,
        alignment: Alignment.centerLeft,
        child: child,
      );
    },
    child: child,
  );

  return AnimatedBuilder(
    animation: secondaryAnimation,
    builder: (context, child) {
      final deg = curve.transform(secondaryAnimation.value) * 90;
      final matrix = Matrix4.identity()
        ..setEntry(3, 2, 0.0015)
        ..rotateY(deg * math.pi / 180);
      return Transform(
        transform: matrix,
        alignment: Alignment.centerRight,
        child: child,
      );
    },
    child: incoming,
  );
}

Widget _blur(
  Curve curve,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final incoming = AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final t = curve.transform(animation.value);
      final sigma = (1 - t) * 12;
      final content = sigma < 0.1
          ? child!
          : ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: child,
            );
      // Overshooting curves (springs, easeOutBack) push t past 1.
      return Opacity(opacity: t.clamp(0.0, 1.0), child: content);
    },
    child: child,
  );

  return AnimatedBuilder(
    animation: secondaryAnimation,
    builder: (context, child) {
      final sigma = curve.transform(secondaryAnimation.value) * 12;
      if (sigma < 0.1) return child!;
      return ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: child,
      );
    },
    child: incoming,
  );
}

class _PageCircleClipper extends CustomClipper<Path> {
  _PageCircleClipper(this.fraction, this.alignment);

  final double fraction;
  final Alignment alignment;

  @override
  Path getClip(Size size) {
    final center = alignment.alongSize(size);
    final corners = <Offset>[
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];
    var maxRadius = 0.0;
    for (final corner in corners) {
      final d = (corner - center).distance;
      if (d > maxRadius) maxRadius = d;
    }
    return Path()
      ..addOval(Rect.fromCircle(center: center, radius: maxRadius * fraction));
  }

  @override
  bool shouldReclip(_PageCircleClipper oldClipper) =>
      oldClipper.fraction != fraction || oldClipper.alignment != alignment;
}

class _RectClipper extends CustomClipper<Path> {
  _RectClipper(this.rect, this.radius);

  final Rect rect;
  final double radius;

  @override
  Path getClip(Size size) =>
      Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

  @override
  bool shouldReclip(_RectClipper oldClipper) =>
      oldClipper.rect != rect || oldClipper.radius != radius;
}

Widget _sharedAxis(
  Axis axis,
  Curve curve,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child, {
  double forward = 1,
}) {
  final enterBegin = axis == Axis.horizontal
      ? Offset(0.3 * forward, 0)
      : const Offset(0, 0.3);
  final exitEnd = axis == Axis.horizontal
      ? Offset(-0.3 * forward, 0)
      : const Offset(0, -0.3);

  final entering = FadeTransition(
    opacity: animation.drive(CurveTween(curve: curve)),
    child: SlideTransition(
      position: animation.drive(
        Tween<Offset>(
          begin: enterBegin,
          end: Offset.zero,
        ).chain(CurveTween(curve: curve)),
      ),
      child: child,
    ),
  );

  // When a newer page pushes on top, slide/fade this one out.
  return SlideTransition(
    position: secondaryAnimation.drive(
      Tween<Offset>(
        begin: Offset.zero,
        end: exitEnd,
      ).chain(CurveTween(curve: curve)),
    ),
    child: FadeTransition(
      opacity: secondaryAnimation.drive(
        Tween<double>(begin: 1.0, end: 0.0).chain(CurveTween(curve: curve)),
      ),
      child: entering,
    ),
  );
}
