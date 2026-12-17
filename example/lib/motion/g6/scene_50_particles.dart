import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'package:save_points_animations_example/motion/motion_scene.dart';

/// 50 — a "20%" made of glowing dots that reassembles into "SAVE20".
class ParticleMorphScene extends StatefulWidget {
  const ParticleMorphScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<ParticleMorphScene> createState() => _ParticleMorphSceneState();
}

class _ParticleMorphSceneState extends State<ParticleMorphScene> {
  bool _code = false;

  void _set(bool code) => setState(() => _code = code);

  @override
  Widget build(BuildContext context) {
    // The dark backdrop belongs to the scene, in both app themes.
    const ink = Color(0xFFE8F1FF);
    return MotionPlayListener(
      play: widget.play,
      onPlay: () => _set(!_code),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF0E1726),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'عرض اليوم',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      _code
                          ? 'المس الرمز لإعادة النسبة'
                          : 'المس النسبة لكشف الرمز',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xB3E8F1FF)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FxParticleMorph(
                    from: '20%',
                    to: 'SAVE20',
                    morphed: _code,
                    onChanged: _set,
                    semanticsFrom: 'خصم 20%',
                    semanticsTo: 'الرمز SAVE20',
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

/// The scene entry.
MotionScene particleMorphScene() => MotionScene(
  number: 50,
  titleAr: 'تشكيل الرمز بالجزيئات',
  titleEn: 'Particle Reassembly',
  hint: 'المس النسبة لتتحول إلى الرمز، والمس الرمز لعكسها.',
  builder: (context, play) => ParticleMorphScene(play: play),
);
