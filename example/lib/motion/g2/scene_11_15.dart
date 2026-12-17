import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g2/g2_common.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

// ── 11 Heart Burst ─────────────────────────────────────────────────────────

class HeartBurstScene extends StatefulWidget {
  const HeartBurstScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<HeartBurstScene> createState() => _HeartBurstSceneState();
}

class _HeartBurstSceneState extends State<HeartBurstScene> {
  bool _favorite = false;
  String _announced = '';

  void _set(bool value) => setState(() {
    _favorite = value;
    _announced = value ? 'أُضيف إلى المفضّلة' : 'أُزيل من المفضّلة';
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: () => _set(!_favorite),
      child: G2Frame(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.local_florist, size: 56, color: scheme.primary),
                const SizedBox(height: 8),
                Text('عطر العود الملكي', style: text.titleMedium),
                const Text('320 ر.س — خصم 15% بالكوبون'),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Semantics(
                      label: 'المفضّلة',
                      child: FxHeartButton(
                        isLiked: _favorite,
                        onChanged: _set,
                        size: 24,
                        color: scheme.error,
                        inactiveColor: scheme.outline,
                        burstCount: 14,
                        burstDistances: const [67, 83],
                        burstDuration: const Duration(milliseconds: 650),
                        popScale: FxMotionSpecs.pulseScale,
                        popDuration: FxMotionSpecs.pulseDuration,
                        pulseOnUnlike: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ExcludeSemantics(
                        child: Text(
                          _favorite ? 'في المفضّلة' : 'أضف إلى المفضّلة',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                G2Status(_announced),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── 12 Success Draw ────────────────────────────────────────────────────────

class SuccessDrawScene extends StatefulWidget {
  const SuccessDrawScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<SuccessDrawScene> createState() => _SuccessDrawSceneState();
}

class _SuccessDrawSceneState extends State<SuccessDrawScene> {
  /// Fake network time for the redemption (demo data only).
  static const Duration demoLatency = Duration(milliseconds: 900);

  int _balance = 1000;
  int _vouchers = 0;
  bool _busy = false;
  bool _redeemed = false;
  bool _drawn = false;
  int _redraws = 0;
  int _generation = 0;
  Timer? _request;
  String _announced = '';

  void _redeem() {
    if (_busy || _redeemed) return; // runs once
    final generation = ++_generation;
    setState(() => _busy = true);
    _request = Timer(demoLatency, () {
      if (!mounted || generation != _generation) return;
      setState(() {
        _busy = false;
        _redeemed = true;
        _balance -= 500;
        _vouchers += 1;
        _announced = 'تم الاستبدال، أضيفت قسيمة 25 ريالًا';
      });
    });
  }

  void _redraw() => setState(() => _redraws++);

  void _press() => _redeemed ? _redraw() : _redeem();

  @override
  void dispose() {
    _request?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final success = Colors.green.shade600;
    final reduce = fxReduceMotion(context);
    return MotionPlayListener(
      play: widget.play,
      onPlay: _press,
      child: G2Frame(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('رصيدك: $_balance نقطة · القسائم: $_vouchers'),
                const SizedBox(height: 16),
                Center(
                  child: SizedBox.square(
                    dimension: 88,
                    child: AnimatedSwitcher(
                      duration: Duration(milliseconds: reduce ? 150 : 140),
                      child: !_redeemed
                          ? Icon(
                              Icons.confirmation_number_outlined,
                              key: const ValueKey('ticket'),
                              size: 64,
                              color: scheme.primary,
                            )
                          : G2Pulse(
                              key: const ValueKey('done'),
                              trigger: _redraws,
                              onMount: true,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: success.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: FxAnimatedCheck(
                                  size: 88,
                                  color: success,
                                  strokeWidth: 6,
                                  showCircle: false,
                                  delay: const Duration(milliseconds: 140),
                                  duration: const Duration(milliseconds: 640),
                                  curve: FxCurves.glide,
                                  trigger: _redraws,
                                  onAnimationEnd: () {
                                    if (mounted) setState(() => _drawn = true);
                                  },
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'استبدل 500 نقطة بقسيمة 25 ريالًا',
                  style: text.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : _press,
                  child: Text(
                    _busy
                        ? 'جارٍ الاستبدال…'
                        : _redeemed && _drawn
                        ? 'إعادة رسم العلامة'
                        : _redeemed
                        ? 'تم الاستبدال'
                        : 'استبدال',
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 12),
                G2Status(_announced),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── 13 Error Shake ─────────────────────────────────────────────────────────

class ErrorShakeScene extends StatefulWidget {
  const ErrorShakeScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<ErrorShakeScene> createState() => _ErrorShakeSceneState();
}

class _ErrorShakeSceneState extends State<ErrorShakeScene> {
  final TextEditingController _code = TextEditingController(text: 'SAVE02');
  final FocusNode _focus = FocusNode();
  int _errors = 0;
  int _successes = 0;
  String? _error;
  bool _applied = false;

  /// Enter in the field and the «تحقق» button both land here.
  void _verify() {
    setState(() {
      if (_code.text.trim().toUpperCase() == 'SAVE20') {
        _error = null;
        _applied = true;
        _successes++;
      } else {
        _applied = false;
        _error = 'الرمز غير صحيح، تحقّق من الأرقام';
        _errors++;
      }
    });
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final success = Colors.green.shade600;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _verify,
      child: G2Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('أدخل رمز الخصم (الصحيح: SAVE20)'),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: FxErrorShake(
                    trigger: _errors,
                    child: TextField(
                      key: const ValueKey('code-field'),
                      controller: _code,
                      focusNode: _focus,
                      textDirection: TextDirection.ltr,
                      textInputAction: TextInputAction.done,
                      // Keep the caret in the field after Enter.
                      onEditingComplete: () {},
                      onSubmitted: (_) => _verify(),
                      onChanged: (_) {
                        if (_error != null || _applied) {
                          setState(() {
                            _error = null;
                            _applied = false;
                          });
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'رمز الكوبون',
                        border: const OutlineInputBorder(),
                        errorText: _error,
                        errorMaxLines: 3,
                        helperText: _applied ? 'تم تطبيق الخصم' : null,
                        helperMaxLines: 2,
                        suffixIcon: _applied
                            ? G2Pulse(
                                trigger: _successes,
                                child: Icon(Icons.check_circle, color: success),
                              )
                            : (_error != null
                                  ? const Icon(Icons.error_outline)
                                  : null),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: FilledButton(
                    onPressed: _verify,
                    child: const Text('تحقق'),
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

// ── 14 Icon Morph ──────────────────────────────────────────────────────────

class IconMorphScene extends StatefulWidget {
  const IconMorphScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<IconMorphScene> createState() => _IconMorphSceneState();
}

class _IconMorphSceneState extends State<IconMorphScene> {
  static const _sections = <(IconData, String, String)>[
    (Icons.local_offer_outlined, 'القسائم', '3 قسائم فعّالة'),
    (Icons.stars_outlined, 'النقاط', '1,250 نقطة'),
    (Icons.receipt_long_outlined, 'سجل العمليات', 'آخر عملية: 50 ر.س'),
  ];

  final FocusNode _button = FocusNode();
  bool _open = false;

  void _toggle() => setState(() => _open = !_open);

  void _close() {
    if (!_open) return;
    setState(() => _open = false);
    _button.requestFocus();
  }

  @override
  void dispose() {
    _button.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _toggle,
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
        child: G2Frame(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Semantics(
                    expanded: _open,
                    child: IconButton(
                      focusNode: _button,
                      tooltip: _open ? 'إغلاق القائمة' : 'فتح القائمة',
                      onPressed: _toggle,
                      icon: FxMorphIcon(
                        isOpen: _open,
                        color: scheme.onSurface,
                        duration: const Duration(milliseconds: 470),
                        curve: FxCurves.glide,
                        middleBarDuration: const Duration(milliseconds: 200),
                        staggeredCross: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'المحفظة',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_open)
                for (var i = 0; i < _sections.length; i++)
                  G2Rise(
                    key: ValueKey(i),
                    delay: Duration(milliseconds: 60 * i),
                    child: Card(
                      child: ListTile(
                        leading: Icon(_sections[i].$1),
                        title: Text(_sections[i].$2),
                        subtitle: Text(_sections[i].$3),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 15 Elastic Toggle ──────────────────────────────────────────────────────

class ElasticToggleScene extends StatefulWidget {
  const ElasticToggleScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<ElasticToggleScene> createState() => _ElasticToggleSceneState();
}

class _ElasticToggleSceneState extends State<ElasticToggleScene> {
  bool _alerts = false;

  void _set(bool value) => setState(() => _alerts = value);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: () => _set(!_alerts),
      child: G2Frame(
        child: Card(
          child: InkWell(
            // The label flips the switch too; the switch itself carries the
            // semantics, so this is excluded from them.
            excludeFromSemantics: true,
            canRequestFocus: false,
            onTap: () => _set(!_alerts),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('التنبيهات', style: text.titleMedium),
                        Text(
                          _alerts ? 'التنبيهات مفعّلة' : 'التنبيهات متوقفة',
                          style: text.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Semantics(
                    label: 'التنبيهات',
                    child: FxAnimatedToggle(
                      value: _alerts,
                      onChanged: _set,
                      activeColor: scheme.primary,
                      inactiveColor: scheme.outlineVariant,
                      thumbColor: scheme.surface,
                      thumbDuration: const Duration(milliseconds: 480),
                      curve: FxCurves.glide,
                      colorDuration: const Duration(milliseconds: 300),
                      colorCurve: FxCurves.smoothStep,
                      thumbStretch: const Size(1.38, 0.82),
                      stretchDuration: const Duration(milliseconds: 490),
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

/// Scenes 11–15, for `group2Scenes`.
final List<MotionScene> group2ScenesA = <MotionScene>[
  MotionScene(
    number: 11,
    titleAr: 'نبضة المفضّلة',
    titleEn: 'Heart Burst',
    hint: 'اضغط القلب لإضافة العطر إلى المفضّلة، واضغطه ثانية لإزالته.',
    builder: (context, play) => HeartBurstScene(play: play),
  ),
  MotionScene(
    number: 12,
    titleAr: 'رسم علامة النجاح',
    titleEn: 'Success Draw',
    hint: 'اضغط «استبدال»، ثم «إعادة رسم العلامة» لإعادة الحركة فقط.',
    builder: (context, play) => SuccessDrawScene(play: play),
  ),
  MotionScene(
    number: 13,
    titleAr: 'اهتزاز عند الخطأ',
    titleEn: 'Error Shake',
    hint: 'اضغط «تحقق» أو Enter. جرّب SAVE20 للرمز الصحيح.',
    builder: (context, play) => ErrorShakeScene(play: play),
  ),
  MotionScene(
    number: 14,
    titleAr: 'تحوّل الأيقونة',
    titleEn: 'Icon Morph',
    hint: 'اضغط أيقونة القائمة لفتح المحفظة وإغلاقها. Escape يغلقها.',
    builder: (context, play) => IconMorphScene(play: play),
  ),
  MotionScene(
    number: 15,
    titleAr: 'مفتاح مرن',
    titleEn: 'Elastic Toggle',
    hint: 'اضغط المفتاح أو نصّه لتشغيل التنبيهات وإيقافها.',
    builder: (context, play) => ElasticToggleScene(play: play),
  ),
];
