import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// An iOS-style scrolling wheel picker. Items curve away with perspective and
/// snap to the center; a highlight band marks the selection.
///
/// ```dart
/// FxWheelPicker(
///   items: const ['Low', 'Medium', 'High'],
///   selectedIndex: level,
///   onChanged: (i) => setState(() => level = i),
/// );
/// ```
///
/// The optional parameters below turn it into an inertial picker with a
/// capped, timed glide, keyboard and tap support (all off by default, so the
/// plain picker above behaves exactly as before):
///
/// ```dart
/// FxWheelPicker(
///   items: slots,
///   selectedIndex: slot,
///   onChanged: (i) => setState(() => slot = i),
///   height: 232,
///   itemExtent: 48,
///   cylinderRadius: 116,
///   farRowOpacity: 0.25,
///   maxGlideItems: 2.5,
///   focusable: true,
///   selectOnTap: true,
///   semanticLabel: 'Pickup time',
/// );
/// ```
class FxWheelPicker extends StatefulWidget {
  const FxWheelPicker({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
    this.height = 160,
    this.itemExtent = 40,
    this.textColor = const Color(0xFF888888),
    this.selectedColor = const Color(0xFF222222),
    this.highlightColor = const Color(0x11448AFF),
    this.maxGlideItems,
    this.settleDuration = const Duration(milliseconds: 335),
    this.settleDurationPerItem = const Duration(milliseconds: 75),
    this.cylinderRadius,
    this.farRowOpacity,
    this.focusable = false,
    this.selectOnTap = false,
    this.semanticLabel,
  }) : assert(
         maxGlideItems == null || maxGlideItems >= 0,
         'maxGlideItems must not be negative',
       ),
       assert(
         cylinderRadius == null || cylinderRadius > 0,
         'cylinderRadius must be positive',
       ),
       assert(
         farRowOpacity == null || (farRowOpacity >= 0 && farRowOpacity <= 1),
         'farRowOpacity must be within 0…1',
       );

  final List<String> items;
  final int selectedIndex;

  /// Reports the centred item. By default it fires as each item reaches the
  /// centre; with [maxGlideItems] set it fires once, when the wheel settles.
  final ValueChanged<int> onChanged;
  final double height;

  /// Height of one row; with [maxGlideItems] set, also the drag distance
  /// that moves the wheel by one item.
  final double itemExtent;
  final Color textColor;
  final Color selectedColor;
  final Color highlightColor;

  /// Turns on the inertial glide. On release the wheel glides on by
  /// `velocity × 0.25 s / itemExtent` items, capped at ± this many, lands on
  /// the nearest item with a cubic ease-out over [settleDuration] plus
  /// [settleDurationPerItem] for each item still to travel, and only then
  /// reports it through [onChanged]. Beyond the first and last item a drag
  /// meets 0.3× resistance. Under reduced motion it lands on the nearest item
  /// at once. `null` (the default) keeps the standard snapping physics.
  ///
  /// ```dart
  /// FxWheelPicker(maxGlideItems: 2.5, items: slots, selectedIndex: 2, onChanged: pick);
  /// ```
  final double? maxGlideItems;

  /// The fixed part of a settle (glide, key press or tap): it takes this
  /// plus [settleDurationPerItem] per item travelled. Used only with
  /// [maxGlideItems], [focusable] or [selectOnTap].
  ///
  /// ```dart
  /// FxWheelPicker(settleDuration: const Duration(milliseconds: 300), maxGlideItems: 2, items: s, selectedIndex: 0, onChanged: p);
  /// ```
  final Duration settleDuration;

  /// The per-item part of a settle; see [settleDuration].
  ///
  /// ```dart
  /// FxWheelPicker(settleDurationPerItem: const Duration(milliseconds: 60), maxGlideItems: 2, items: s, selectedIndex: 0, onChanged: p);
  /// ```
  final Duration settleDurationPerItem;

  /// Radius of the virtual cylinder the rows sit on. `null` keeps the
  /// default curvature (a cylinder 1.4 × [height] across).
  ///
  /// ```dart
  /// FxWheelPicker(cylinderRadius: 116, height: 232, items: s, selectedIndex: 0, onChanged: p);
  /// ```
  final double? cylinderRadius;

  /// When set, rows fade with their angle β on the cylinder:
  /// `opacity = farRowOpacity + (1 − farRowOpacity) × cos β`. `null` (the
  /// default) leaves every row opaque.
  ///
  /// ```dart
  /// FxWheelPicker(farRowOpacity: 0.25, items: s, selectedIndex: 0, onChanged: p);
  /// ```
  final double? farRowOpacity;

  /// Makes the wheel focusable: ↑ / ↓ move one item, Home / End jump to the
  /// first / last, and screen readers get an adjustable value.
  ///
  /// ```dart
  /// FxWheelPicker(focusable: true, semanticLabel: 'Time', items: s, selectedIndex: 0, onChanged: p);
  /// ```
  final bool focusable;

