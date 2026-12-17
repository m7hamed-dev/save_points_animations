import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// Moves an [FxSnapSheet] between its snaps from code, via
/// [FxSnapSheet.controller].
///
/// ```dart
/// final sheet = FxSnapSheetController();
/// FxSnapSheet(controller: sheet, body: page, child: details);
/// sheet.snapTo(0); // e.g. from a close button
/// ```
class FxSnapSheetController {
  _FxSnapSheetState? _state;

  /// The index in [FxSnapSheet.snapOffsets] the sheet is at or settling to.
  int get index => _state?._index ?? 0;

  /// Settles the sheet at [FxSnapSheet.snapOffsets]`[index]`.
  void snapTo(int index) => _state?._snapTo(index);
}

/// A fixed-height bottom sheet that slides over a [body] and snaps between
/// pixel offsets, with a scrim and a slight shrink of the [body] as it opens.
///
/// Each entry of [snapOffsets] says how far the sheet sits below its fully
/// open position, in logical pixels (0 = fully open). Drag the sheet (any
/// part that does not scroll or drag itself) and let go: it settles on the
/// snap nearest to where the release velocity would carry it, at least one
/// snap further when the release is faster than [flingVelocity]. Tapping
/// the handle steps through the snaps in order; Escape collapses it.
///
/// Between the two most open snaps the [body] dims under a scrim (up to
/// [scrimOpacity]) and shrinks toward [backdropScale] around its top. While
/// the scrim shows, the [body] takes no taps or focus, and a tap on the
/// scrim steps the sheet back one snap.
///
/// Use it instead of `FxDraggableSheet`, which resizes itself between
/// fractions of the screen, when the sheet keeps its height and slides, or
/// when it should own the dimmed backdrop.
///
/// ```dart
/// FxSnapSheet(
///   body: const WalletPage(),
///   child: const WalletDetails(),
/// );
/// ```
class FxSnapSheet extends StatefulWidget {
  /// Creates a snapping sheet over [body].
  const FxSnapSheet({
    super.key,
    required this.body,
    required this.child,
    this.height = 306,
    this.snapOffsets = const [227, 138, 0],
    this.initialSnap = 0,
    this.controller,
    this.onSnapChanged,
    this.settleDuration = const Duration(milliseconds: 390),
    this.settleCurve = FxCurves.springBack,
    this.flingVelocity = 600,
    this.projection = const Duration(milliseconds: 180),
    this.color = const Color(0xFFFFFFFF),
    this.handleColor = const Color(0xFFD0D0D0),
    this.scrimColor = const Color(0xFF000000),
    this.scrimOpacity = 0.32,
    this.backdropScale = 0.935,
    this.borderRadius = 24,
    this.handleLabel = 'Details',
    this.snapLabels,
  }) : assert(initialSnap >= 0);

  /// The page behind the sheet.
  ///
  /// ```dart
  /// FxSnapSheet(body: const WalletPage(), child: details);
  /// ```
  final Widget body;

  /// The sheet's content, below its handle.
  ///
  /// ```dart
  /// FxSnapSheet(body: page, child: const Text('Recent transactions'));
  /// ```
  final Widget child;

  /// The sheet's height in logical pixels, handle included (default 306).
  ///
  /// ```dart
  /// FxSnapSheet(height: 360, body: page, child: details);
  /// ```
  final double height;

  /// The snaps, as distances below the fully open position in logical
  /// pixels (default 227, 138 and 0: handle only, part, full). Handle taps
  /// step through them in this order.
  ///
  /// ```dart
  /// FxSnapSheet(snapOffsets: const [240, 0], body: page, child: details);
  /// ```
  final List<double> snapOffsets;

  /// The snap the sheet starts at (default 0).
  ///
  /// ```dart
  /// FxSnapSheet(initialSnap: 1, body: page, child: details);
  /// ```
  final int initialSnap;

  /// Moves the sheet from code.
  ///
  /// ```dart
  /// FxSnapSheet(controller: sheet, body: page, child: details);
  /// ```
  final FxSnapSheetController? controller;

  /// Called with the index of the snap the sheet is heading to, once per
  /// change.
  ///
  /// ```dart
  /// FxSnapSheet(onSnapChanged: (i) => print(i), body: page, child: details);
  /// ```
  final ValueChanged<int>? onSnapChanged;

  /// How long settling on a snap takes (default 390ms; instant under
  /// reduced motion).
  ///
  /// ```dart
  /// FxSnapSheet(settleDuration: const Duration(milliseconds: 300), body: p, child: c);
  /// ```
  final Duration settleDuration;

