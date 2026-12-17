import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// Opens and closes an [FxSwipeReveal] from code — e.g. from a row's "⋮"
/// button — and tells listeners when it opens or closes.
///
/// ```dart
/// final controller = FxSwipeRevealController();
/// // …
/// IconButton(onPressed: controller.toggle, icon: const Icon(Icons.more_vert));
/// ```
class FxSwipeRevealController extends ChangeNotifier {
  /// Creates a controller, closed unless [isOpen].
  ///
  /// ```dart
  /// final controller = FxSwipeRevealController(isOpen: true);
  /// ```
  FxSwipeRevealController({this._isOpen = false});

  bool _isOpen;

  /// Whether the row is (or is settling) open.
  ///
  /// ```dart
  /// if (controller.isOpen) controller.close();
  /// ```
  bool get isOpen => _isOpen;

  /// Opens the row.
  ///
  /// ```dart
  /// controller.open();
  /// ```
  void open() => _set(true);

  /// Closes the row.
  ///
  /// ```dart
  /// controller.close();
  /// ```
  void close() => _set(false);

  /// Opens a closed row, closes an open one.
  ///
  /// ```dart
  /// controller.toggle();
  /// ```
  void toggle() => _set(!_isOpen);

  void _set(bool value) {
    if (value == _isOpen) return;
    _isOpen = value;
    notifyListeners();
  }
}

/// A list row that slides aside, under the finger, to reveal [actions]
/// behind it (e.g. a delete button) — and never acts on its own: an action
/// runs only when its button is pressed.
///
/// The row slides toward the reading direction's end (left under RTL, right
/// under LTR), uncovering [actions] at the start edge. While dragged it
/// follows the finger exactly, up to [maxExtent]; on release it settles open
/// at [openExtent] if it was dragged at least [openThreshold] or flung
/// toward open faster than [openVelocity], and closed otherwise, over
/// [settleDuration] (springy when opening). A drag is only claimed once it
/// has moved [slop] sideways before a surrounding vertical list claims it,
/// so vertical scrolling keeps working. Escape closes an open row.
///
/// The open state is shared with an optional [controller]; [onOpenChanged]
/// reports every change. [actions] can take focus only while open. Under
/// the OS "reduce motion" setting the row still follows the finger but
/// settles at once.
///
/// ```dart
/// FxSwipeReveal(
///   actions: DeleteButton(onPressed: () => remove(coupon)),
///   child: CouponTile(coupon),
/// );
/// ```
class FxSwipeReveal extends StatefulWidget {
  const FxSwipeReveal({
    super.key,
    required this.child,
    required this.actions,
    this.controller,
    this.onOpenChanged,
    this.maxExtent = 90,
    this.openExtent = 80,
    this.slop = 12,
    this.openThreshold = 40,
    this.openVelocity = 300,
    this.settleDuration = const Duration(milliseconds: 360),
  }) : assert(openExtent <= maxExtent),
       assert(slop >= 0);

  /// The row itself.
  final Widget child;

  /// What the row uncovers, laid out [openExtent] wide at the start edge,
  /// behind the row.
  ///
  /// ```dart
  /// FxSwipeReveal(actions: deleteButton, child: tile);
  /// ```
  final Widget actions;

  /// Opens and closes the row from outside, and holds its open state.
  ///
  /// ```dart
  /// FxSwipeReveal(controller: controller, actions: delete, child: tile);
  /// ```
  final FxSwipeRevealController? controller;

  /// Called with `true` when the row opens and `false` when it closes,
  /// whatever opened or closed it.
  ///
  /// ```dart
  /// FxSwipeReveal(onOpenChanged: (open) => log(open), actions: a, child: c);
  /// ```
  final ValueChanged<bool>? onOpenChanged;

  /// The furthest the row can be dragged aside, in logical pixels. Defaults
  /// to 90.
  ///
  /// ```dart
  /// FxSwipeReveal(maxExtent: 120, openExtent: 100, actions: a, child: c);
  /// ```
  final double maxExtent;

  /// Where an open row rests, in logical pixels — also the width given to
  /// [actions]. Defaults to 80.
  ///
  /// ```dart
  /// FxSwipeReveal(openExtent: 72, actions: a, child: c);
  /// ```
  final double openExtent;

  /// How far, in logical pixels, a touch must move sideways before the row
  /// claims the drag. Defaults to 12.
  ///
  /// ```dart
  /// FxSwipeReveal(slop: 16, actions: a, child: c);
  /// ```
  final double slop;

  /// How far, in logical pixels, a released row must be open to settle
  /// open. Defaults to 40.
  ///
  /// ```dart
  /// FxSwipeReveal(openThreshold: 30, actions: a, child: c);
  /// ```
  final double openThreshold;