  /// Tapping a row brings it to the centre.
  ///
  /// ```dart
  /// FxWheelPicker(selectOnTap: true, items: s, selectedIndex: 0, onChanged: p);
  /// ```
  final bool selectOnTap;

  /// The accessible name of a [focusable] wheel.
  ///
  /// ```dart
  /// FxWheelPicker(semanticLabel: 'Pickup time', focusable: true, items: s, selectedIndex: 0, onChanged: p);
  /// ```
  final String? semanticLabel;

  @override
  State<FxWheelPicker> createState() => _FxWheelPickerState();
}

class _FxWheelPickerState extends State<FxWheelPicker> with FxMotionAware {
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: widget.selectedIndex);
  late int _current = widget.selectedIndex;

  /// Live settings read by [_GlidePhysics] (the scroll position keeps the
  /// physics instance it was created with).
  final _GlideConfig _glide = _GlideConfig();

  bool get _gliding => widget.maxGlideItems != null;

  @override
  void didUpdateWidget(covariant FxWheelPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != _current &&
        widget.selectedIndex != oldWidget.selectedIndex) {
      _current = widget.selectedIndex;
      final run = _controller.animateToItem(
        widget.selectedIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      // The parent chose this index: don't report the items scrolled past
      // on the way (completes early if the user grabs the wheel).
      _programmatic = run;
      unawaited(
        run.whenComplete(() {
          if (identical(_programmatic, run)) _programmatic = null;
        }),
      );
    }
  }

  /// The programmatic [FixedExtentScrollController.animateToItem] in flight.
  Future<void>? _programmatic;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _radius =>
      widget.cylinderRadius ?? widget.height * _defaultDiameterRatio / 2;

  /// The wheel's position in items (fractional while moving).
  double get _position => _controller.hasClients
      ? _controller.offset / widget.itemExtent
      : widget.selectedIndex.toDouble();

  /// Moves to [index] with the settle timing (keys and taps).
  void _moveTo(int index) {
    if (widget.items.isEmpty || !_controller.hasClients) return;
    final target = index.clamp(0, widget.items.length - 1);
    final distance = (target - _position).abs();
    if (distance < 1e-6) return;
    if (reduceMotion) {
      _controller.jumpToItem(target);
      return;
    }
    unawaited(
      _controller.animateToItem(
        target,
        duration: _settleTime(distance),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  Duration _settleTime(double items) =>
      widget.settleDuration + widget.settleDurationPerItem * items;

  bool _onScrollEnd(ScrollEndNotification notification) {
    if (!_controller.hasClients) return false;
    final settled = _controller.selectedItem.clamp(0, widget.items.length - 1);
    if (settled != widget.selectedIndex) widget.onChanged(settled);
    return false;
  }

  void _onTapUp(TapUpDetails details) {
    final dy = details.localPosition.dy - widget.height / 2;
    final r = _radius;
    final angle = math.asin((dy / r).clamp(-1.0, 1.0));
    final items = angle * r / widget.itemExtent;
    _moveTo((_position + items).round());
  }

  @override
  Widget build(BuildContext context) {
    _glide
      ..maxItems = widget.maxGlideItems ?? 0
      ..itemExtent = widget.itemExtent
      ..base = widget.settleDuration
      ..perItem = widget.settleDurationPerItem
      ..reduceMotion = reduceMotion;
    final fade = widget.farRowOpacity;

    Widget wheel = ListWheelScrollView.useDelegate(
      controller: _controller,
      itemExtent: widget.itemExtent,
      perspective: 0.004,
      diameterRatio: widget.cylinderRadius == null
          ? _defaultDiameterRatio
          : 2 * widget.cylinderRadius! / widget.height,
      physics: _gliding
          ? _GlidePhysics(config: _glide)
          : const FixedExtentScrollPhysics(),
      onSelectedItemChanged: (i) {
        setState(() => _current = i);
        if (_programmatic == null && !_gliding) widget.onChanged(i);
      },
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: widget.items.length,
        builder: (context, i) {
          final selected = i == _current;
          final Widget row = Center(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: selected ? 20 : 17,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                color: selected ? widget.selectedColor : widget.textColor,
              ),
              child: Text(widget.items[i]),
            ),
          );
          if (fade == null) return row;
          return AnimatedBuilder(
            animation: _controller,
            child: row,
            builder: (context, child) {
              final beta = (i - _position) * widget.itemExtent / _radius;
              final c = math.cos(beta.clamp(-math.pi / 2, math.pi / 2));
              return Opacity(opacity: fade + (1 - fade) * c, child: child);
            },
          );
        },
      ),
    );

    if (_gliding) {
      wheel = NotificationListener<ScrollEndNotification>(
        onNotification: _onScrollEnd,
        child: wheel,
      );
    }
    if (widget.selectOnTap) {
      wheel = GestureDetector(onTapUp: _onTapUp, child: wheel);
    }

    final Widget band = Center(
      child: Container(
        height: widget.itemExtent,
        decoration: BoxDecoration(
          color: widget.highlightColor,
          borderRadius: .circular(10),
        ),
      ),
    );

    if (!widget.focusable) {
      return SizedBox(
        height: widget.height,
        child: Stack(alignment: Alignment.center, children: [band, wheel]),
      );
    }

    final items = widget.items;
    final current = _current.clamp(0, math.max(0, items.length - 1)).toInt();
    return FxFocusableControl(
      enabled: items.isNotEmpty,
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.arrowUp): _WheelIntent.previous(),
        SingleActivator(LogicalKeyboardKey.arrowDown): _WheelIntent.next(),
        SingleActivator(LogicalKeyboardKey.home): _WheelIntent.first(),
        SingleActivator(LogicalKeyboardKey.end): _WheelIntent.last(),
      },
      actions: {
        _WheelIntent: CallbackAction<_WheelIntent>(
          onInvoke: (intent) {
            _moveTo(switch (intent.kind) {
              _WheelMove.previous => current - 1,
              _WheelMove.next => current + 1,
              _WheelMove.first => 0,
              _WheelMove.last => items.length - 1,
            });
            return null;
          },
        ),
      },
      builder: (context, showFocus) => Semantics(
        label: widget.semanticLabel,
        value: items.isEmpty ? null : items[current],
        increasedValue: current + 1 < items.length ? items[current + 1] : null,
        decreasedValue: current > 0 ? items[current - 1] : null,
        onIncrease: current + 1 < items.length
            ? () => _moveTo(current + 1)
            : null,
        onDecrease: current > 0 ? () => _moveTo(current - 1) : null,
        child: FxFocusRing(
          visible: showFocus,
          color: const Color(0xFF448AFF),
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: widget.height,
            child: ExcludeSemantics(
              child: Stack(
                alignment: Alignment.center,
                children: [band, wheel],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const double _defaultDiameterRatio = 1.4;

enum _WheelMove { previous, next, first, last }

class _WheelIntent extends Intent {
  const _WheelIntent.previous() : kind = _WheelMove.previous;
  const _WheelIntent.next() : kind = _WheelMove.next;
  const _WheelIntent.first() : kind = _WheelMove.first;
  const _WheelIntent.last() : kind = _WheelMove.last;

  final _WheelMove kind;
}

class _GlideConfig {
  double maxItems = 0;
  double itemExtent = 40;
  Duration base = Duration.zero;
  Duration perItem = Duration.zero;
  bool reduceMotion = false;
}

/// Inertial wheel physics: a capped glide, then a timed cubic ease-out onto
/// the nearest item; 0.3× drag resistance beyond the ends.
class _GlidePhysics extends ScrollPhysics {
  const _GlidePhysics({required this.config, super.parent});

  final _GlideConfig config;

  static const double _glideTime = 0.25;
  static const double _resistance = 0.3;

  @override
  _GlidePhysics applyTo(ScrollPhysics? ancestor) =>
      _GlidePhysics(config: config, parent: buildParent(ancestor));

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    // A positive offset moves towards the start. The part of it that goes
    // past the first / last item only counts 0.3×.
    final room = offset > 0
        ? position.pixels - position.minScrollExtent
        : position.maxScrollExtent - position.pixels;
    final inside = math.max(0.0, room);
    final amount = offset.abs();
    if (amount <= inside) return offset;
    return offset.sign * (inside + (amount - inside) * _resistance);
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) => 0;

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final extent = config.itemExtent;
    final last = (position.maxScrollExtent / extent).round();
    final now = position.pixels / extent;
    final max = config.maxItems;
    final glide = config.reduceMotion
        ? 0.0
        : (velocity * _glideTime / extent).clamp(-max, max);
    final target = (now + glide).round().clamp(0, math.max(0, last));
    final to = target * extent;
    final tolerance = toleranceFor(position);
    if ((to - position.pixels).abs() < tolerance.distance) return null;
    final items = (target - now).abs();
    final seconds = config.reduceMotion
        ? 0.0
        : (config.base + config.perItem * items).inMicroseconds / 1e6;
    return _SettleSimulation(
      position.pixels,
      to,
      seconds,
      tolerance: tolerance,
    );
  }
}

/// Moves from [from] to [to] over [seconds] with [Curves.easeOutCubic].
class _SettleSimulation extends Simulation {
  _SettleSimulation(this.from, this.to, this.seconds, {super.tolerance});

  final double from;
  final double to;
  final double seconds;

  @override
  double x(double time) {
    if (seconds <= 0 || time >= seconds) return to;
    return from + (to - from) * Curves.easeOutCubic.transform(time / seconds);
  }

  @override
  double dx(double time) {
    if (seconds <= 0 || time >= seconds) return 0;
    const h = 1e-3;
    return (x(time + h) - x(time)) / h;
  }

  @override
  bool isDone(double time) => time >= seconds;
}