  /// The easing of the settle (default [FxCurves.springBack]).
  ///
  /// ```dart
  /// FxSnapSheet(settleCurve: FxCurves.glide, body: page, child: details);
  /// ```
  final Curve settleCurve;

  /// Release speed, in logical pixels per second, above which the sheet
  /// moves at least one snap in the direction of the flick (default 600).
  ///
  /// ```dart
  /// FxSnapSheet(flingVelocity: 800, body: page, child: details);
  /// ```
  final double flingVelocity;

  /// How far ahead the release velocity is projected to pick the snap
  /// (default 180ms of travel).
  ///
  /// ```dart
  /// FxSnapSheet(projection: Duration.zero, body: page, child: details);
  /// ```
  final Duration projection;

  /// The sheet's background.
  ///
  /// ```dart
  /// FxSnapSheet(color: const Color(0xFF1C1C1F), body: page, child: details);
  /// ```
  final Color color;

  /// The color of the grab handle.
  ///
  /// ```dart
  /// FxSnapSheet(handleColor: const Color(0xFF555555), body: p, child: c);
  /// ```
  final Color handleColor;

  /// The scrim's color, at full strength (default black).
  ///
  /// ```dart
  /// FxSnapSheet(scrimColor: const Color(0xFF000000), body: page, child: c);
  /// ```
  final Color scrimColor;

  /// The scrim's opacity with the sheet fully open (default 0.32).
  ///
  /// ```dart
  /// FxSnapSheet(scrimOpacity: 0.4, body: page, child: details);
  /// ```
  final double scrimOpacity;

  /// The [body]'s scale with the sheet fully open (default 0.935). Not
  /// applied under reduced motion.
  ///
  /// ```dart
  /// FxSnapSheet(backdropScale: 1, body: page, child: details);
  /// ```
  final double backdropScale;

  /// The radius of the sheet's top corners.
  ///
  /// ```dart
  /// FxSnapSheet(borderRadius: 16, body: page, child: details);
  /// ```
  final double borderRadius;

  /// What a screen reader calls the handle (default 'Details').
  ///
  /// ```dart
  /// FxSnapSheet(handleLabel: 'التفاصيل', body: page, child: details);
  /// ```
  final String handleLabel;

  /// One screen-reader value per snap, such as 'collapsed', 'partial' and
  /// 'expanded'. Null (the default) announces the position as "2 of 3".
  ///
  /// ```dart
  /// FxSnapSheet(snapLabels: const ['مطوية', 'جزئية', 'موسّعة'], body: p, child: c);
  /// ```
  final List<String>? snapLabels;

  @override
  State<FxSnapSheet> createState() => _FxSnapSheetState();
}

