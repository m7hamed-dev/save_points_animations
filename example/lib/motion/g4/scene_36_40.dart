import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g4/g4_common.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

// ── 36 Elastic Navigation Bar ──────────────────────────────────────────────

class ElasticNavScene extends StatefulWidget {
  const ElasticNavScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<ElasticNavScene> createState() => _ElasticNavSceneState();
}

class _ElasticNavSceneState extends State<ElasticNavScene> {
  static const _tabs = <(String, IconData, String)>[
    ('العروض', Icons.local_offer_outlined, '12 عرضًا جديدًا اليوم'),
    ('المفضّلة', Icons.favorite_border, '4 متاجر محفوظة'),
    ('المحفظة', Icons.account_balance_wallet_outlined, 'الرصيد 1,250 نقطة'),
  ];

  int _index = 0;

  /// +1 when the new tab is after the old one, −1 when before.
  int _from = 1;

  void _select(int i) {
    if (i == _index) return;
    setState(() {
      _from = i > _index ? 1 : -1;
      _index = i;
    });
  }

  void _play() => _select((_index + 1) % _tabs.length);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduce = fxReduceMotion(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // The new content comes in from the side of the chosen tab.
    final dx = 28.0 * _from * (rtl ? -1 : 1);
    final tab = _tabs[_index];
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G4FillFrame(
        child: Column(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: reduce ? 150 : 420),
                switchInCurve: FxCurves.glide,
                switchOutCurve: FxCurves.glide,
                transitionBuilder: (child, animation) {
                  final incoming = child.key == ValueKey(_index);
                  return FadeTransition(
                    opacity: animation,
                    child: incoming && !reduce
                        ? AnimatedBuilder(
                            animation: animation,
                            builder: (context, child) => Transform.translate(
                              offset: Offset(dx * (1 - animation.value), 0),
                              child: child,
                            ),
                            child: child,
                          )
                        : child,
                  );
                },
                child: Center(
                  key: ValueKey(_index),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(tab.$2, size: 48, color: scheme.primary),
                        const SizedBox(height: 12),
                        Text(tab.$1, style: theme.textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(tab.$3, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              child: FxElasticNavBar(
                currentIndex: _index,
                onTap: _select,
                tint: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                indicatorColor: scheme.primary.withValues(alpha: 0.18),
                color: scheme.onSurfaceVariant,
                selectedColor: scheme.primary,
                items: [
                  for (final t in _tabs)
                    FxNavItem(icon: Icon(t.$2, size: 22), label: t.$1),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 37 Pull to Refresh ─────────────────────────────────────────────────────

class PullRefreshScene extends StatefulWidget {
  const PullRefreshScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<PullRefreshScene> createState() => _PullRefreshSceneState();
}

class _PullRefreshSceneState extends State<PullRefreshScene>
    with SingleTickerProviderStateMixin {
  static const _latency = Duration(milliseconds: 940);
  static const _stagger = Duration(milliseconds: 68);
  static const _newCount = 3;

  static const _fresh = [
    'خصم 40% على الإلكترونيات',
    'قهوة مجانية مع كل طلب',
    'توصيل مجاني لمدة أسبوع',
    'خصم 15% على الأزياء',
    'استرداد 5% نقاط',
    'خصم 30% على السفر',
  ];

  final GlobalKey<FxRefreshIndicatorState> _indicator = GlobalKey();
  final List<String> _offers = [
    'خصم 20% على المطاعم',
    'اشترِ 1 واحصل على 1',
    'خصم 10% لأول طلب',
    'خصم 50 ريالًا على البقالة',
    'نقاط مضاعفة في الويكند',
    'خصم 25% على العطور',
    'هدية مع كل طلب فوق 200',
    'خصم 35% على الألعاب',
  ];

  /// Drives the rising entrance of the offers that just arrived.
  late final AnimationController _arrive = AnimationController(
    vsync: this,
    duration: FxMotionSpecs.riseDuration + _stagger * (_newCount - 1),
    value: 1,
  );

  Timer? _request;
  int _round = 0;
  int _fresh0 = 0;
  bool _fail = false;
  String _status = 'اسحب القائمة لأسفل من أعلاها';
  bool _error = false;

  Future<void> _refresh() {
    _request?.cancel();
    final done = Completer<void>();
    final round = ++_round;
    setState(() {
      _status = 'جارٍ التحديث';
      _error = false;
    });
    _request = Timer(_latency, () {
      // A newer request (or leaving the screen) makes this one stale.
      if (!mounted || round != _round) return;
      if (_fail) {
        setState(() {
          _status = 'تعذّر التحديث';
          _error = true;
        });
        done.completeError(StateError('demo failure'));
        return;
      }
      setState(() {
        for (var i = _newCount - 1; i >= 0; i--) {
          _offers.insert(0, _fresh[(_fresh0 + i) % _fresh.length]);
        }
        _fresh0 += _newCount;
        _status = 'تم التحديث، $_newCount عروض جديدة';
      });
      _arrive.forward(from: 0);
      done.complete();
    });
    return done.future;
  }

  void _play() => _indicator.currentState?.show();

  @override
  void dispose() {
    // The fake request is dropped; its result is never applied.
    _request?.cancel();
    _round++;
    _arrive.dispose();
    super.dispose();
  }

  Widget _tile(BuildContext context, int i) {
    Widget tile = ListTile(
      leading: const Icon(Icons.local_offer_outlined),
      title: Text(_offers[i]),
    );
    if (i < _newCount && _fresh0 > 0) {
      // The new offers rise in one after another, 68ms apart.
      final total = _arrive.duration!.inMicroseconds;
      final start = (_stagger * i).inMicroseconds / total;
      final end =
          (_stagger * i + FxMotionSpecs.riseDuration).inMicroseconds / total;
      final progress = _arrive.drive(
        CurveTween(curve: Interval(start, math.min(1, end))),
      );
      tile = fxReduceMotion(context)
          ? FadeTransition(opacity: progress, child: tile)
          : FxMotionSpecs.rise(progress, child: tile);
    }
    return tile;
  }

  @override
  Widget build(BuildContext context) {
    final returnDelay =
        _stagger * (_newCount - 1) + const Duration(milliseconds: 270);
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G4FillFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _play,
                    icon: const Icon(Icons.refresh),
                    label: const Text('تحديث'),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: _fail,
                        onChanged: (v) => setState(() => _fail = v),
                      ),
                      const Text('محاكاة فشل'),
                    ],
                  ),
                ],
              ),
            ),
            G4Status(_status, error: _error),
            Expanded(
              child: FxRefreshIndicator(
                key: _indicator,
                elasticPull: FxRefreshPull(returnDelay: returnDelay),
                onRefresh: _refresh,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  itemCount: _offers.length,
                  itemBuilder: _tile,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 38 3D Card Flip ────────────────────────────────────────────────────────

class CardFlipScene extends StatefulWidget {
  const CardFlipScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<CardFlipScene> createState() => _CardFlipSceneState();
}

class _CardFlipSceneState extends State<CardFlipScene> {
  final FxFlipCardController _card = FxFlipCardController();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const radius = BorderRadius.all(Radius.circular(20));
    final front = DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF6D365), Color(0xFFC79A2B)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'عضوية ذهبية',
              style: theme.textTheme.titleLarge?.copyWith(
                color: const Color(0xFF3B2A00),
                fontWeight: FontWeight.w800,
              ),
            ),
            const Text(
              'سارة أحمد · 1,250 نقطة',
              style: TextStyle(color: Color(0xFF3B2A00)),
            ),
          ],
        ),
      ),
    );
    // The barcode stays black on white in both themes so it scans.
    final back = DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        border: Border.all(color: const Color(0x22000000)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Expanded(
              child: CustomPaint(
                painter: _BarcodePainter(),
                child: SizedBox.expand(),
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              label: 'رقم العضوية 0042 1187 5530',
              child: const ExcludeSemantics(
                child: G4Ltr(
                  '0042 1187 5530',
                  style: TextStyle(color: Colors.black, letterSpacing: 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return MotionPlayListener(
      play: widget.play,
      onPlay: _card.flip,
      child: G4Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'انقر البطاقة أو اسحبها أفقيًا',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Semantics(
              button: true,
              label: 'اقلب البطاقة',
              child: AspectRatio(
                aspectRatio: 1.6,
                child: FxFlipCard(
                  controller: _card,
                  draggable: true,
                  curve: FxCurves.glide,
                  durationFor: (degrees) =>
                      Duration(milliseconds: (310 + 2 * degrees).round()),
                  front: front,
                  back: back,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarcodePainter extends CustomPainter {
  const _BarcodePainter();

  // A fixed demo pattern of bar widths (in units).
  static const _bars = [
    2, 1, 1, 3, 1, 2, 2, 1, 3, 1, 1, 2, 1, 1, 3, 2, 1, 2, 1, 3, 1, 1, 2, 2, //
    1, 3, 1, 2, 1, 1, 2, 3, 1, 1, 2, 1, 3, 1, 2, 1,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final units = _bars.fold<int>(0, (a, b) => a + b);
    final unit = size.width / units;
    final paint = Paint()..color = Colors.black;
    var x = 0.0;
    for (var i = 0; i < _bars.length; i++) {
      final w = _bars[i] * unit;
      if (i.isEven) canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), paint);
      x += w;
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter oldDelegate) => false;
}

// ── 39 Hold to Claim ───────────────────────────────────────────────────────

class HoldClaimScene extends StatefulWidget {
  const HoldClaimScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<HoldClaimScene> createState() => _HoldClaimSceneState();
}

class _HoldClaimSceneState extends State<HoldClaimScene> {
  final FxConfettiController _confetti = FxConfettiController();
  int _balance = 1250;
  bool _claimed = false;
  bool _preview = false;

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  void _onClaimed() {
    if (_claimed) return; // +100 once until the example is reset.
    setState(() {
      _claimed = true;
      _preview = false;
      _balance += 100;
    });
    if (!fxReduceMotion(context)) _confetti.play();
  }

  void _reset() => setState(() {
    _claimed = false;
    _preview = false;
    _balance = 1250;
  });

  // Auto-play previews the celebration only: no points change hands.
  void _play() {
    if (_claimed) {
      _reset();
      return;
    }
    setState(() => _preview = true);
    if (!fxReduceMotion(context)) _confetti.play();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G4Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                'الرصيد: $_balance نقطة',
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 24),
            FxConfetti(
              controller: _confetti,
              particleCount: 28,
              duration: const Duration(milliseconds: 1190),
              child: FxHoldButton(
                holdDuration: const Duration(milliseconds: 1000),
                pressedScale: 0.92,
                releaseDuration: const Duration(milliseconds: 210),
                enabled: !_claimed,
                size: 132,
                strokeWidth: 6,
                color: scheme.primary,
                backgroundColor: scheme.primary.withValues(alpha: 0.15),
                onConfirmed: _onClaimed,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: FittedBox(
                    child: Text(
                      _claimed ? 'تم الاستلام' : 'هدية\n100 نقطة',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            G4Status(
              _claimed
                  ? 'استلمت 100 نقطة'
                  : _preview
                  ? 'معاينة فقط — اضغط مطوّلًا ثانية كاملة للاستلام'
                  : 'اضغط مطوّلًا ثانية كاملة',
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.restart_alt),
              label: const Text('إعادة المثال'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 40 Radial Action Menu ──────────────────────────────────────────────────

class RadialMenuScene extends StatefulWidget {
  const RadialMenuScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<RadialMenuScene> createState() => _RadialMenuSceneState();
}

class _RadialMenuSceneState extends State<RadialMenuScene> {
  static const _actions = <(String, IconData, String)>[
    ('المفضّلة', Icons.favorite_border, 'أُضيف إلى المفضّلة'),
    ('المحفظة', Icons.account_balance_wallet_outlined, 'حُفظ في المحفظة'),
    ('التذكير', Icons.alarm, 'سنذكّرك قبل انتهاء العرض'),
    ('الرمز', Icons.qr_code_2, 'نُسخ الرمز SAVE20'),
  ];

  final FxCircularMenuController _menu = FxCircularMenuController();
  String _result = 'اضغط «+» لعرض الإجراءات';

  void _choose(int i) {
    setState(() => _result = _actions[i].$3);
    _menu.close();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _menu.toggle,
      child: G4Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            G4Status(_result),
            // Room for the 84px fan around the button.
            SizedBox(
              height: 280,
              child: Center(
                child: FxCircularMenu(
                  controller: _menu,
                  // Up first, then toward the reading end, down, and back.
                  startAngle: -math.pi / 2,
                  sweepAngle: (rtl ? -1 : 1) * 3 * math.pi / 2,
                  radius: 84,
                  duration: const Duration(milliseconds: 420),
                  itemDuration: const Duration(milliseconds: 490),
                  closeDuration: const Duration(milliseconds: 235),
                  stagger: const Duration(milliseconds: 55),
                  closeStagger: const Duration(milliseconds: 25),
                  itemStartScale: 0.30,
                  itemCurve: FxCurves.springBack,
                  iconCurve: FxCurves.glide,
                  closeOnTapOutside: true,
                  backgroundColor: scheme.primary,
                  semanticsLabel: 'إجراءات الكوبون',
                  icon: Icon(Icons.add, color: scheme.onPrimary),
                  children: [
                    for (var i = 0; i < _actions.length; i++)
                      IconButton.filledTonal(
                        tooltip: _actions[i].$1,
                        onPressed: () => _choose(i),
                        icon: Icon(_actions[i].$2),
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
