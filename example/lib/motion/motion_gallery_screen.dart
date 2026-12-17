import 'package:material_ui/material_ui.dart';

import 'package:save_points_animations_example/motion/motion_scene.dart';
import 'package:save_points_animations_example/motion/scenes_group_1.dart';
import 'package:save_points_animations_example/motion/scenes_group_2.dart';
import 'package:save_points_animations_example/motion/scenes_group_3.dart';
import 'package:save_points_animations_example/motion/scenes_group_4.dart';
import 'package:save_points_animations_example/motion/scenes_group_5.dart';
import 'package:save_points_animations_example/motion/scenes_group_6.dart';

/// Every gallery scene, in guide order.
List<MotionScene> get motionScenes => [
  ...group1Scenes,
  ...group2Scenes,
  ...group3Scenes,
  ...group4Scenes,
  ...group5Scenes,
  ...group6Scenes,
]..sort((a, b) => a.number.compareTo(b.number));

/// The 50-animation gallery: pick a scene, read its instructions, interact
/// with it directly or press «شغّل الحركة». The bar toggles the reading
/// direction, the theme, reduced motion and large text, so each scene can be
/// checked in every mode.
class MotionGalleryScreen extends StatefulWidget {
  const MotionGalleryScreen({super.key, this.initialNumber});

  /// The scene to open on, by its number (1…50).
  final int? initialNumber;

  @override
  State<MotionGalleryScreen> createState() => _MotionGalleryScreenState();
}

class _MotionGalleryScreenState extends State<MotionGalleryScreen> {
  late final List<MotionScene> _scenes = motionScenes;
  final ValueNotifier<int> _play = ValueNotifier<int>(0);
  int _index = 0;
  int _resets = 0;
  bool _rtl = true;
  bool _dark = false;
  bool _reduceMotion = false;
  bool _largeText = false;

  @override
  void initState() {
    super.initState();
    final n = widget.initialNumber;
    if (n != null) {
      final i = _scenes.indexWhere((s) => s.number == n);
      if (i >= 0) _index = i;
    }
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  void _go(int index) => setState(() {
    _index = index.clamp(0, _scenes.length - 1);
    _resets++;
  });

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final theme = ThemeData(
      colorSchemeSeed: base.colorScheme.primary,
      useMaterial3: true,
      brightness: _dark ? Brightness.dark : Brightness.light,
    );
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        disableAnimations: _reduceMotion,
        textScaler: _largeText
            ? const TextScaler.linear(1.3)
            : media.textScaler,
      ),
      child: Theme(
        data: theme,
        child: Directionality(
          textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Builder(builder: _buildPage),
        ),
      ),
    );
  }

  Widget _buildPage(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_scenes.isEmpty) {
      return const Scaffold(body: Center(child: Text('لا توجد مشاهد بعد')));
    }
    final scene = _scenes[_index];
    final number = scene.number.toString().padLeft(2, '0');
    return Scaffold(
      appBar: AppBar(
        title: const Text('معرض الحركات'),
        actions: [
          IconButton(
            tooltip: _rtl ? 'LTR' : 'RTL',
            icon: const Icon(Icons.format_textdirection_r_to_l),
            isSelected: _rtl,
            onPressed: () => setState(() => _rtl = !_rtl),
          ),
          IconButton(
            tooltip: 'الوضع الداكن',
            icon: Icon(_dark ? Icons.dark_mode : Icons.light_mode),
            onPressed: () => setState(() => _dark = !_dark),
          ),
          IconButton(
            tooltip: 'تقليل الحركة',
            icon: const Icon(Icons.motion_photos_off),
            isSelected: _reduceMotion,
            onPressed: () => setState(() => _reduceMotion = !_reduceMotion),
          ),
          IconButton(
            tooltip: 'نص مكبّر',
            icon: const Icon(Icons.format_size),
            isSelected: _largeText,
            onPressed: () => setState(() => _largeText = !_largeText),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: DropdownButton<int>(
                key: const Key('motion-picker'),
                isExpanded: true,
                value: _index,
                onChanged: (i) => i == null ? null : _go(i),
                items: [
                  for (var i = 0; i < _scenes.length; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(
                        '${_scenes[i].number.toString().padLeft(2, '0')} — '
                        '${_scenes[i].titleAr}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$number / 50 · ${scene.titleAr}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    scene.titleEn,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 4),
                  Text(scene.hint),
                ],
              ),
            ),
            Expanded(
              child: ClipRect(
                child: KeyedSubtree(
                  key: ValueKey(('scene', scene.number, _resets)),
                  child: Builder(
                    builder: (context) => scene.builder(context, _play),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  IconButton.outlined(
                    key: const Key('motion-prev'),
                    tooltip: 'السابق',
                    onPressed: _index > 0 ? () => _go(_index - 1) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('motion-play'),
                      onPressed: () => _play.value++,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('شغّل الحركة'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    key: const Key('motion-reset'),
                    tooltip: 'إعادة الضبط',
                    onPressed: () => setState(() => _resets++),
                    icon: const Icon(Icons.restart_alt),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    key: const Key('motion-next'),
                    tooltip: 'التالي',
                    onPressed: _index < _scenes.length - 1
                        ? () => _go(_index + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// For tests: the scene list without building the screen.
@visibleForTesting
List<MotionScene> debugMotionScenes() => motionScenes;