class _FxSnapSheetState extends State<FxSnapSheet>
    with SingleTickerProviderStateMixin {
  /// Resistance past the first and last snaps.
  static const double _resistance = 0.3;

  /// Extra sheet below the screen edge, shown when the settle overshoots.
  static const double _underlap = 48;

  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
    value: widget.snapOffsets[widget.initialSnap],
  );
  late int _index = widget.initialSnap;
  bool _covered = false;

  double get _min => widget.snapOffsets.reduce((a, b) => a < b ? a : b);
  double get _max => widget.snapOffsets.reduce((a, b) => a > b ? a : b);

  /// The second most open snap, where the scrim starts.
  double get _partial {
    final sorted = [...widget.snapOffsets]..sort();
    return sorted.length > 1 ? sorted[1] : sorted.first;
  }

  /// 0 at or below the partial snap, 1 fully open.
  double _openness(double offset) {
    final span = _partial - _min;
    if (span <= 0) return 0;
    return ((_partial - offset) / span).clamp(0.0, 1.0);
  }

  @override
  void initState() {
    super.initState();
    assert(widget.snapOffsets.isNotEmpty, 'FxSnapSheet needs a snap.');
    assert(widget.initialSnap < widget.snapOffsets.length);
    widget.controller?._state = this;
    _offset.addListener(_syncCovered);
    _covered = _openness(_offset.value) > 0;
  }

  @override
  void didUpdateWidget(covariant FxSnapSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
    if (_index >= widget.snapOffsets.length) {
      _snapTo(widget.snapOffsets.length - 1);
    }
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _offset.dispose();
    super.dispose();
  }

  void _syncCovered() {
    final covered = _openness(_offset.value) > 0;
    if (covered != _covered) setState(() => _covered = covered);
  }

  void _snapTo(int index) {
    if (!mounted || index < 0 || index >= widget.snapOffsets.length) return;
    if (index != _index) {
      setState(() => _index = index);
      widget.onSnapChanged?.call(index);
    }
    final target = widget.snapOffsets[index];
    if (fxReduceMotion(context)) {
      _offset.stop();
      _offset.value = target;
      return;
    }
    unawaited(
      _offset.animateTo(
        target,
        duration: widget.settleDuration,
        curve: widget.settleCurve,
      ),
    );
  }

  void _onDragStart(DragStartDetails _) => _offset.stop();

  void _onDragUpdate(DragUpdateDetails d) {
    final dy = d.primaryDelta ?? 0;
    final next = _offset.value + dy;
    // Past the ends the sheet moves at a fraction of the finger.
    final outside = next < _min || next > _max;
    _offset.value = _offset.value + (outside ? dy * _resistance : dy);
  }

  void _onDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final current = _offset.value;
    final seconds = widget.projection.inMicroseconds / 1e6;
    final projected = current + v * seconds;
    var best = 0;
    for (var i = 1; i < widget.snapOffsets.length; i++) {
      if ((widget.snapOffsets[i] - projected).abs() <
          (widget.snapOffsets[best] - projected).abs()) {
        best = i;
      }
    }
    if (v.abs() > widget.flingVelocity) {
      // A flick moves at least to the next snap in its direction.
      int? next;
      for (var i = 0; i < widget.snapOffsets.length; i++) {
        final s = widget.snapOffsets[i];
        final ahead = v > 0 ? s > current + 0.5 : s < current - 0.5;
        if (!ahead) continue;
        if (next == null ||
            (s - current).abs() < (widget.snapOffsets[next] - current).abs()) {
          next = i;
        }
      }
      final target = widget.snapOffsets[best];
      if (next != null) {
        final reachesNext = v > 0
            ? target >= widget.snapOffsets[next]
            : target <= widget.snapOffsets[next];
        if (!reachesNext) best = next;
      }
    }
    _snapTo(best);
  }

  void _cycle() => _snapTo((_index + 1) % widget.snapOffsets.length);

  void _collapse() {
    var most = 0;
    for (var i = 1; i < widget.snapOffsets.length; i++) {
      if (widget.snapOffsets[i] > widget.snapOffsets[most]) most = i;
    }
    _snapTo(most);
  }

  /// A tap on the scrim steps back to the partial snap.
  void _onScrimTap() {
    final partial = widget.snapOffsets.indexOf(_partial);
    if (partial >= 0) _snapTo(partial);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _offset.value < _max) {
      _collapse();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final reduce = fxReduceMotion(context);
    final radius = Radius.circular(widget.borderRadius);
    final labels = widget.snapLabels;
    final value = labels != null && _index < labels.length
        ? labels[_index]
        : '${_index + 1} / ${widget.snapOffsets.length}';

    final handle = FxFocusableControl(
      enabled: true,
      onActivate: _cycle,
      builder: (context, showFocus) => Semantics(
        container: true,
        button: true,
        label: widget.handleLabel,
        value: value,
        onTap: _cycle,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: _cycle,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            alignment: Alignment.center,
            child: FxFocusRing(
              visible: showFocus,
              color: widget.handleColor,
              borderRadius: .circular(3),
              child: Container(
                width: 42,
                height: 5,
                decoration: BoxDecoration(
                  color: widget.handleColor,
                  borderRadius: .circular(3),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final sheet = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Track from where the finger landed, slop included.
        dragStartBehavior: DragStartBehavior.down,
        onVerticalDragStart: _onDragStart,
        onVerticalDragUpdate: _onDragUpdate,
        onVerticalDragEnd: _onDragEnd,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.vertical(top: radius),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 20,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: _underlap),
            child: Column(
              children: [
                handle,
                Expanded(child: widget.child),
              ],
            ),
          ),
        ),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: _covered,
          child: ExcludeFocus(
            excluding: _covered,
            child: ExcludeSemantics(
              excluding: _covered,
              child: AnimatedBuilder(
                animation: _offset,
                child: widget.body,
                builder: (context, child) {
                  if (reduce || widget.backdropScale == 1) return child!;
                  final t = _openness(_offset.value);
                  return Transform.scale(
                    scale: 1 + (widget.backdropScale - 1) * t,
                    alignment: Alignment.topCenter,
                    child: child,
                  );
                },
              ),
            ),
          ),
        ),
        AnimatedBuilder(
          animation: _offset,
          builder: (context, _) {
            final t = _openness(_offset.value);
            if (t <= 0) return const SizedBox.shrink();
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _onScrimTap,
              child: ColoredBox(
                color: widget.scrimColor.withValues(
                  alpha: widget.scrimColor.a * widget.scrimOpacity * t,
                ),
              ),
            );
          },
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -_underlap,
          height: widget.height + _underlap,
          child: AnimatedBuilder(
            animation: _offset,
            child: sheet,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, _offset.value),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}
