import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_motion.dart';

/// Throws the top card of an [FxSwipeCards] from code, for example from
/// "previous" / "next" buttons or the arrow keys.
///
/// ```dart
/// final deck = FxSwipeCardsController();
/// FxSwipeCards(controller: deck, cards: offers);
/// deck.swipe(toRight: true);
/// ```
class FxSwipeCardsController {
  _FxSwipeCardsState? _state;

  /// Throws the top card out to the right ([toRight]) or the left, as if it
  /// had been swiped past the threshold.
  void swipe({required bool toRight}) => _state?._throw(toRight);
}

/// A swipeable card deck (Tinder-style) — drag the top card away and the next
/// scales up into place.
///
/// By default one card waits behind the top one. Set [visibleCards],
/// [stackLift], [stackScaleStep] and [stackTilt] to fan a deeper stack, and
/// [promoteDuration] so the cards behind step forward on their own after a
/// throw (the next card can then be dragged while the last one is still
/// flying). With [loop] a thrown card goes to the back of the deck.
///
/// ```dart
/// FxSwipeCards(
///   cards: profiles.map((p) => ProfileCard(p)).toList(),
///   onSwiped: (index, toRight) => record(index, toRight),
/// );
/// ```
class FxSwipeCards extends StatefulWidget {
  const FxSwipeCards({
    super.key,
    required this.cards,
    this.onSwiped,
    this.threshold = 0.32,
    this.flingVelocity = 700,
    this.flingMinDistance = 0,
    this.maxRotation,
    this.loop = false,
    this.visibleCards = 2,
    this.stackLift = 0,
    this.stackScaleStep = 0.08,
    this.stackTilt = 0,
    this.throwDuration = const Duration(milliseconds: 300),
    this.returnDuration = const Duration(milliseconds: 300),
    this.promoteDuration,
    this.throwCurve = Curves.easeOut,
    this.returnCurve = Curves.easeOut,
    this.controller,
  }) : assert(visibleCards >= 1);

  final List<Widget> cards;

  /// Called when a card leaves the deck (`toRight` = swiped rightward).
  final void Function(int index, bool toRight)? onSwiped;

  /// Fraction of width past which release dismisses the card.
  final double threshold;

  /// Release speed, in logical pixels/second, above which the card is flung
  /// regardless of how far it was dragged (default 700).
  final double flingVelocity;

  /// How far, in logical pixels, a card must have been dragged for a fast
  /// release ([flingVelocity]) to throw it. The default, 0, throws any fast
  /// release.
  ///
  /// ```dart
  /// FxSwipeCards(flingVelocity: 550, flingMinDistance: 25, cards: offers);
  /// ```
  final double flingMinDistance;

  /// The largest tilt of a dragged card, in radians, reached when it is
  /// dragged a full width. Null (the default) tilts 0.3 radians per width,
  /// without a limit.
  ///
  /// ```dart
  /// FxSwipeCards(maxRotation: 22 * math.pi / 180, cards: offers);
  /// ```
  final double? maxRotation;

  /// Whether a thrown card goes to the back of the deck, so the deck never
  /// runs out (default false).
  ///
  /// ```dart
  /// FxSwipeCards(loop: true, cards: offers);
  /// ```
  final bool loop;

  /// How many cards are drawn, the top one included (default 2).
  ///
  /// ```dart
  /// FxSwipeCards(visibleCards: 3, cards: offers);
  /// ```
  final int visibleCards;

  /// How far each card behind the top one is raised, in logical pixels, so
  /// its edge shows above the one in front (default 0).
  ///
  /// ```dart
  /// FxSwipeCards(stackLift: 16, cards: offers);
  /// ```
  final double stackLift;

  /// How much smaller each card behind is than the one in front, as a
  /// fraction (default 0.08).
  ///
  /// ```dart
  /// FxSwipeCards(stackScaleStep: 0.057, cards: offers);
  /// ```
  final double stackScaleStep;

  /// The tilt of the cards behind, in radians, alternating in sign from one
  /// card to the next (default 0). Dropped under reduced motion.
  ///
  /// ```dart
  /// FxSwipeCards(stackTilt: 4 * math.pi / 180, cards: offers);
  /// ```
  final double stackTilt;

  /// How long a released card takes to fly out (default 300ms).
  ///
  /// ```dart
  /// FxSwipeCards(throwDuration: const Duration(milliseconds: 365), cards: c);
  /// ```
  final Duration throwDuration;

  /// How long a card released short of the threshold takes to return
  /// (default 300ms).
  ///
  /// ```dart
  /// FxSwipeCards(returnDuration: const Duration(milliseconds: 390), cards: c);
  /// ```
  final Duration returnDuration;

  /// How long the cards behind take to step forward after a throw. Null
  /// (the default) moves them with the drag instead, and the next card can
  /// be dragged only once the thrown one has left.
  ///
  /// ```dart
  /// FxSwipeCards(promoteDuration: const Duration(milliseconds: 460), cards: c);
  /// ```
  final Duration? promoteDuration;

