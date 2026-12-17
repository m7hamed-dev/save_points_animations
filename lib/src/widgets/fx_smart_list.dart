import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/core/fx_motion_specs.dart';
import 'package:save_points_animations/src/widgets/fx_layout_morph.dart';

/// Builds one item of an [FxSmartList].
///
/// `animation` rests at 1. It rises from 0 while the item enters, and runs
/// back toward 0 (with status [AnimationStatus.reverse]) while it leaves.
typedef FxSmartListItemBuilder<T> =
    Widget Function(BuildContext context, T item, Animation<double> animation);

/// A column of items that animates insertions, removals and reorders while
/// every item keeps its identity.
///
/// The list is app-owned: pass the current [items] and change them from
/// outside (add, remove, sort). [idOf] gives each item a stable identity, so
/// an item's widget (and state) follows it wherever it moves — a delete
/// button always deletes the item drawn in its own card.
///
/// * **Insert:** the new item rises into place (19 px below, scale 0.965,
///   transparent → in place over 490 ms) while the others slide to their new
///   positions over 520 ms, starting in the same frame.
/// * **Remove:** the item slides 42 % of its width toward the end edge
///   (left in RTL, right in LTR), shrinks to 0.91 and fades out over 260 ms;
///   then the items after it slide up to close the gap over 520 ms. A
///   leaving item ignores touches, so it can't be removed twice.
/// * **Reorder:** every item slides from its old rect to its new one.
///
/// Changing the list mid-flight starts each item from where it is drawn
/// right now. Heights are measured after layout, so large text just works.
/// Under reduced motion inserts and removals fade lightly (150 ms) and
/// reorders jump.
///
/// ```dart
/// FxSmartList<Coupon>(
///   items: _coupons,
///   idOf: (c) => c.code,
///   itemBuilder: (context, coupon, animation) => CouponCard(
///     coupon,
///     onDelete: () => setState(() => _coupons.remove(coupon)),
///   ),
///   emptyBuilder: (context) => const Text('No coupons'),
/// );
/// ```
class FxSmartList<T> extends StatefulWidget {
  /// Creates a smart list over [items].
  const FxSmartList({
    super.key,
    required this.items,
    required this.idOf,
    required this.itemBuilder,
    this.emptyBuilder,
    this.onRemoveAnimationEnd,
    this.spacing = 12,
    this.insertDuration = FxMotionSpecs.riseDuration,
    this.moveDuration = const Duration(milliseconds: 520),
    this.removeDuration = const Duration(milliseconds: 260),
    this.removeOffset = 0.42,
    this.removeScale = 0.91,
    this.curve = FxCurves.glide,
  });

  /// The items, in display order.
  final List<T> items;

  /// A stable identity for an item (e.g. its database id).
  final Object Function(T item) idOf;

  /// Builds an item; see [FxSmartListItemBuilder].
  final FxSmartListItemBuilder<T> itemBuilder;

  /// Shown, rising in, once the last item has left. Nothing when null.
  final WidgetBuilder? emptyBuilder;

  /// Called with an item's id when its leave animation has finished. The
  /// item was already gone from [items] when the animation started.
  final ValueChanged<Object>? onRemoveAnimationEnd;

  /// Vertical gap between items.
  final double spacing;

  /// How long an inserted item takes to rise in.
  final Duration insertDuration;

  /// How long items take to slide to a new position.
  final Duration moveDuration;

  /// How long a removed item takes to leave.
  final Duration removeDuration;

  /// How far a removed item slides toward the end edge, as a fraction of its
  /// width.
  final double removeOffset;

  /// The scale a removed item shrinks to.
  final double removeScale;

  /// Easing of slides, entrances and exits.
  final Curve curve;

  @override
  State<FxSmartList<T>> createState() => _FxSmartListState<T>();
}

class _Entry<T> {
  _Entry(this.id, this.item, this.enter, this.exit);

  final Object id;
  T item;
  final AnimationController enter;
  final AnimationController exit;
  bool removing = false;
  bool disposed = false;

  void dispose() {
    if (disposed) return;
    disposed = true;
    enter.dispose();
    exit.dispose();
  }
}

