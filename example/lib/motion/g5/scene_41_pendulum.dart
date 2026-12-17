import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g5/g5_frame.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

/// 41 — a weekend-discount card hanging from a string (FxPendulum).
class PendulumScene extends StatefulWidget {
  const PendulumScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<PendulumScene> createState() => _PendulumSceneState();
}

class _PendulumSceneState extends State<PendulumScene> {
  final FxPendulumController _pendulum = FxPendulumController();
  bool _showCode = false;
  bool _right = true;

  void _play() {
    _pendulum.push(_right ? 3 : -3);
    _right = !_right;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G5Frame(
        child: FxPendulum(
          controller: _pendulum,
          stringColor: scheme.outline,
          shadowColor: scheme.shadow.withValues(alpha: 0.28),
          onTap: () => setState(() => _showCode = !_showCode),
          child: Semantics(
            container: true,
            label: 'خصم 40%، الرمز WEEK40',
            excludeSemantics: true,
            child: Container(
              width: 210,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.primary, width: 1.5),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'خصم نهاية الأسبوع',
                    textAlign: TextAlign.center,
                    style: text.titleSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  G5Latin(
                    '40%',
                    style: text.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 150),
                    child: _showCode
                        ? G5Latin(
                            'WEEK40',
                            key: const ValueKey('code'),
                            style: text.titleMedium?.copyWith(
                              letterSpacing: 2,
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            ),
                          )
                        : Text(
                            'اضغط لعرض الرمز',
                            key: const ValueKey('hint'),
                            style: text.bodySmall?.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The gallery entry for scene 41.
final MotionScene pendulumScene = MotionScene(
  number: 41,
  titleAr: 'بطاقة خصم معلّقة',
  titleEn: 'Pendulum Physics',
  hint: 'اسحب البطاقة جانبًا وأفلتها، أو أمسكها أثناء التأرجح.',
  builder: (context, play) => PendulumScene(play: play),
);