  /// The easing of a throw (default [Curves.easeOut]).
  ///
  /// ```dart
  /// FxSwipeCards(throwCurve: FxCurves.glide, cards: offers);
  /// ```
  final Curve throwCurve;

  /// The easing of a return, and of the cards stepping forward (default
  /// [Curves.easeOut]).
  ///
  /// ```dart
  /// FxSwipeCards(returnCurve: FxCurves.springBack, cards: offers);
  /// ```
  final Curve returnCurve;

  /// Throws the top card from code.
  ///
  /// ```dart
  /// FxSwipeCards(controller: deck, cards: offers);
  /// ```
  final FxSwipeCardsController? controller;

  @override
  State<FxSwipeCards> createState() => _FxSwipeCardsState();
}

/// A thrown card on its way out (deck mode only).
class _Flight {
  _Flight(this.index, this.controller, this.offset, this.toRight);

  final int index;
  final AnimationController controller;
  final Animation<Offset> offset;
  final bool toRight;
}

class _FxSwipeCardsState extends State<FxSwipeCards>
    with TickerProviderStateMixin {
  late final AnimationController _controller;

  /// 0 just after a throw, 1 once the cards behind have stepped forward.
  late final AnimationController _promote = AnimationController(
    vsync: this,
    value: 1,
  );

  /// Fades in a card that has just gone to the back of a looping deck.
  late final AnimationController _arrive = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 200),
  );

  int _top = 0;
  int? _arrived;
  final List<_Flight> _flights = [];
  // Drives the moving card without rebuilding the card widgets each frame.
  final ValueNotifier<Offset> _drag = ValueNotifier(Offset.zero);
  double _width = 1;

  bool get _deck => widget.promoteDuration != null;

  bool get _reduceMotion => _deck && fxReduceMotion(context);

  int get _count => widget.cards.length;

  /// The card at depth [k] (0 = top), or null past the end of the deck.
  int? _cardAt(int k) {
    if (_count == 0) return null;
    final i = _top + k;
    if (widget.loop) return i % _count;
    return i < _count ? i : null;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(covariant FxSwipeCards oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
  }

  void _update(DragUpdateDetails d) {
    _controller.stop();
    _promote.stop();
    _unfollow();
    _drag.value += d.delta;
  }

  void _end(DragEndDetails d) {
    final vx = d.velocity.pixelsPerSecond.dx;
    final dx = _drag.value.dx;
    final fling =
        vx.abs() > widget.flingVelocity &&
        (widget.flingMinDistance <= 0 || dx.abs() > widget.flingMinDistance);
    final past = dx.abs() > _width * widget.threshold || fling;
    if (past) {
      // Prefer the fling direction when a fling is present, otherwise fall
      // back to the drag direction.
      _throw(fling ? vx > 0 : dx > 0);
    } else {
      _resumePromote();
      _animateTo(
        Offset.zero,
        duration: widget.returnDuration,
        curve: widget.returnCurve,
      );
    }
  }

  void _resumePromote() {
    final duration = widget.promoteDuration;
    if (duration == null || _promote.value >= 1) return;
    _promote.animateTo(
      1,
      duration: duration * (1 - _promote.value),
      curve: widget.returnCurve,
    );
  }

  void _throw(bool toRight) {
    final top = _cardAt(0);
    if (top == null) return;
    if (!_deck) {
      _animateTo(
        Offset(toRight ? _width * 1.5 : -_width * 1.5, _drag.value.dy),
        duration: widget.throwDuration,
        curve: widget.throwCurve,
        onDone: () {
          widget.onSwiped?.call(top, toRight);
          _drag.value = Offset.zero;
          setState(() => _top++);
        },
      );
      return;
    }
    // Deck mode: the card flies out on its own, and the next one is the top
    // card at once.
    _controller.stop();
    _unfollow();
    final reduce = _reduceMotion;
    final from = _drag.value;
    final flight = AnimationController(
      vsync: this,
      duration: reduce
          ? const Duration(milliseconds: 150)
          : widget.throwDuration,
    );
    // Far enough out that the tilted card has fully left.
    final out = _width * 1.5 + 80;
    final offset = flight.drive(
      Tween<Offset>(
        begin: from,
        end: reduce ? from : Offset(toRight ? out : -out, from.dy),
      ).chain(CurveTween(curve: widget.throwCurve)),
    );
    final entry = _Flight(top, flight, offset, toRight);
    _drag.value = Offset.zero;
    setState(() {
      _flights.add(entry);
      _top++;
      _arrived = null;
    });
    if (reduce) {
      _promote.value = 1;
    } else {
      _promote.value = 0;
      _resumePromote();
    }
    unawaited(
      flight.forward().whenComplete(() {
        if (!mounted) return;
        setState(() {
          _flights.remove(entry);
          if (widget.loop) _arrived = entry.index;
        });
        flight.dispose();
        if (widget.loop && !reduce) _arrive.forward(from: 0);
        widget.onSwiped?.call(entry.index, toRight);
      }),
    );
  }

  /// The listener moving [_drag] for the animation in flight, if any. An
  /// interrupted animation never completes, so it is removed explicitly.
  VoidCallback? _follow;

  void _unfollow() {
    final follow = _follow;
    if (follow == null) return;
    _controller.removeListener(follow);
    _follow = null;
  }

  void _animateTo(
    Offset target, {
    required Duration duration,
    required Curve curve,
    VoidCallback? onDone,
  }) {
    _unfollow();
    // A chained CurveTween (unlike a CurvedAnimation) registers nothing on
    // the controller that would need disposing.
    final anim = _controller.drive(
      Tween<Offset>(
        begin: _drag.value,
        end: target,
      ).chain(CurveTween(curve: curve)),
    );
    void listener() => _drag.value = anim.value;
    _follow = listener;
    _controller
      ..duration = duration
      ..addListener(listener);
    unawaited(
      _controller.forward(from: 0).whenComplete(() {
        if (_follow == listener) _unfollow();
        onDone?.call();
      }),
    );
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    for (final f in _flights) {
      f.controller.dispose();
    }
    _drag.dispose();
    _controller.dispose();
    _promote.dispose();
    _arrive.dispose();
    super.dispose();
  }

  double _angleFor(Offset drag) {
    if (_reduceMotion) return 0;
    final max = widget.maxRotation;
    if (max == null) return drag.dx / _width * 0.3;
    return (drag.dx / _width * max).clamp(-max, max);
  }

  /// The alternating tilt at a (possibly fractional) depth.
  double _tiltAt(double depth) {
    if (widget.stackTilt == 0 || _reduceMotion || depth <= 0) return 0;
    double at(int k) => k == 0 ? 0 : widget.stackTilt * (k.isOdd ? 1 : -1);
    final lo = depth.floor();
    final f = depth - lo;
    return at(lo) * (1 - f) + at(lo + 1) * f;
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          _width = constraints.maxWidth.isFinite ? constraints.maxWidth : 300;

          return AnimatedBuilder(
            animation: Listenable.merge([_drag, _promote, _arrive]),
            builder: (context, _) {
              final drag = _drag.value;
              final t = (drag.dx.abs() / _width).clamp(0.0, 1.0);
              // How far the cards behind still are from their places.
              final lag = _deck ? 1 - _promote.value : -t;

              // Every card gets the same wrapper, keyed by its index, so a
              // card keeps its State (and element) when it is promoted from
              // "next" to "top" instead of inheriting the swiped card's.
              Widget layer(int index, int k) {
                final top = k == 0;
                final depth = top ? (_deck ? lag : 0.0) : k + lag;
                // The same wrappers whatever the depth, so the card's State
                // survives its promotion.
                final card = Opacity(
                  opacity: index == _arrived && !top ? _arrive.value : 1,
                  child: ExcludeSemantics(
                    excluding: !top,
                    child: widget.cards[index],
                  ),
                );
                return KeyedSubtree(
                  key: ValueKey<int>(index),
                  child: Transform.translate(
                    offset:
                        (top ? drag : Offset.zero) +
                        Offset(0, -widget.stackLift * depth),
                    child: Transform.rotate(
                      angle: top ? _angleFor(drag) : _tiltAt(depth),
                      child: Transform.scale(
                        scale: 1 - widget.stackScaleStep * depth.clamp(0, 99),
                        child: GestureDetector(
                          // In deck mode the card follows the finger from
                          // where it landed.
                          dragStartBehavior: _deck
                              ? DragStartBehavior.down
                              : DragStartBehavior.start,
                          onPanUpdate: top ? _update : null,
                          onPanEnd: top ? _end : null,
                          child: card,
                        ),
                      ),
                    ),
                  ),
                );
              }

              final flying = {for (final f in _flights) f.index};
              final layers = <Widget>[];
              final seen = <int>{};
              for (var k = 0; k < widget.visibleCards; k++) {
                final index = _cardAt(k);
                if (index == null || !seen.add(index)) break;
                if (flying.contains(index)) continue;
                layers.add(layer(index, k));
              }

              final children = <Widget>[
                ...layers.reversed,
                for (final f in _flights)
                  KeyedSubtree(
                    key: ValueKey<int>(f.index),
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: AnimatedBuilder(
                          animation: f.controller,
                          child: widget.cards[f.index],
                          builder: (context, child) {
                            final o = f.offset.value;
                            Widget out = Transform.translate(
                              offset: o,
                              child: Transform.rotate(
                                angle: _angleFor(o),
                                child: child,
                              ),
                            );
                            if (_reduceMotion) {
                              out = Opacity(
                                opacity: 1 - f.controller.value,
                                child: out,
                              );
                            }
                            return out;
                          },
                        ),
                      ),
                    ),
                  ),
              ];

              return Stack(alignment: Alignment.center, children: children);
            },
          );
        },
      ),
    );
  }
}
