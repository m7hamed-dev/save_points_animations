import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// Switches a scene between its day and night look with a circle that grows
/// from where the user touched it.
///
/// [builder] builds the scene for one look; during a switch it is called for
/// both, with the same constraints, so the layout and data stay put and only
/// colours and icons change. A tap on the scene captures its touch-down point
/// and calls [onChanged] with the other look; when the app updates [isDark],
/// the new look is revealed through a circular clip centred on that point,
/// growing from 0 to the distance to the farthest corner + [extraRadius] over
/// [duration] — so even the opposite corner is fully covered, with no flash.
/// Taps during a switch are ignored. The next tap reverses from its own
/// position. Enter / Space switch from the centre.
///
/// Under reduced motion the two looks cross-fade instead.
///
/// ```dart
/// FxCircularThemeReveal(
///   isDark: dark,
///   onChanged: (v) => setState(() => dark = v),
///   builder: (context, isDark) => CityScene(night: isDark),
/// );
/// ```
class FxCircularThemeReveal extends StatefulWidget {
  /// Creates a circular theme reveal.
  ///
  /// ```dart
  /// FxCircularThemeReveal(
  ///   isDark: false,
  ///   onChanged: print,
  ///   builder: (context, dark) => ColoredBox(color: dark ? black : white),
  /// );
  /// ```
  const FxCircularThemeReveal({
    super.key,
    required this.isDark,
    required this.builder,
    this.onChanged,
    this.onTransitionEnd,
    this.duration = const Duration(milliseconds: 845),
    this.extraRadius = 2,
    this.semanticsLabel,
  });

  /// The look shown, owned by the app.
  ///
  /// ```dart
  /// FxCircularThemeReveal(isDark: true, builder: (c, d) => const SizedBox());
  /// ```
  final bool isDark;

  /// Builds the scene in the given look. Called for both looks during a
  /// switch; keep it free of layout differences between them.
  ///
  /// ```dart
  /// FxCircularThemeReveal(
  ///   isDark: dark,
  ///   builder: (context, isDark) => Text(isDark ? 'Night' : 'Day'),
  /// );
  /// ```
  final Widget Function(BuildContext context, bool isDark) builder;

  /// Called on a tap with the requested look; update [isDark] to run the
  /// reveal. `null` disables taps.
  ///
  /// ```dart
  /// FxCircularThemeReveal(
  ///   isDark: dark,
  ///   onChanged: (v) => setState(() => dark = v),
  ///   builder: (c, d) => const SizedBox(),
  /// );
  /// ```
  final ValueChanged<bool>? onChanged;

  /// Called when a reveal has finished drawing (the animation, not the
  /// change, which [onChanged] already reported).
  ///
  /// ```dart
  /// FxCircularThemeReveal(
  ///   isDark: dark,
  ///   onTransitionEnd: () => debugPrint('done'),
  ///   builder: (c, d) => const SizedBox(),
  /// );
  /// ```
  final VoidCallback? onTransitionEnd;

  /// How long the circle takes to cover the scene.
  ///
  /// ```dart
  /// FxCircularThemeReveal(
  ///   isDark: dark,
  ///   duration: const Duration(milliseconds: 600),
  ///   builder: (c, d) => const SizedBox(),
  /// );
  /// ```
  final Duration duration;

  /// How far past the farthest corner the circle's final radius reaches, in
  /// logical pixels, so anti-aliasing never leaves a seam.
  ///
  /// ```dart
  /// FxCircularThemeReveal(isDark: dark, extraRadius: 4, builder: (c, d) => const SizedBox());
  /// ```
  final double extraRadius;

  /// The screen-reader label of the scene's switch action.
  ///
  /// ```dart
  /// FxCircularThemeReveal(
  ///   isDark: dark,
  ///   semanticsLabel: 'بدّل المظهر',
  ///   builder: (c, d) => const SizedBox(),
  /// );
  /// ```
  final String? semanticsLabel;

