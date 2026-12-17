import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'package:save_points_animations_example/motion/motion_scene.dart';

/// 46 — an order travelling along its delivery route.
class PathFollowerScene extends StatefulWidget {
  const PathFollowerScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<PathFollowerScene> createState() => _PathFollowerSceneState();
}

class _PathFollowerSceneState extends State<PathFollowerScene> {
  static const _names = [
    'استلام الطلب',
    'تجهيزه',
    'خروجه للتوصيل',
    'وصوله إلى الباب',
  ];

  int _station = 0;
  int _stage = 0;
  String _announced = 'المرحلة: ${_names[0]}';

  void _select(int i) => setState(() => _station = i);

  void _onReached(int i) {
    setState(() {
      _stage = i;
      // Announce the destination only, not every station passed on the way.
      if (i == _station) _announced = 'المرحلة: ${_names[i]}';
    });
  }

  // Play: 1 → 3 → 4 → back to 1.
  void _play() => _select(_station >= 3 ? 0 : (_station < 2 ? 2 : 3));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              label: _announced,
              child: ExcludeSemantics(
                child: Text(
                  'المرحلة: ${_names[_stage]}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: FxPathFollower(
                  station: _station,
                  onStationSelected: _select,
                  onStationReached: _onReached,
                  stationLabels: _names,
                  color: scheme.primary,
                  trackColor: scheme.primary.withValues(alpha: 0.25),
                  traveler: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Icon(
                        Icons.pedal_bike,
                        size: 22,
                        color: scheme.onPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (var i = 0; i < _names.length; i++)
                  Text(
                    '${i + 1}. ${_names[i]}',
                    style: TextStyle(
                      color: i <= _stage
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      fontWeight: i == _stage ? FontWeight.bold : null,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The scene entry.
MotionScene pathFollowerScene() => MotionScene(
  number: 46,
  titleAr: 'رحلة الطلب',
  titleEn: 'Motion Along a Path',
  hint: 'انقر محطة أو اسحب الدراجة على الطريق.',
  builder: (context, play) => PathFollowerScene(play: play),
);
