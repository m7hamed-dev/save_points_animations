import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'package:save_points_animations_example/motion/motion_scene.dart';

/// 48 — a city scene that switches between day and night from the touch.
class ThemeRevealScene extends StatefulWidget {
  const ThemeRevealScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<ThemeRevealScene> createState() => _ThemeRevealSceneState();
}

class _ThemeRevealSceneState extends State<ThemeRevealScene> {
  bool _night = false;

  void _set(bool night) => setState(() => _night = night);

  @override
  Widget build(BuildContext context) {
    return MotionPlayListener(
      play: widget.play,
      onPlay: () => _set(!_night),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                _night ? 'المظهر الليلي' : 'المظهر النهاري',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: FxCircularThemeReveal(
                  isDark: _night,
                  onChanged: _set,
                  semanticsLabel: 'بدّل المظهر',
                  builder: (context, night) => _CityScene(night: night),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One look of the city: same layout and data, different colours and icons.
class _CityScene extends StatelessWidget {
  const _CityScene({required this.night});

  final bool night;

  @override
  Widget build(BuildContext context) {
    final sky = night
        ? const [Color(0xFF0D1B3D), Color(0xFF243B6B)]
        : const [Color(0xFF7FC8F8), Color(0xFFDDF1FF)];
    final building = night ? const Color(0xFF1B2440) : const Color(0xFF8AA1B9);
    final window = night ? const Color(0xFFFFD86B) : const Color(0xFFDDE8F2);
    final ink = night ? Colors.white : const Color(0xFF13233A);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Sun by day, moon by night — same place, same size.
          PositionedDirectional(
            top: 20,
            end: 24,
            child: Icon(
              night ? Icons.nightlight_round : Icons.wb_sunny,
              size: 48,
              color: night ? const Color(0xFFF4F1C9) : const Color(0xFFFFB300),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: 0.45,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final h in const [0.6, 0.9, 0.7, 1.0, 0.55, 0.8])
                    Expanded(
                      child: FractionallySizedBox(
                        heightFactor: h,
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          color: building,
                          alignment: Alignment.topCenter,
                          padding: const EdgeInsets.all(6),
                          child: Wrap(
                            clipBehavior: Clip.hardEdge,
                            spacing: 4,
                            runSpacing: 6,
                            children: List.generate(
                              4,
                              (_) => SizedBox(
                                width: 6,
                                height: 8,
                                child: ColoredBox(color: window),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Align(
            alignment: const Alignment(0, -0.35),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: night
                      ? const Color(0xCC101830)
                      : const Color(0xCCFFFFFF),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'خصم 15% على القهوة',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: ink, fontSize: 16),
                      ),
                      Text(
                        'BREW15',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: ink,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The scene entry.
MotionScene themeRevealScene() => MotionScene(
  number: 48,
  titleAr: 'تبديل المظهر باللمس',
  titleEn: 'Circular Theme Transition',
  hint: 'المس أي نقطة في المشهد لتبديل النهار والليل.',
  builder: (context, play) => ThemeRevealScene(play: play),
);