  /// Release speed toward open, in logical pixels per second, above which
  /// the row settles open however far it was dragged. Defaults to 300.
  ///
  /// ```dart
  /// FxSwipeReveal(openVelocity: 500, actions: a, child: c);
  /// ```
  final double openVelocity;

  /// How long the row takes to settle after release. Defaults to 360ms.
  ///
  /// ```dart
  /// FxSwipeReveal(
  ///   settleDuration: const Duration(milliseconds: 250),
  ///   actions: a,
  ///   child: c,
  /// );
  /// ```
  final Duration settleDuration;

  @override
  State<FxSwipeReveal> createState() => _FxSwipeRevealState();
}

class _FxSwipeRevealState extends State<FxSwipeReveal>
    with SingleTickerProviderStateMixin, FxMotionAware {
  FxSwipeRevealController? _ownController;
  FxSwipeRevealController get _controller =>
      widget.controller ?? (_ownController ??= FxSwipeRevealController());

  /// How far the row is pushed toward the end, in logical pixels.
  late final AnimationController _extent;

  /// The open state last reported through [FxSwipeReveal.onOpenChanged].
  late bool _wasOpen;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _wasOpen = _controller.isOpen;
    _extent = AnimationController.unbounded(
      vsync: this,
      value: _wasOpen ? widget.openExtent : 0,
    );
    _controller.addListener(_onController);
  }

  @override
  void didUpdateWidget(covariant FxSwipeReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownController)?.removeListener(_onController);
      _controller.addListener(_onController);
      _onController();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onController);
    _ownController?.dispose();
    _extent.dispose();
    super.dispose();
  }

  void _onController() {
    final open = _controller.isOpen;
    if (!_dragging) _settle();
    if (open != _wasOpen) {
      _wasOpen = open;
      setState(() {});
      widget.onOpenChanged?.call(open);
    }
  }

  void _settle() {
    final open = _controller.isOpen;
    final target = open ? widget.openExtent : 0.0;
    if (reduceMotion || widget.settleDuration == Duration.zero) {
      _extent.value = target;
      return;
    }
    _extent.animateTo(
      target,
      duration: widget.settleDuration,
      curve: open ? FxCurves.springBack : FxCurves.glide,
    );
  }

  bool get _rtl => Directionality.maybeOf(context) == TextDirection.rtl;

  void _onStart(DragStartDetails details) {
    _dragging = true;
    _extent.stop();
  }

  void _onUpdate(DragUpdateDetails details) {
    // Toward the end is positive: right under LTR, left under RTL.
    final delta = details.primaryDelta ?? 0;
    final next = _extent.value + (_rtl ? -delta : delta);
    _extent.value = next.clamp(0.0, widget.maxExtent);
  }

  void _onEnd(DragEndDetails details) {
    _dragging = false;
    final raw = details.primaryVelocity ?? 0;
    final velocity = _rtl ? -raw : raw;
    final open =
        velocity > widget.openVelocity ||
        (velocity >= -widget.openVelocity &&
            _extent.value >= widget.openThreshold);
    if (open) {
      _controller.open();
    } else {
      _controller.close();
    }
    // Settle even if the open state didn't change.
    _settle();
  }

  void _onCancel() {
    _dragging = false;
    _settle();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _controller.isOpen) {
      _controller.close();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final open = _controller.isOpen;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: ClipRect(
        child: Stack(
          // The row lays out exactly as it would on its own.
          fit: StackFit.passthrough,
          children: [
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: widget.openExtent,
              child: ExcludeFocus(
                excluding: !open,
                child: ExcludeSemantics(
                  excluding: !open,
                  child: widget.actions,
                ),
              ),
            ),
            RawGestureDetector(
              gestures: <Type, GestureRecognizerFactory>{
                HorizontalDragGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      HorizontalDragGestureRecognizer
                    >(() => HorizontalDragGestureRecognizer(), (recognizer) {
                      recognizer
                        ..dragStartBehavior = DragStartBehavior.down
                        ..gestureSettings = DeviceGestureSettings(
                          touchSlop: widget.slop,
                        )
                        ..onStart = _onStart
                        ..onUpdate = _onUpdate
                        ..onEnd = _onEnd
                        ..onCancel = _onCancel;
                    }),
              },
              child: AnimatedBuilder(
                animation: _extent,
                child: widget.child,
                builder: (context, child) {
                  final dx = _rtl ? -_extent.value : _extent.value;
                  return Transform.translate(
                    offset: Offset(dx, 0),
                    child: child,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
