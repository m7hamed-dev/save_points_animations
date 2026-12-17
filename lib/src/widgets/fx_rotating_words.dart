import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';

/// Cycles through [words], animating each in with a fade + slide — a classic
/// hero-headline word carousel (e.g. "Build.", "Ship.", "Scale.").
///
/// ```dart
/// FxRotatingWords(words: const ['Build', 'Ship', 'Scale']);
/// ```
class FxRotatingWords extends StatefulWidget {
  const FxRotatingWords({
    super.key,
    required this.words,
    this.style,
    this.interval = const Duration(milliseconds: 2000),
    this.transitionDuration = const Duration(milliseconds: 400),
  });

  final List<String> words;
  final TextStyle? style;
  final Duration interval;
  final Duration transitionDuration;

  @override
  State<FxRotatingWords> createState() => _FxRotatingWordsState();
}

class _FxRotatingWordsState extends State<FxRotatingWords> with FxMotionAware {
  int _index = 0;
  Timer? _timer;
  bool _started = false;
  bool _tickerEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Start on first mount, and pause / resume with TickerMode (offstage
    // routes, inactive tabs) like a ticker-driven animation would.
    final enabled = TickerMode.valuesOf(context).enabled;
    if (!_started || enabled != _tickerEnabled) {
      _started = true;
      _tickerEnabled = enabled;
      _start();
    }
  }

  void _start() {
    _timer?.cancel();
    _timer = null;
    // Under reduced motion the words keep cycling; only the transition is
    // dropped (see build).
    if (!_tickerEnabled || widget.words.length <= 1) return;
    _timer = Timer.periodic(widget.interval, (_) {
      if (mounted) {
        setState(() => _index = (_index + 1) % widget.words.length);
      }
    });
  }

  @override
  void didUpdateWidget(covariant FxRotatingWords oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Compare contents, not identity: a parent passing an equal non-const
    // list on every build must not keep resetting the rotation.
    final wordsChanged = !listEquals(oldWidget.words, widget.words);
    if (wordsChanged) _index = 0;
    if (wordsChanged || oldWidget.interval != widget.interval) _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.words.isEmpty ? '' : widget.words[_index];
    return Semantics(
      liveRegion: true,
      child: AnimatedSwitcher(
        // Reduced motion: an instant swap instead of the fade + slide.
        duration: reduceMotion ? Duration.zero : widget.transitionDuration,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.4),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: Text(word, key: ValueKey(_index), style: widget.style),
      ),
    );
  }
}
