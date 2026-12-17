import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g5/g5_frame.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

/// 45 — an inertial wheel of pickup times (FxWheelPicker with the glide).
class WheelScene extends StatefulWidget {
  const WheelScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<WheelScene> createState() => _WheelSceneState();
}

class _WheelSceneState extends State<WheelScene> {
  /// 09:00 … 21:00, every 90 minutes.
  static final List<String> slots = [
    for (var m = 9 * 60; m <= 21 * 60; m += 90)
      '${(m ~/ 60).toString().padLeft(2, '0')}:'
          '${(m % 60).toString().padLeft(2, '0')}',
  ];

  int _slot = 2; // 12:00

  void _play() => setState(() => _slot = (_slot + 3) % slots.length);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Larger text gets taller rows; the drag per row grows with them.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final extent = 48 * scale;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G5Frame(
        maxWidth: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FxWheelPicker(
              items: slots,
              selectedIndex: _slot,
              onChanged: (i) => setState(() => _slot = i),
              // The guide's values, passed explicitly (the widget's own
              // defaults stay those of the plain picker).
              height: 232 * scale,
              itemExtent: extent,
              cylinderRadius: 116 * scale,
              farRowOpacity: 0.25,
              maxGlideItems: 2.5,
              // settleDuration 335 ms + 75 ms per item: the widget's defaults.
              focusable: true,
              selectOnTap: true,
              semanticLabel: 'موعد الاستلام',
              textColor: scheme.onSurfaceVariant,
              selectedColor: scheme.onSurface,
              highlightColor: scheme.primaryContainer.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text.rich(
                TextSpan(
                  text: 'موعد الاستلام: ',
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: G5Latin(
                        slots[_slot],
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The gallery entry for scene 45.
final MotionScene wheelScene = MotionScene(
  number: 45,
  titleAr: 'بكرة مواعيد الاستلام',
  titleEn: 'Inertial Wheel Picker',
  hint: 'اسحب البكرة وارمها، أو انقر موعدًا، أو استخدم الأسهم.',
  builder: (context, play) => WheelScene(play: play),
);
