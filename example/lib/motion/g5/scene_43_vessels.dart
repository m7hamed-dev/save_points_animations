import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g5/g5_frame.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

/// 43 — moving points between two balances (FxConnectedVessels).
///
/// The balances are local demo data: nothing is spent for real.
class VesselsScene extends StatefulWidget {
  const VesselsScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<VesselsScene> createState() => _VesselsSceneState();
}

class _VesselsSceneState extends State<VesselsScene> {
  static const int _total = 600;
  static const int _step = 100;
  static const List<String> _names = ['رصيد الهدايا', 'المشتريات'];

  int _gifts = 200;
  bool _moving = false;
  String _status = 'انقر الوعاء الذي تريد النقل إليه.';
  bool _notice = false;

  void _commit(int gifts) {
    final to = gifts > _gifts ? 0 : 1;
    setState(() {
      _gifts = gifts;
      _moving = true;
      _notice = false;
      _status =
          'نُقلت $_step نقطة إلى ${_names[to]}. '
          'الهدايا $gifts، المشتريات ${_total - gifts}';
    });
  }

  void _play() {
    if (_moving) return;
    // Demo only: move towards the emptier vessel, so it never runs dry.
    _commit(_gifts <= _total - _gifts ? _gifts + _step : _gifts - _step);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G5Frame(
        maxWidth: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FxConnectedVessels(
              value: _gifts,
              labels: _names,
              color: scheme.primary,
              glassColor: scheme.outline,
              transferLabel: (to) => 'انقل $_step إلى ${_names[to]}',
              onChanged: _commit,
              onAnimationEnd: () => setState(() => _moving = false),
              onInsufficient: () => setState(() {
                _notice = true;
                _status = 'الرصيد غير كافٍ';
              }),
            ),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(
                _status,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _notice ? scheme.error : scheme.onSurfaceVariant,
                  fontWeight: _notice ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The gallery entry for scene 43.
final MotionScene vesselsScene = MotionScene(
  number: 43,
  titleAr: 'نقل النقاط بين رصيدين',
  titleEn: 'Connected Vessels',
  hint: 'انقر الوعاء المستقبِل لنقل 100 نقطة إليه.',
  builder: (context, play) => VesselsScene(play: play),
);