class _FxSmartListState<T> extends State<FxSmartList<T>>
    with TickerProviderStateMixin, FxMotionAware {
  static const Duration _lightFade = Duration(milliseconds: 150);

  late final FxFlipController _flip = FxFlipController(
    vsync: this,
    duration: widget.moveDuration,
    curve: widget.curve,
  );
  late final AnimationController _empty = AnimationController(
    vsync: this,
    duration: FxMotionSpecs.riseDuration,
    value: 1,
  );
  final List<_Entry<T>> _entries = <_Entry<T>>[];

  @override
  void initState() {
    super.initState();
    for (final item in widget.items) {
      _entries.add(_newEntry(item, entering: false));
    }
  }

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    _flip.enabled = !reduceMotion;
    _empty.duration = reduceMotion ? _lightFade : FxMotionSpecs.riseDuration;
    for (final e in _entries) {
      _time(e);
    }
  }

  void _time(_Entry<T> e) {
    e.enter.duration = reduceMotion ? _lightFade : widget.insertDuration;
    e.exit.duration = reduceMotion ? _lightFade : widget.removeDuration;
  }

  _Entry<T> _newEntry(T item, {required bool entering}) {
    final entry = _Entry<T>(
      widget.idOf(item),
      item,
      AnimationController(vsync: this, value: entering ? 0 : 1),
      AnimationController(vsync: this),
    );
    _time(entry);
    entry.exit.addStatusListener((status) {
      if (status == AnimationStatus.completed) _finishRemoval(entry);
    });
    if (entering) entry.enter.forward();
    return entry;
  }

  void _finishRemoval(_Entry<T> entry) {
    if (!mounted || !entry.removing || !_entries.contains(entry)) return;
    _flip.capture();
    setState(() => _entries.remove(entry));
    if (_entries.isEmpty) _empty.forward(from: 0);
    // Not from inside the controller's own status callback.
    SchedulerBinding.instance.addPostFrameCallback((_) => entry.dispose());
    widget.onRemoveAnimationEnd?.call(entry.id);
  }

  @override
  void didUpdateWidget(FxSmartList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _flip
      ..duration = widget.moveDuration
      ..curve = widget.curve;
    for (final e in _entries) {
      _time(e);
    }

    final byId = <Object, _Entry<T>>{for (final e in _entries) e.id: e};
    final next = <_Entry<T>>[];
    final present = <Object>{};
    for (final item in widget.items) {
      final id = widget.idOf(item);
      present.add(id);
      final existing = byId[id];
      if (existing != null) {
        existing.item = item;
        next.add(existing);
      } else {
        next.add(_newEntry(item, entering: true));
      }
    }

    // Nothing moved, entered or left: just refresh the items.
    final unchanged =
        next.length == _entries.length &&
        !_entries.any((e) => e.removing) &&
        Iterable<int>.generate(
          next.length,
        ).every((i) => identical(next[i], _entries[i]));
    if (unchanged) return;

    _flip.capture();

    // Leaving entries stay where they were: after their old predecessor.
    for (var i = 0; i < _entries.length; i++) {
      final e = _entries[i];
      if (present.contains(e.id)) continue;
      if (!e.removing) {
        e.removing = true;
        e.exit.forward();
      }
      var at = 0;
      for (var j = i - 1; j >= 0; j--) {
        final k = next.indexOf(_entries[j]);
        if (k >= 0) {
          at = k + 1;
          break;
        }
      }
      next.insert(at, e);
    }

    // An id that comes back while leaving returns from where it is.
    for (final e in next) {
      if (e.removing && present.contains(e.id)) {
        e.removing = false;
        e.exit.reverse();
      }
    }

    _entries
      ..clear()
      ..addAll(next);
    if (_entries.isNotEmpty) _empty.value = 1;
  }

  @override
  void dispose() {
    for (final e in _entries) {
      e.dispose();
    }
    _flip.dispose();
    _empty.dispose();
    super.dispose();
  }

  Widget _buildEntry(BuildContext context, _Entry<T> e, bool rtl) {
    final Animation<double> animation = e.removing
        ? ReverseAnimation(e.exit)
        : e.enter;
    Widget child = widget.itemBuilder(context, e.item, animation);

    final exitCurve = reduceMotion ? FxCurves.smoothStep : widget.curve;
    final towardEnd = rtl ? -1.0 : 1.0;
    child = AnimatedBuilder(
      animation: e.exit,
      child: child,
      builder: (context, child) {
        final t = exitCurve.transform(e.exit.value);
        final slide = reduceMotion ? 0.0 : widget.removeOffset * t;
        final scale = reduceMotion ? 1.0 : 1 - (1 - widget.removeScale) * t;
        return Opacity(
          opacity: (1 - t).clamp(0.0, 1.0),
          child: FractionalTranslation(
            translation: Offset(towardEnd * slide, 0),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );

    child = reduceMotion
        ? FadeTransition(
            opacity: e.enter.drive(CurveTween(curve: FxCurves.smoothStep)),
            child: child,
          )
        : FxMotionSpecs.rise(e.enter, child: child);

    return IgnorePointer(
      ignoring: e.removing,
      child: ExcludeSemantics(excluding: e.removing, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_entries.isEmpty) {
      final builder = widget.emptyBuilder;
      if (builder == null) return const SizedBox.shrink();
      final empty = builder(context);
      return reduceMotion
          ? FadeTransition(
              opacity: _empty.drive(CurveTween(curve: FxCurves.smoothStep)),
              child: empty,
            )
          : FxMotionSpecs.rise(_empty, child: empty);
    }
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    return FxFlipRoot(
      controller: _flip,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: widget.spacing,
        children: [
          for (final e in _entries)
            FxFlipItem(
              key: ValueKey<Object>(e.id),
              id: e.id,
              controller: _flip,
              child: _buildEntry(context, e, rtl),
            ),
        ],
      ),
    );
  }
}
