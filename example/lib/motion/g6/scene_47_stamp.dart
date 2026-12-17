import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'package:save_points_animations_example/motion/motion_scene.dart';

/// 47 — a café loyalty card stamped slot by slot.
class StampCardScene extends StatefulWidget {
  const StampCardScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<StampCardScene> createState() => _StampCardSceneState();
}

class _StampCardSceneState extends State<StampCardScene>
    with SingleTickerProviderStateMixin {
  static const int _slots = 6;
  static const Set<int> _demoStart = {0, 1, 2};

  final GlobalKey<FxStampCardState> _card = GlobalKey<FxStampCardState>();
  late final AnimationController _reward = AnimationController(
    vsync: this,
    duration: FxMotionSpecs.riseDuration,
  );

  Set<int> _stamped = _demoStart;
  String _announced = '';

  @override
  void dispose() {
    _reward.dispose();
    super.dispose();
  }

  void _onStamp(int i) {
    if (!mounted) return; // a stamp committed while leaving the screen
    setState(() {
      _stamped = {..._stamped, i};
      _announced = 'خُتمت الخانة، ${_stamped.length} من $_slots';
    });
  }

  void _onCompleted() {
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _reward.value = 1;
    } else {
      _reward.forward(from: 0);
    }
  }

  void _newCard() {
    _reward.value = 0;
    setState(() {
      _stamped = _demoStart;
      _announced = 'بطاقة جديدة، ${_stamped.length} من $_slots';
    });
  }

  // Play: stamp the first empty slot, or start a new card when full.
  void _play() {
    for (var i = 0; i < _slots; i++) {
      if (!_stamped.contains(i)) {
        _card.currentState?.stamp(i);
        return;
      }
    }
    _newCard();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final full = _stamped.length >= _slots;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 64, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF3B2F2A)
                      : const Color(0xFFF6EBDD),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'بطاقة مقهى المدينة',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      FxStampCard(
                        key: _card,
                        stamped: _stamped,
                        onStamp: _onStamp,
                        onCompleted: _onCompleted,
                        inkColor: dark
                            ? const Color(0xFFFF9AA2)
                            : const Color(0xFFB23A48),
                        slotColor: scheme.outline,
                        slotSemanticsLabel: (i, done) =>
                            done ? 'مختومة' : 'اختم الخانة ${i + 1}',
                      ),
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        label: _announced,
                        child: ExcludeSemantics(
                          child: Text(
                            '${_stamped.length} / $_slots',
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (full)
                FxMotionSpecs.rise(
                  _reward,
                  child: Column(
                    children: [
                      Text(
                        'قهوة مجانية',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonal(
                        onPressed: _newCard,
                        child: const Text('ابدأ بطاقة تجريبية جديدة'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The scene entry.
MotionScene stampCardScene() => MotionScene(
  number: 47,
  titleAr: 'ختم بطاقة الولاء',
  titleEn: 'Ink Stamp',
  hint: 'انقر خانة فارغة لختمها.',
  builder: (context, play) => StampCardScene(play: play),
);
