import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'package:save_points_animations_example/motion/motion_scene.dart';

/// 49 — a sealed gift envelope that presents a SAR 50 card.
class GiftEnvelopeScene extends StatefulWidget {
  const GiftEnvelopeScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<GiftEnvelopeScene> createState() => _GiftEnvelopeSceneState();
}

class _GiftEnvelopeSceneState extends State<GiftEnvelopeScene> {
  bool _open = false;
  bool _shown = false;

  void _set(bool open) => setState(() {
    _open = open;
    if (!open) _shown = false;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return MotionPlayListener(
      play: widget.play,
      onPlay: () => _set(!_open),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  _shown ? 'هدية 50 ريالًا، الرمز GIFT50' : 'لديك هدية',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 12),
              FxGiftEnvelope(
                isOpen: _open,
                onChanged: _set,
                onOpened: () => setState(() => _shown = true),
                color: dark ? const Color(0xFF8C6AD6) : const Color(0xFF6A3FB5),
                sealColor: dark
                    ? const Color(0xFFE6C15A)
                    : const Color(0xFFD4A537),
                cardColor: dark
                    ? const Color(0xFF2A2338)
                    : const Color(0xFFFFFBF2),
                openLabel: 'افتح الهدية',
                closeLabel: 'أغلق الظرف',
                card: _GiftCard(dark: dark),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GiftCard extends StatelessWidget {
  const _GiftCard({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    final ink = dark ? const Color(0xFFF3E9FF) : const Color(0xFF3A2368);
    return FittedBox(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('بطاقة هدية', style: TextStyle(color: ink, fontSize: 14)),
          Text(
            '50 ريال',
            style: TextStyle(
              color: ink,
              fontSize: 34,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'GIFT50',
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: ink,
              fontSize: 16,
              letterSpacing: 3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// The scene entry.
MotionScene giftEnvelopeScene() => MotionScene(
  number: 49,
  titleAr: 'ظرف الهدية',
  titleEn: 'Folding Gift Envelope',
  hint: 'انقر الظرف لفتحه، والمس البطاقة لإغلاقه.',
  builder: (context, play) => GiftEnvelopeScene(play: play),
);
