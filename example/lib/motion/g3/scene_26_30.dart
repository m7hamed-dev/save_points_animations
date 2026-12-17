import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g3/scene_21_25.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

// ── 26 Text Reveal ─────────────────────────────────────────────────────────

class TextRevealScene extends StatefulWidget {
  const TextRevealScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<TextRevealScene> createState() => _TextRevealSceneState();
}

class _TextRevealSceneState extends State<TextRevealScene> {
  int _run = 0;

  // A new key restarts the sequence from the first word.
  void _replay() => setState(() => _run++);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final sentence = rtl
        ? 'كل كوبون يقرّبك من هديتك القادمة'
        : 'Every coupon brings you closer to your next gift';
    return MotionPlayListener(
      play: widget.play,
      onPlay: _replay,
      child: G3Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FxWordsText(
              sentence,
              key: ValueKey<int>(_run),
              interval: const Duration(milliseconds: 155),
              wordDuration: const Duration(milliseconds: 520),
              curve: FxCurves.glide,
              wordOffset: const Offset(12, 10),
              wordBlur: 7,
              semanticsAsSentence: true,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _replay,
              icon: const Icon(Icons.replay),
              label: const Text('أعد'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 27 Animated Gradient ───────────────────────────────────────────────────

class RotatingGradientScene extends StatefulWidget {
  const RotatingGradientScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<RotatingGradientScene> createState() => _RotatingGradientSceneState();
}

class _RotatingGradientSceneState extends State<RotatingGradientScene> {
  static const _light = <List<Color>>[
    [Color(0xFFFF5E9C), Color(0xFF2EC4B6), Color(0xFF7B5CFF)],
    [Color(0xFFFFB347), Color(0xFFFF5E9C), Color(0xFF3A86FF)],
    [Color(0xFF06D6A0), Color(0xFF7B5CFF), Color(0xFFFF7B54)],
  ];
  static const _dark = <List<Color>>[
    [Color(0xFFB03A6E), Color(0xFF1B8A80), Color(0xFF5440B8)],
    [Color(0xFFB37A2E), Color(0xFFB03A6E), Color(0xFF2A5FB3)],
    [Color(0xFF07936F), Color(0xFF5440B8), Color(0xFFB35638)],
  ];

  int _palette = 0;
  String _status = '';

  void _change() => setState(() {
    _palette++;
    _status = 'تم تغيير الألوان';
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final palettes = dark ? _dark : _light;
    final colors = palettes[_palette % palettes.length];
    return MotionPlayListener(
      play: widget.play,
      onPlay: _change,
      child: G3Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FxRotatingBackdrop(
              trigger: _palette,
              background: CustomPaint(
                painter: _SpotsPainter(
                  colors: colors,
                  base: dark
                      ? const Color(0xFF1A1530)
                      : const Color(0xFFFCE8F1),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                // A fixed scrim keeps the text legible at every angle.
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0x8C000000),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.workspace_premium, color: Colors.white),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'عضوية ذهبية',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'خصم 30%',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                _status,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _change,
              icon: const Icon(Icons.palette_outlined),
              label: const Text('غيّر الألوان'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotsPainter extends CustomPainter {
  _SpotsPainter({required this.colors, required this.base});

  final List<Color> colors;
  final Color base;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final r = size.shortestSide * 0.45;
    final spots = <Offset>[
      Offset(size.width * 0.3, size.height * 0.3),
      Offset(size.width * 0.72, size.height * 0.4),
      Offset(size.width * 0.45, size.height * 0.75),
    ];
    for (var i = 0; i < spots.length; i++) {
      final c = colors[i % colors.length];
      canvas.drawCircle(
        spots[i],
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [c, c.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: spots[i], radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(_SpotsPainter oldDelegate) =>
      !listEquals(oldDelegate.colors, colors) || oldDelegate.base != base;
}

// ── 28 Expandable Card ─────────────────────────────────────────────────────

class ExpandableCardScene extends StatefulWidget {
  const ExpandableCardScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<ExpandableCardScene> createState() => _ExpandableCardSceneState();
}

class _ExpandableCardSceneState extends State<ExpandableCardScene> {
  static const _terms = <String>[
    'الحد الأدنى 100 ريال',
    'أقصى خصم 50 ريالًا',
    'استخدام لمرة واحدة',
  ];
  static const _open = Duration(milliseconds: 460);
  static const _lineDelay = Duration(milliseconds: 65);
  static const _lineGap = Duration(milliseconds: 47);
  static const _lineDuration = Duration(milliseconds: 300);

  bool _expanded = false;

  void _toggle() => setState(() => _expanded = !_expanded);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduce = fxReduceMotion(context);
    final total = _open.inMicroseconds;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _toggle,
      child: G3Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FxExpandable(
                  expanded: _expanded,
                  onExpansionChanged: (v) => setState(() => _expanded = v),
                  duration: reduce ? const Duration(milliseconds: 150) : _open,
                  curve: reduce ? FxCurves.smoothStep : FxCurves.glide,
                  fadeDuration: reduce
                      ? const Duration(milliseconds: 150)
                      : const Duration(milliseconds: 340),
                  chevronColor: scheme.onSurfaceVariant,
                  header: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        const Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            'SAVE20',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'الشروط',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  body: const SizedBox.shrink(),
                  bodyBuilder: (context, progress, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Divider(color: scheme.outlineVariant),
                      for (var i = 0; i < _terms.length; i++)
                        _TermLine(
                          progress: progress,
                          // Lines start 65 ms in, 47 ms apart; closing hides
                          // them together.
                          interval: reduce || total == 0
                              ? null
                              : Interval(
                                  (_lineDelay + _lineGap * i).inMicroseconds /
                                      total,
                                  math.min(
                                    1,
                                    (_lineDelay + _lineGap * i + _lineDuration)
                                            .inMicroseconds /
                                        total,
                                  ),
                                  curve: FxCurves.glide,
                                ),
                          child: Text(_terms[i]),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Card(
              child: ListTile(
                leading: Icon(Icons.local_offer_outlined),
                title: Text('توصيل مجاني'),
                subtitle: Text('للطلبات فوق 100 ريال'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TermLine extends StatelessWidget {
  const _TermLine({
    required this.progress,
    required this.interval,
    required this.child,
  });

  final Animation<double> progress;
  final Interval? interval;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: AnimatedBuilder(
        animation: progress,
        child: child,
        builder: (context, child) {
          final interval = this.interval;
          final closing =
              progress.status == AnimationStatus.reverse ||
              progress.status == AnimationStatus.completed;
          if (interval == null || closing) return child!;
          final t = interval.transform(progress.value);
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, 8 * (1 - t)),
              child: child,
            ),
          );
        },
      ),
    );
  }
}

// ── 29 Scroll Linked Animation ─────────────────────────────────────────────

class ScrollLinkedScene extends StatefulWidget {
  const ScrollLinkedScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<ScrollLinkedScene> createState() => _ScrollLinkedSceneState();
}

class _ScrollLinkedSceneState extends State<ScrollLinkedScene> {
  final ScrollController _scroll = ScrollController();

  Future<void> _play() async {
    if (!_scroll.hasClients) return;
    await _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 1400),
      curve: FxCurves.glide,
    );
    if (!mounted || !_scroll.hasClients) return;
    await _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 1400),
      curve: FxCurves.glide,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduce = fxReduceMotion(context);
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: scheme.surfaceContainer,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: FxScrollProgressBuilder(
                controller: _scroll,
                builder: (context, p) {
                  final percent = '${(p * 100).round()}%';
                  // The ornament is decoration: frozen under reduced motion.
                  final q = reduce ? 0.0 : p;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'تصفّح العروض',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              percent,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        label: 'تقدّم التصفح',
                        value: percent,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: SizedBox(
                            height: 6,
                            child: ColoredBox(
                              color: scheme.primary.withValues(alpha: 0.15),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: FractionallySizedBox(
                                  widthFactor: p,
                                  heightFactor: 1,
                                  child: ColoredBox(color: scheme.primary),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 32,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: ExcludeSemantics(
                            child: Transform.translate(
                              // Toward the reading end, like the bar.
                              offset: Offset(
                                (Directionality.of(context) == TextDirection.rtl
                                        ? -1
                                        : 1) *
                                    q *
                                    110,
                                0,
                              ),
                              child: Transform.rotate(
                                angle: (-29 + q * 85) * math.pi / 180,
                                child: Icon(
                                  Icons.local_offer,
                                  color: scheme.tertiary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              itemCount: 30,
              itemBuilder: (context, i) => ListTile(
                leading: CircleAvatar(child: Text('${i + 1}')),
                title: Text('عرض رقم ${i + 1}'),
                subtitle: Text('خصم ${5 + (i * 7) % 45}% على مشترياتك'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── 30 Floating Glass Notification ─────────────────────────────────────────

class GlassNotificationScene extends StatefulWidget {
  const GlassNotificationScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<GlassNotificationScene> createState() => _GlassNotificationSceneState();
}

class _GlassNotificationSceneState extends State<GlassNotificationScene> {
  static const _messages = <String>[
    'تمت إضافة 50 نقطة إلى محفظتك',
    'كوبون SAVE20 ينتهي غدًا',
    'وصلك كوبون جديد: HELLO10',
  ];

  int _sent = 0;
  int? _current;

  void _send() => setState(() => _current = _sent++);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final current = _current;
    final text = dark ? Colors.white : const Color(0xFF1C1C1E);
    return MotionPlayListener(
      play: widget.play,
      onPlay: _send,
      child: FxGlassNotification(
        tint: dark ? const Color(0xCC1E1E24) : const Color(0xCCFFFFFF),
        borderColor: dark ? const Color(0x33FFFFFF) : const Color(0x55FFFFFF),
        closeColor: text,
        closeLabel: 'إغلاق',
        onDismissed: () => setState(() => _current = null),
        notification: current == null
            ? null
            : Row(
                key: ValueKey<int>(current),
                children: [
                  Icon(Icons.notifications_active, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _messages[current % _messages.length],
                      style: theme.textTheme.bodyMedium?.copyWith(color: text),
                    ),
                  ),
                ],
              ),
        child: G3Frame(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 72),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF5B5FEF), Color(0xFFFF6CAB)],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'المحفظة',
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '1250 نقطة',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _send,
                icon: const Icon(Icons.send),
                label: const Text('أرسل إشعارًا'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
