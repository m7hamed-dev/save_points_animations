import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/effects/transform_effects.dart';
import 'package:save_points_animations/src/effects/visual_effects.dart';
import 'package:save_points_animations/src/extensions/fx_widget_extensions.dart';

/// Text with an animated gradient sweeping across it (a shimmering headline).
class FxGradientText extends StatefulWidget {
  const FxGradientText(
    this.text, {
    super.key,
    this.colors = const [
      Color(0xFF6A11CB),
      Color(0xFF2575FC),
      Color(0xFF6A11CB),
    ],
    this.style,
    this.duration = const Duration(milliseconds: 1800),
  });

  final String text;
  final List<Color> colors;
  final TextStyle? style;
  final Duration duration;

  @override
  State<FxGradientText> createState() => _FxGradientTextState();
}

class _FxGradientTextState extends State<FxGradientText>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // FxMotionAware only reports reduce-motion *flips*, so start the first
    // loop here once the flag is known.
    if (_started) return;
    _started = true;
    if (!reduceMotion) _controller.repeat();
  }

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    if (reduceMotion) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: Text(
          widget.text,
          style: (widget.style ?? const TextStyle()).copyWith(
            color: const Color(0xFFFFFFFF),
          ),
        ),
        builder: (context, child) {
          final shift = _controller.value * 2;
          return ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: widget.colors,
              begin: Alignment(-1 + shift, 0),
              end: Alignment(1 + shift, 0),
              tileMode: TileMode.mirror,
            ).createShader(bounds),
            child: child,
          );
        },
      ),
    );
  }
}

/// Text whose characters bob up and down in a travelling wave.
class FxWavyText extends StatefulWidget {
  const FxWavyText(
    this.text, {
    super.key,
    this.style,
    this.amplitude = 4,
    this.duration = const Duration(milliseconds: 1200),
  });

  final String text;
  final TextStyle? style;
  final double amplitude;
  final Duration duration;

  @override
  State<FxWavyText> createState() => _FxWavyTextState();
}

class _FxWavyTextState extends State<FxWavyText>
    with SingleTickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // FxMotionAware only reports reduce-motion *flips*, so start the first
    // loop here once the flag is known.
    if (_started) return;
    _started = true;
    if (!reduceMotion) _controller.repeat();
  }

  @override
  void onReduceMotionChanged(bool reduceMotion) {
    if (reduceMotion) {
      // Settle flat (no vertical displacement).
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chars = widget.text.characters.toList();
    // Pre-built glyphs so the Text widgets aren't reconstructed each frame;
    // only the wrapping Transform.translate offsets change.
    final glyphs = [for (final c in chars) Text(c, style: widget.style)];
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < glyphs.length; i++)
                Transform.translate(
                  offset: Offset(
                    0,
                    math.sin(_controller.value * 2 * math.pi + i * 0.5) *
                        widget.amplitude,
                  ),
                  child: glyphs[i],
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Reveals text by scrambling random glyphs that settle left-to-right.
class FxScrambleText extends StatefulWidget {
  const FxScrambleText(
    this.text, {
    super.key,
    this.style,
    this.duration = const Duration(milliseconds: 1200),
    this.glyphs = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@#\$%&',
  });

  final String text;
  final TextStyle? style;
  final Duration duration;
  final String glyphs;

  @override
  State<FxScrambleText> createState() => _FxScrambleTextState();
}

class _FxScrambleTextState extends State<FxScrambleText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  final math.Random _random = math.Random();

  // Throttle the random-glyph reshuffle so it churns at ~50ms cadence instead
  // of every animation frame.
  static const Duration _reshuffleEvery = Duration(milliseconds: 50);
  Duration _lastShuffle = Duration.zero;

  /// The text as user-perceived characters (an emoji is never split into
  /// lone surrogates), and the glyph currently shown for each.
  late List<String> _chars = widget.text.characters.toList();
  late List<String> _rendered = _chars;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Reduced motion: show the text, without the glyph churn.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant FxScrambleText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _chars = widget.text.characters.toList();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Builds the display string for [locked] revealed characters. When
  // [reshuffle] is true the still-scrambled tail draws fresh random glyphs;
  // otherwise it reuses the previously-rendered glyphs so only the newly
  // locked prefix advances (keeps the reveal moving between reshuffles).
  List<String> _compose(int locked, {required bool reshuffle}) {
    final prev = _rendered;
    final glyphs = widget.glyphs.characters.toList();
    return <String>[
      for (var i = 0; i < _chars.length; i++)
        if (i < locked || _chars[i] == ' ')
          _chars[i]
        else if (!reshuffle && i < prev.length)
          prev[i]
        else
          glyphs[_random.nextInt(glyphs.length)],
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.text,
      // The label is the real text; the scrambled glyphs are visual only.
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final locked = (_controller.value * _chars.length).floor();
          final now = _controller.lastElapsedDuration ?? Duration.zero;
          if (_controller.value >= 1.0) {
            _rendered = _chars;
          } else {
            final reshuffle =
                now - _lastShuffle >= _reshuffleEvery ||
                _rendered.length != _chars.length;
            if (reshuffle) _lastShuffle = now;
            _rendered = _compose(locked, reshuffle: reshuffle);
          }
          return Text(_rendered.join(), style: widget.style);
        },
      ),
    );
  }
}

