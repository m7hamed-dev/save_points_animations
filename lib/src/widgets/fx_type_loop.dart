import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// Types out each phrase in [phrases], pauses, deletes it, and moves to the
/// next — the looping "typewriter" hero effect.
///
/// ```dart
/// FxTypeLoop(phrases: const ['Fast.', 'Fluid.', 'Fun.']);
/// ```
class FxTypeLoop extends StatefulWidget {
  const FxTypeLoop({
    super.key,
    required this.phrases,
    this.style,
    this.typeSpeed = const Duration(milliseconds: 85),
    this.pause = const Duration(milliseconds: 1200),
    this.cursor = '|',
  });

  final List<String> phrases;
  final TextStyle? style;
  final Duration typeSpeed;
  final Duration pause;
  final String cursor;

  @override
  State<FxTypeLoop> createState() => _FxTypeLoopState();
}

class _FxTypeLoopState extends State<FxTypeLoop> with FxMotionAware {
  Timer? _timer;
  int _phrase = 0;
  int _count = 0;
  bool _deleting = false;
  int _pauseTicks = 0;
  bool? _tickerEnabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Run while tickers are enabled, and pause with TickerMode (offstage
    // routes, inactive tabs) like a ticker-driven animation would. Under
    // reduced motion the loop keeps running; only the typing is hidden.
    final enabled = TickerMode.valuesOf(context).enabled;
    if (enabled != _tickerEnabled) {
      _tickerEnabled = enabled;
      _restart();
    }
  }

  void _restart() {
    _timer?.cancel();
    _timer = (_tickerEnabled ?? false)
        ? Timer.periodic(widget.typeSpeed, (_) => _tick())
        : null;
  }

  @override
  void didUpdateWidget(covariant FxTypeLoop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.phrases, widget.phrases)) {
      // Start over: the current phrase / position may not exist any more.
      _phrase = 0;
      _count = 0;
      _deleting = false;
      _pauseTicks = 0;
    }
    if (oldWidget.typeSpeed != widget.typeSpeed) _restart();
  }

  void _tick() {
    if (!mounted || widget.phrases.isEmpty) return;
    if (_pauseTicks > 0) {
      _pauseTicks--;
      return;
    }
    final text = widget.phrases[_phrase];
    if (!_deleting) {
      if (_count < text.length) {
        setState(() => _count++);
        if (_count == text.length) {
          _pauseTicks =
              (widget.pause.inMicroseconds / widget.typeSpeed.inMicroseconds)
                  .round();
          _deleting = true;
        }
      }
    } else {
      if (_count > 0) {
        setState(() => _count--);
      } else {
        setState(() {
          _deleting = false;
          _phrase = (_phrase + 1) % widget.phrases.length;
        });
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phrase = widget.phrases.isEmpty ? '' : widget.phrases[_phrase];
    // Reduced motion: each phrase shows in full (no typing, no cursor) and
    // is swapped for the next instantly, on the same schedule.
    final shown = reduceMotion
        ? phrase
        : '${phrase.substring(0, _count)}${widget.cursor}';
    // Screen readers get the whole phrase, announced once per phrase rather
    // than on every keystroke.
    return Semantics(
      liveRegion: true,
      label: phrase,
      child: ExcludeSemantics(child: Text(shown, style: widget.style)),
    );
  }
}
