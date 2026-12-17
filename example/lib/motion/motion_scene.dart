import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// One scene of the motion gallery: a self-contained demo of one of the 50
/// animations in `doc/motion_guide_ar.md`.
///
/// Demo content (coupons, balances, fake requests) lives in the scene, never
/// in the package. A scene must work by direct interaction and also when
/// [MotionScene.builder]'s `play` signal ticks (the gallery's
/// «شغّل الحركة» button). Auto-play never makes a real purchase or spends
/// real points.
class MotionScene {
  const MotionScene({
    required this.number,
    required this.titleAr,
    required this.titleEn,
    required this.hint,
    required this.builder,
  });

  /// 1…50, as numbered in the guide.
  final int number;

  final String titleAr;
  final String titleEn;

  /// A short Arabic instruction: what to touch or drag.
  final String hint;

  /// Builds the scene. `play` ticks each time the gallery asks the scene to
  /// run its animation; listen to it (e.g. with [MotionPlayListener]).
  final Widget Function(BuildContext context, ValueListenable<int> play)
  builder;
}

/// Calls [onPlay] whenever [play] ticks, for the lifetime of this widget.
class MotionPlayListener extends StatefulWidget {
  const MotionPlayListener({
    super.key,
    required this.play,
    required this.onPlay,
    required this.child,
  });

  final ValueListenable<int> play;
  final VoidCallback onPlay;
  final Widget child;

  @override
  State<MotionPlayListener> createState() => _MotionPlayListenerState();
}

class _MotionPlayListenerState extends State<MotionPlayListener> {
  @override
  void initState() {
    super.initState();
    widget.play.addListener(_onPlay);
  }

  @override
  void didUpdateWidget(MotionPlayListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.play != widget.play) {
      oldWidget.play.removeListener(_onPlay);
      widget.play.addListener(_onPlay);
    }
  }

  @override
  void dispose() {
    widget.play.removeListener(_onPlay);
    super.dispose();
  }

  void _onPlay() => widget.onPlay();

  @override
  Widget build(BuildContext context) => widget.child;
}