  /// The final radius of a reveal centred at [origin] in a scene of [size]:
  /// the distance to the farthest of the four corners plus [extra].
  ///
  /// ```dart
  /// FxCircularThemeReveal.revealRadius(const Size(300, 200), Offset.zero); // ≈ 362.6
  /// ```
  static double revealRadius(Size size, Offset origin, {double extra = 2}) {
    var r = 0.0;
    for (final corner in [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ]) {
      r = math.max(r, (corner - origin).distance);
    }
    return r + extra;
  }

  @override
  State<FxCircularThemeReveal> createState() => _FxCircularThemeRevealState();
}

class _FxCircularThemeRevealState extends State<FxCircularThemeReveal>
    with SingleTickerProviderStateMixin {
  static const Duration _fade = Duration(milliseconds: 150);

  late final AnimationController _c = AnimationController(vsync: this, value: 1)
    ..addStatusListener(_onStatus);

  /// The look underneath during a reveal (the one being replaced).
  late bool _base = widget.isDark;
  Offset? _downAt;

  /// The reveal's centre, or null for the scene's centre.
  Offset? _origin;
  bool _fading = false;

  bool get _busy => _c.isAnimating;

  @override
  void didUpdateWidget(FxCircularThemeReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isDark == widget.isDark) return;
    // A change mid-reveal: finish the current one at once, then start over.
    _base = oldWidget.isDark;
    _fading = fxReduceMotion(context);
    _c.duration = _fading ? _fade : widget.duration;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    setState(() {
      _base = widget.isDark;
      _origin = null;
    });
    widget.onTransitionEnd?.call();
  }

  void _request(Offset? origin) {
    final onChanged = widget.onChanged;
    if (onChanged == null || _busy) return;
    _origin = origin;
    onChanged(!widget.isDark);
  }

  @override
  Widget build(BuildContext context) {
    final revealing = _base != widget.isDark;
    final top = widget.isDark;
    Widget layer(bool dark, {required bool front}) {
      return KeyedSubtree(
        key: ValueKey<bool>(dark),
        child: IgnorePointer(
          ignoring: revealing,
          child: ExcludeSemantics(
            excluding: revealing && !front,
            child: FadeTransition(
              opacity: front && revealing && _fading
                  ? CurvedAnimation(parent: _c, curve: FxCurves.smoothStep)
                  : kAlwaysCompleteAnimation,
              child: ClipPath(
                clipper: front && revealing && !_fading
                    ? _CircleClipper(
                        progress: _c,
                        origin: _origin,
                        extra: widget.extraRadius,
                      )
                    : null,
                clipBehavior: front && revealing && !_fading
                    ? Clip.antiAlias
                    : Clip.none,
                child: widget.builder(context, dark),
              ),
            ),
          ),
        ),
      );
    }

    final enabled = widget.onChanged != null;
    return Semantics(
      button: enabled,
      toggled: widget.isDark,
      label: widget.semanticsLabel,
      child: FxFocusableControl(
        enabled: enabled,
        onActivate: () => _request(null),
        builder: (context, showFocus) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (d) => _downAt = d.localPosition : null,
          onTap: enabled ? () => _request(_downAt) : null,
          child: FxFocusRing(
            visible: showFocus,
            color: const Color(0xFF7C4DFF),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                if (revealing) layer(_base, front: false),
                layer(top, front: true),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CircleClipper extends CustomClipper<Path> {
  _CircleClipper({
    required this.progress,
    required this.origin,
    required this.extra,
  }) : super(reclip: progress);

  final Animation<double> progress;
  final Offset? origin;
  final double extra;

  @override
  Path getClip(Size size) {
    final center = origin ?? size.center(Offset.zero);
    final r =
        FxCircularThemeReveal.revealRadius(size, center, extra: extra) *
        FxCurves.glide.transform(progress.value.clamp(0.0, 1.0));
    return Path()..addOval(Rect.fromCircle(center: center, radius: r));
  }

  @override
  bool shouldReclip(_CircleClipper old) =>
      old.origin != origin || old.extra != extra || old.progress != progress;
}