/// Fades in text one word at a time.
///
/// ```dart
/// const FxWordsText('Every coupon brings you closer');
/// ```
///
/// The text is split on spaces and every word is laid out in place from the
/// first frame, so the full sentence's space is reserved and nothing shifts
/// while it reveals. Words are never split further, so joined scripts such
/// as Arabic keep their letters connected.
///
/// For a richer word-by-word reveal, give each word a [wordOffset] it travels
/// from, a [wordBlur] it sharpens from, its own [wordDuration] and [curve],
/// and let a screen reader read the whole sentence once with
/// [semanticsAsSentence]:
///
/// ```dart
/// FxWordsText(
///   'كل كوبون يقرّبك من هديتك القادمة',
///   interval: const Duration(milliseconds: 155),
///   wordDuration: const Duration(milliseconds: 520),
///   curve: FxCurves.glide,
///   wordOffset: const Offset(12, 10),
///   wordBlur: 7,
///   semanticsAsSentence: true,
/// );
/// ```
///
/// To replay, rebuild it with a new key. Under reduced motion the words
/// appear without moving.
class FxWordsText extends StatelessWidget {
  /// Creates a word-by-word reveal of [text].
  ///
  /// ```dart
  /// const FxWordsText('Hello there', interval: Duration(milliseconds: 90));
  /// ```
  const FxWordsText(
    this.text, {
    super.key,
    this.style,
    this.interval = const Duration(milliseconds: 120),
    this.wordDuration,
    this.curve,
    this.wordOffset = Offset.zero,
    this.wordBlur = 0,
    this.semanticsAsSentence = false,
  });

  /// The sentence to reveal.
  final String text;

  /// The style of every word.
  final TextStyle? style;

  /// The delay between the starts of consecutive words.
  final Duration interval;

  /// How long each word takes to appear. `null` uses the theme's default
  /// animation duration.
  final Duration? wordDuration;

  /// The easing of each word. `null` uses the theme's default curve.
  final Curve? curve;

  /// Where each word starts relative to its place: `dx` toward the reading
  /// start (so from the right in right-to-left text, from the left in
  /// left-to-right text), `dy` downward. [Offset.zero] (the default) keeps
  /// words in place.
  final Offset wordOffset;

  /// The blur sigma each word starts from (sharpening to 0). `0` (the
  /// default) adds no blur.
  final double wordBlur;

  /// Whether a screen reader reads [text] once, as one sentence, instead of
  /// word by word.
  final bool semanticsAsSentence;

  @override
  Widget build(BuildContext context) {
    final words = text.split(' ');
    Widget word(int i) {
      final delay = interval * i;
      var chain = Text(words[i], style: style)
          .animate(duration: wordDuration, curve: curve)
          .addEffect(FadeEffect(delay: delay));
      if (wordBlur > 0) {
        chain = chain.addEffect(BlurEffect(begin: wordBlur, delay: delay));
      }
      if (wordOffset != Offset.zero) {
        chain = chain.addEffect(
          MoveEffect(
            // MoveEffect's directional X points toward the trailing edge;
            // the reading start is the opposite side.
            beginX: -wordOffset.dx,
            beginY: wordOffset.dy,
            directional: true,
            delay: delay,
          ),
        );
      }
      return chain;
    }

    final wrap = Wrap(
      spacing: 6,
      runSpacing: 2,
      children: [for (var i = 0; i < words.length; i++) word(i)],
    );
    if (!semanticsAsSentence) return wrap;
    return Semantics(
      container: true,
      label: text,
      child: ExcludeSemantics(child: wrap),
    );
  }
}

/// Rich text-effect sugar on [String].
extension FxTextEffects on String {
  /// Text with a sweeping animated gradient.
  Widget gradientText({
    List<Color> colors = const [
      Color(0xFF6A11CB),
      Color(0xFF2575FC),
      Color(0xFF6A11CB),
    ],
    TextStyle? style,
    Duration duration = const Duration(milliseconds: 1800),
  }) => FxGradientText(this, colors: colors, style: style, duration: duration);

  /// Text whose characters ripple in a wave.
  Widget wavyText({
    TextStyle? style,
    double amplitude = 4,
    Duration duration = const Duration(milliseconds: 1200),
  }) =>
      FxWavyText(this, style: style, amplitude: amplitude, duration: duration);

  /// Scramble-in reveal.
  Widget scrambleText({
    TextStyle? style,
    Duration duration = const Duration(milliseconds: 1200),
  }) => FxScrambleText(this, style: style, duration: duration);

  /// Fade in word by word.
  Widget wordsFadeIn({
    TextStyle? style,
    Duration interval = const Duration(milliseconds: 120),
  }) => FxWordsText(this, style: style, interval: interval);
}
