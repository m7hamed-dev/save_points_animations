import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g5/g5_frame.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

/// 44 — a loupe over a dense coupon table (FxLoupe).
class LoupeScene extends StatefulWidget {
  const LoupeScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<LoupeScene> createState() => _LoupeSceneState();
}

class _LoupeSceneState extends State<LoupeScene> {
  static const List<(String, String)> _coupons = [
    ('HELLO10', 'خصم 10% لأول طلب'),
    ('SAVE20', 'خصم 20%'),
    ('BREW15', 'خصم 15% على القهوة'),
    ('WEEK40', 'خصم 40% نهاية الأسبوع'),
    ('OUD25', 'خصم 25% على العطور'),
  ];

  final List<GlobalKey> _codeKeys = [
    for (var i = 0; i < _coupons.length; i++) GlobalKey(debugLabel: 'code$i'),
  ];
  late final List<FocusNode> _rowFocus = [
    for (var i = 0; i < _coupons.length; i++)
      FocusNode(debugLabel: 'row$i', onKeyEvent: (_, e) => _onKey(i, e)),
  ];
  int _selected = 1;

  @override
  void dispose() {
    for (final node in _rowFocus) {
      node.dispose();
    }
    super.dispose();
  }

  void _select(int i) => setState(() => _selected = i);

  KeyEventResult _onKey(int row, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final next = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => row - 1,
      LogicalKeyboardKey.arrowDown => row + 1,
      _ => null,
    };
    if (next == null || next < 0 || next >= _coupons.length) {
      return KeyEventResult.ignored;
    }
    _rowFocus[next].requestFocus();
    return KeyEventResult.handled;
  }

  void _play() => _select((_selected + 1) % _coupons.length);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (code, label) = _coupons[_selected];
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G5Frame(
        maxWidth: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FxLoupe(
              targets: _codeKeys,
              selected: _selected,
              rimColor: scheme.primary,
              onTargetChanged: _select,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < _coupons.length; i++) _row(context, i),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                'المحدد: $code، $label',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, int i) {
    final scheme = Theme.of(context).colorScheme;
    final (code, label) = _coupons[i];
    return InkWell(
      focusNode: _rowFocus[i],
      onTap: () => _select(i),
      onFocusChange: (focused) {
        if (focused) _select(i);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(width: 8),
            G5Latin(
              code,
              key: _codeKeys[i],
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The gallery entry for scene 44.
final MotionScene loupeScene = MotionScene(
  number: 44,
  titleAr: 'عدسة تفاصيل الكوبون',
  titleEn: 'Optical Loupe',
  hint: 'اسحب العدسة، أو انقر صفًا لتنتقل العدسة إلى رمزه.',
  builder: (context, play) => LoupeScene(play: play),
);
