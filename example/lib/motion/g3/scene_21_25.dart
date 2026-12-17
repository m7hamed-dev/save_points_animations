import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

/// Shared scroll-safe frame for a scene: centered, padded, never overflowing.
class G3Frame extends StatelessWidget {
  const G3Frame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 32),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

// ── 21 Blur Reveal ─────────────────────────────────────────────────────────

class BlurRevealScene extends StatefulWidget {
  const BlurRevealScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<BlurRevealScene> createState() => _BlurRevealSceneState();
}

class _BlurRevealSceneState extends State<BlurRevealScene> {
  bool _revealed = false;

  void _toggle() => setState(() => _revealed = !_revealed);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final code = Directionality(
      textDirection: TextDirection.ltr,
      child: Text(
        'SAVE20',
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: 4,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
    return MotionPlayListener(
      play: widget.play,
      onPlay: _toggle,
      child: G3Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('رمز الكوبون', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: scheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    // The blur is visual only: the code is still in memory
                    // and in the tree. Screen readers get it only when shown.
                    child: Semantics(
                      label: _revealed ? 'SAVE20' : 'رمز مخفي',
                      child: ExcludeSemantics(
                        child: code
                            .animate(
                              target: _revealed ? 1 : 0,
                              duration: const Duration(milliseconds: 630),
                              curve: FxCurves.glide,
                            )
                            .blur(begin: 9, end: 0)
                            .fade(begin: 0.65, end: 1)
                            .scale(begin: 1.12, end: 1),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _toggle,
              icon: Icon(_revealed ? Icons.visibility_off : Icons.visibility),
              label: Text(_revealed ? 'إخفاء الرمز' : 'كشف الرمز'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 22 Parallax Scroll ─────────────────────────────────────────────────────

class ParallaxScrollScene extends StatefulWidget {
  const ParallaxScrollScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<ParallaxScrollScene> createState() => _ParallaxScrollSceneState();
}

class _ParallaxScrollSceneState extends State<ParallaxScrollScene> {
  final ScrollController _scroll = ScrollController();

  static const _offers = <(String, String)>[
    ('خصم 20% على المطاعم', 'SAVE20'),
    ('توصيل مجاني فوق 100 ريال', 'FREESHIP'),
    ('اشترِ 1 واحصل على 1', 'BOGO'),
    ('خصم 50 ريالًا على الإلكترونيات', 'TECH50'),
    ('خصم 15% على الأزياء', 'STYLE15'),
    ('قهوة مجانية مع كل طلب', 'COFFEE'),
    ('خصم 10% لأول طلب', 'HELLO10'),
    ('استرداد 5% نقاط', 'POINTS5'),
    ('خصم 30% على السفر', 'TRIP30'),
    ('خصم 25 ريالًا على البقالة', 'FRESH25'),
  ];

  Future<void> _play() async {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    await _scroll.animateTo(
      math.min(300, max),
      duration: const Duration(milliseconds: 900),
      curve: FxCurves.glide,
    );
    if (!mounted || !_scroll.hasClients) return;
    await _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 900),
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
    final dark = theme.brightness == Brightness.dark;
    final sky = dark
        ? const [Color(0xFF0F1A3A), Color(0xFF34305E)]
        : const [Color(0xFFFF9A62), Color(0xFFFFD6A0)];
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: ListView.builder(
        controller: _scroll,
        itemCount: _offers.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return FxScrollParallaxHeader(
              controller: _scroll,
              height: 220,
              layers: [
                FxScrollLayer(
                  ratio: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: sky,
                      ),
                    ),
                  ),
                ),
                FxScrollLayer(
                  ratio: 0.75,
                  child: Align(
                    alignment: const Alignment(0.55, -0.2),
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dark
                            ? const Color(0xFFF1EBD0)
                            : const Color(0xFFFFE27A),
                      ),
                    ),
                  ),
                ),
                FxScrollLayer(
                  ratio: 0.43,
                  child: CustomPaint(
                    painter: _HillsPainter(
                      color: dark
                          ? const Color(0xFF2A2F55)
                          : const Color(0xFFE07A5F),
                      height: 0.42,
                      phase: 0.4,
                    ),
                  ),
                ),
                FxScrollLayer(
                  ratio: 0.09,
                  child: CustomPaint(
                    painter: _HillsPainter(
                      color: dark
                          ? const Color(0xFF181C38)
                          : const Color(0xFF8E4A49),
                      height: 0.28,
                      phase: 1.7,
                    ),
                  ),
                ),
                FxScrollLayer(
                  ratio: 0.52,
                  fade: true,
                  decorative: false,
                  child: Align(
                    alignment: const Alignment(0, -0.55),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'عروض نهاية الأسبوع',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          shadows: const [
                            Shadow(color: Color(0x99000000), blurRadius: 6),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          final (title, code) = _offers[i - 1];
          return ListTile(
            leading: const Icon(Icons.local_offer_outlined),
            title: Text(title),
            subtitle: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(code, textAlign: TextAlign.end),
            ),
          );
        },
      ),
    );
  }
}

class _HillsPainter extends CustomPainter {
  _HillsPainter({
    required this.color,
    required this.height,
    required this.phase,
  });

  final Color color;
  final double height;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height * (1 - height);
    final path = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width; x += 6) {
      final y =
          base +
          math.sin(x / size.width * math.pi * 2 + phase) * 14 +
          math.sin(x / size.width * math.pi * 5 + phase) * 6;
      path.lineTo(x, y);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HillsPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.height != height ||
      oldDelegate.phase != phase;
}

// ── 23 3D Tilt ─────────────────────────────────────────────────────────────

class TiltScene extends StatefulWidget {
  const TiltScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<TiltScene> createState() => _TiltSceneState();
}

class _TiltSceneState extends State<TiltScene> {
  final GlobalKey _cardKey = GlobalKey();
  final List<Timer> _timers = <Timer>[];
  static const int _pointer = 7023;
  bool _down = false;

  /// Demo playback: a synthetic finger touches each corner, then lifts.
  void _play() {
    _cancel();
    final box = _cardKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final size = box.size;
    Offset at(double fx, double fy) =>
        box.localToGlobal(Offset(size.width * fx, size.height * fy));
    final points = [
      at(0.97, 0.03),
      at(0.03, 0.03),
      at(0.03, 0.97),
      at(0.97, 0.97),
    ];
    _send(PointerDownEvent(pointer: _pointer, position: points.first));
    _down = true;
    for (var i = 1; i < points.length; i++) {
      _timers.add(
        Timer(Duration(milliseconds: 300 * i), () {
          if (!mounted) return;
          _send(
            PointerMoveEvent(
              pointer: _pointer,
              position: points[i],
              delta: points[i] - points[i - 1],
            ),
          );
        }),
      );
    }
    _timers.add(
      Timer(Duration(milliseconds: 300 * points.length), () {
        if (!mounted) return;
        _send(PointerUpEvent(pointer: _pointer, position: points.last));
        _down = false;
      }),
    );
  }

  void _send(PointerEvent event) =>
      GestureBinding.instance.handlePointerEvent(event);

  void _cancel() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    if (_down) {
      _down = false;
      _send(const PointerCancelEvent(pointer: _pointer));
    }
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final scheme = theme.colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G3Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FxTiltGlareCard(
              key: _cardKey,
              followTouch: true,
              maxTiltXDegrees: 18.5,
              maxTiltYDegrees: 19.5,
              responseDuration: const Duration(milliseconds: 100),
              responseCurve: FxCurves.glide,
              returnDuration: const Duration(milliseconds: 560),
              returnCurve: FxCurves.springBack,
              glareColor: dark
                  ? const Color(0x59FFFFFF)
                  : const Color(0x40FFFFFF),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: [scheme.primary, scheme.tertiary],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'بطاقة التوفير',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onPrimary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Semantics(
                      label: '1250 نقطة',
                      child: ExcludeSemantics(
                        child: Text(
                          '1250 نقطة',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'تنتهي في 12/2027',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 24 Liquid Morph ────────────────────────────────────────────────────────

class LiquidMorphScene extends StatefulWidget {
  const LiquidMorphScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<LiquidMorphScene> createState() => _LiquidMorphSceneState();
}

class _LiquidMorphSceneState extends State<LiquidMorphScene> {
  static const _offers = <(String, String)>[
    ('HELLO10', 'خصم 10%'),
    ('SAVE20', 'خصم 20%'),
  ];

  int _index = 0;

  void _toggle() => setState(() => _index = (_index + 1) % _offers.length);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final palettes = dark
        ? const [
            [Color(0xFF8E2E5A), Color(0xFF9C4A1A)],
            [Color(0xFF2A3F8F), Color(0xFF14665A)],
          ]
        : const [
            [Color(0xFFC2185B), Color(0xFFD84315)],
            [Color(0xFF283593), Color(0xFF00695C)],
          ];
    return MotionPlayListener(
      play: widget.play,
      onPlay: _toggle,
      child: G3Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: 'بدّل العرض',
              child: GestureDetector(
                onTap: _toggle,
                child: FxLiquidMorph(
                  index: _index,
                  palettes: palettes,
                  childBuilder: (context, i) {
                    final (code, label) = _offers[i];
                    return Semantics(
                      label: 'العرض الحالي: $code، $label',
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                code,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                            Text(
                              label,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _toggle,
              icon: const Icon(Icons.swap_horiz),
              label: const Text('بدّل العرض'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 25 Skeleton To Content ─────────────────────────────────────────────────

enum _Mode { normal, instant, fail }

class SkeletonScene extends StatefulWidget {
  const SkeletonScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<SkeletonScene> createState() => _SkeletonSceneState();
}

class _SkeletonSceneState extends State<SkeletonScene> {
  /// Demo latency of the fake request (not the motion timing).
  static const demoLatency = Duration(milliseconds: 1230);

  static const _batches = <List<(String, String)>>[
    [
      ('خصم 20% على المطاعم', 'حتى نهاية الشهر'),
      ('توصيل مجاني', 'للطلبات فوق 100 ريال'),
      ('اشترِ 1 واحصل على 1', 'على المشروبات'),
    ],
    [
      ('خصم 50 ريالًا', 'على الإلكترونيات'),
      ('قهوة مجانية', 'مع كل طلب إفطار'),
      ('خصم 15%', 'على الأزياء'),
    ],
  ];

  _Mode _mode = _Mode.normal;
  bool _loading = false;
  Object? _error;
  int _batch = 0;
  int _generation = 0;
  Timer? _request;
  String _status = '';

  void _refresh() {
    if (_loading) return; // One request at a time.
    final generation = ++_generation;
    final mode = _mode;
    setState(() {
      _loading = true;
      _status = 'جارٍ تحميل العروض';
    });
    _request?.cancel();
    _request = Timer(
      mode == _Mode.instant ? const Duration(milliseconds: 80) : demoLatency,
      () {
        if (!mounted || generation != _generation) return;
        setState(() {
          _loading = false;
          if (mode == _Mode.fail) {
            _error = 'network';
            _status = 'تعذّر تحميل العروض';
          } else {
            _error = null;
            _batch = (_batch + 1) % _batches.length;
            _status = 'تم تحديث 3 عروض';
          }
        });
      },
    );
  }

  @override
  void dispose() {
    _request?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final titleSize = theme.textTheme.titleSmall?.fontSize ?? 14;
    final bodySize = theme.textTheme.bodySmall?.fontSize ?? 12;
    final base = scheme.surfaceContainerHighest;
    final highlight = scheme.surfaceContainerLow;
    const shimmer = Duration(milliseconds: 1100);
    final items = _batches[_batch];
    return MotionPlayListener(
      play: widget.play,
      onPlay: () {
        setState(() => _mode = _Mode.normal);
        _refresh();
      },
      child: G3Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (mode, label) in const [
                  (_Mode.normal, 'عادي'),
                  (_Mode.instant, 'فوري'),
                  (_Mode.fail, 'فشل'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _mode == mode,
                    onSelected: (_) => setState(() => _mode = mode),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FxSkeletonSwitcher(
              loading: _loading,
              error: _error,
              itemCount: 3,
              loadingLabel: 'جارٍ تحميل العروض',
              itemBuilder: (context, i) {
                final (title, desc) = items[i];
                return _OfferRow(
                  leading: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.local_offer,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  title: Text(title, style: theme.textTheme.titleSmall),
                  subtitle: Text(desc, style: theme.textTheme.bodySmall),
                );
              },
              skeletonBuilder: (context, i) => _OfferRow(
                leading: FxSkeleton(
                  width: 56,
                  height: 56,
                  borderRadius: 12,
                  baseColor: base,
                  highlightColor: highlight,
                  shimmerDuration: shimmer,
                  directional: true,
                ),
                title: FxSkeleton(
                  height: scaler.scale(titleSize) * 1.3,
                  baseColor: base,
                  highlightColor: highlight,
                  shimmerDuration: shimmer,
                  directional: true,
                ),
                subtitle: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 0.6,
                  child: FxSkeleton(
                    height: scaler.scale(bodySize) * 1.3,
                    baseColor: base,
                    highlightColor: highlight,
                    shimmerDuration: shimmer,
                    directional: true,
                  ),
                ),
              ),
              errorBuilder: (context, error) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Icon(Icons.wifi_off, color: scheme.error),
                      const SizedBox(height: 8),
                      const Text('تعذّر تحميل العروض'),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () {
                          setState(() => _mode = _Mode.normal);
                          _refresh();
                        },
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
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
              onPressed: _loading ? null : _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('تحديث'),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfferRow extends StatelessWidget {
  const _OfferRow({
    required this.leading,
    required this.title,
    required this.subtitle,
  });

  final Widget leading;
  final Widget title;
  final Widget subtitle;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [title, const SizedBox(height: 6), subtitle],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
