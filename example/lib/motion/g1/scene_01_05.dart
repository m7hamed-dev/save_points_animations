import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g1/g1_common.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

// ── 01 Smart Animated List ────────────────────────────────────────────────

class SmartListScene extends StatefulWidget {
  const SmartListScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<SmartListScene> createState() => _SmartListSceneState();
}

class _SmartListSceneState extends State<SmartListScene> {
  static const List<G1Coupon> _pool = [
    G1Coupon('NEW40', 'كوبون الترحيب', 40),
    G1Coupon('FRIDAY45', 'عرض الجمعة', 45),
    G1Coupon('SNACK15', 'خصم الوجبات', 15),
    G1Coupon('TECH60', 'خصم الإلكترونيات', 60),
  ];

  List<G1Coupon> _coupons = const [
    G1Coupon('SAVE20', 'خصم 20%', 50),
    G1Coupon('FLAT30', 'خصم ثابت', 30),
    G1Coupon('WEEKEND10', 'عطلة نهاية الأسبوع', 25),
  ];
  int _added = 0;
  int _step = 0;

  void _add() {
    final base = _pool[_added % _pool.length];
    final round = _added ~/ _pool.length;
    final coupon = round == 0
        ? base
        : G1Coupon('${base.code}-$round', base.title, base.saving);
    _added++;
    setState(() => _coupons = [coupon, ..._coupons]);
    g1Announce(context, 'أُضيف كوبون ${coupon.code}');
  }

  void _sort() {
    setState(
      () =>
          _coupons = List.of(_coupons)
            ..sort((a, b) => b.saving.compareTo(a.saving)),
    );
    g1Announce(context, 'رُتّبت القائمة حسب التوفير');
  }

  void _delete(String code) {
    // A card that is already leaving is gone from the data: ignore it.
    if (!_coupons.any((c) => c.code == code)) return;
    setState(() => _coupons = _coupons.where((c) => c.code != code).toList());
    g1Announce(context, 'حُذف كوبون $code');
  }

  void _onPlay() {
    switch (_step++ % 3) {
      case 0:
        _add();
      case 1:
        _sort();
      default:
        if (_coupons.isEmpty) {
          _add();
        } else {
          _delete(_coupons.last.code);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MotionPlayListener(
      play: widget.play,
      onPlay: _onPlay,
      child: G1Frame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('g1-01-add'),
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة'),
                ),
                OutlinedButton.icon(
                  key: const Key('g1-01-sort'),
                  onPressed: _sort,
                  icon: const Icon(Icons.sort),
                  label: const Text('فرز حسب التوفير'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FxSmartList<G1Coupon>(
              items: _coupons,
              idOf: (c) => c.code,
              itemBuilder: (context, c, _) =>
                  _SmartCouponCard(coupon: c, onDelete: () => _delete(c.code)),
              emptyBuilder: (context) => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('لا توجد كوبونات')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmartCouponCard extends StatelessWidget {
  const _SmartCouponCard({required this.coupon, required this.onDelete});

  final G1Coupon coupon;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Focus(
      // Delete on a focused card removes it (a familiar list shortcut).
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.delete) {
          onDelete();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: G1CardSurface(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  G1Ltr(coupon.code, style: text.titleMedium),
                  Text(coupon.title, style: text.bodySmall),
                  Text(
                    'توفير ${coupon.saving} ر.س على سلة $g1Basket ر.س',
                    style: text.bodyMedium,
                  ),
                ],
              ),
            ),
            IconButton(
              key: ValueKey('g1-01-delete-${coupon.code}'),
              tooltip: 'حذف ${coupon.code}',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 02 Shared Element Morph ───────────────────────────────────────────────

class SharedMorphScene extends StatefulWidget {
  const SharedMorphScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<SharedMorphScene> createState() => _SharedMorphSceneState();
}

class _SharedMorphSceneState extends State<SharedMorphScene> {
  bool _open = false;

  void _set(bool open) => setState(() => _open = open);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return MotionPlayListener(
      play: widget.play,
      onPlay: () => _set(!_open),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FxSharedMorph(
          key: const Key('g1-02-morph'),
          expanded: _open,
          onExpandedChanged: _set,
          onAnimationEnd: (open) {
            if (open) {
              g1Announce(context, 'خصم 20%، توفير 50 ريالًا، الرمز SAVE20');
            }
          },
          color: scheme.primaryContainer,
          shadowColor: dark ? null : const Color(0x33000000),
          semanticLabel: 'كوبون خصم 20%',
          builder: (context, t) => Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'خصم 20%',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'على مشترياتك من المتجر',
                      style: TextStyle(color: scheme.onPrimaryContainer),
                    ),
                  ],
                ),
              ),
              // Points to "back" once open: right in RTL, left in LTR.
              Transform.rotate(
                angle: (1 - t) * math.pi,
                child: Icon(Icons.arrow_back, color: scheme.onPrimaryContainer),
              ),
            ],
          ),
          details: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'توفير 50 ر.س على سلة 250 ر.س',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'الرمز: ',
                      style: TextStyle(color: scheme.onPrimaryContainer),
                    ),
                    G1Ltr(
                      'SAVE20',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: scheme.onPrimaryContainer,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'صالح حتى نهاية الشهر لجميع الأقسام. لا يُجمع مع عروض أخرى. '
                  'انقر البطاقة أو السهم أو زر الرجوع للإغلاق.',
                  style: TextStyle(color: scheme.onPrimaryContainer),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── 03 Spring Press ───────────────────────────────────────────────────────

class SpringPressScene extends StatefulWidget {
  const SpringPressScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<SpringPressScene> createState() => _SpringPressSceneState();
}

class _SpringPressSceneState extends State<SpringPressScene>
    with SingleTickerProviderStateMixin {
  final GlobalKey _button = GlobalKey();
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: FxMotionSpecs.pulseDuration,
    value: 1,
  );
  int _points = 120;

  // Auto-play drives the real button with a synthetic touch.
  Timer? _autoUp;
  int? _autoPointer;
  Offset _autoAt = Offset.zero;
  int _autoView = 0;
  static int _nextPointer = 7100;

  @override
  void dispose() {
    _autoUp?.cancel();
    // Lift a synthetic finger that is still down, after this frame.
    final pointer = _autoPointer;
    if (pointer != null) {
      final at = _autoAt;
      final view = _autoView;
      scheduleMicrotask(
        () => GestureBinding.instance.handlePointerEvent(
          PointerCancelEvent(pointer: pointer, position: at, viewId: view),
        ),
      );
    }
    _pulse.dispose();
    super.dispose();
  }

  void _gift() {
    setState(() => _points += 5);
    if (!fxReduceMotion(context)) _pulse.forward(from: 0);
    g1Announce(context, 'أضيفت 5 نقاط، الرصيد الآن $_points');
  }

  void _onPlay() {
    if (_autoPointer != null) return;
    final box = _button.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return;
    final center = _autoAt = box.localToGlobal(box.size.center(Offset.zero));
    final pointer = _autoPointer = _nextPointer++;
    final viewId = _autoView = View.of(context).viewId;
    GestureBinding.instance.handlePointerEvent(
      PointerDownEvent(pointer: pointer, position: center, viewId: viewId),
    );
    _autoUp = Timer(const Duration(milliseconds: 350), () {
      _autoUp = null;
      _autoPointer = null;
      GestureBinding.instance.handlePointerEvent(
        PointerUpEvent(pointer: pointer, position: center, viewId: viewId),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _onPlay,
      child: G1Frame(
        child: Column(
          children: [
            const SizedBox(height: 24),
            Text('رصيد النقاط التجريبي', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            AnimatedBuilder(
              animation: _pulse,
              builder: (context, child) => Transform.scale(
                scale: FxMotionSpecs.pulseScale.transform(_pulse.value),
                child: child,
              ),
              child: G1Ltr(
                '$_points',
                key: const Key('g1-03-balance'),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 32),
            FxSpringPress(
              key: _button,
              onPressed: _gift,
              semanticLabel: 'الهدية: أضف 5 نقاط',
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: theme.brightness == Brightness.dark
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 12,
                            offset: Offset(0, 6),
                          ),
                        ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.card_giftcard, color: scheme.onPrimary),
                    const SizedBox(width: 8),
                    Text(
                      'الهدية',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'كل نقرة مؤكدة تضيف 5 نقاط. اسحب إصبعك خارج الزر للإلغاء.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ── 04 Morphing Button ────────────────────────────────────────────────────

class MorphingButtonScene extends StatefulWidget {
  const MorphingButtonScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<MorphingButtonScene> createState() => _MorphingButtonSceneState();
}

class _MorphingButtonSceneState extends State<MorphingButtonScene> {
  /// Fake network latency — not a motion duration.
  static const Duration demoLatency = Duration(milliseconds: 1050);

  FxButtonState _state = FxButtonState.idle;
  bool _failNext = true;
  bool _saved = false;
  int _generation = 0;
  Timer? _request;
  Timer? _reset;

  @override
  void dispose() {
    _request?.cancel();
    _reset?.cancel();
    super.dispose();
  }

  void _save() {
    if (_state == FxButtonState.loading) return; // one request at a time
    _reset?.cancel();
    final generation = ++_generation;
    final fail = _failNext;
    setState(() => _state = FxButtonState.loading);
    g1Announce(context, 'جارٍ الحفظ');
    _request?.cancel();
    _request = Timer(demoLatency, () {
      if (!mounted || generation != _generation) return;
      setState(() {
        _state = fail ? FxButtonState.error : FxButtonState.success;
        if (fail) {
          _failNext = false; // the retry will succeed
        } else {
          _saved = true;
        }
      });
      g1Announce(context, fail ? 'تعذّر الحفظ' : 'حُفظ الكوبون');
      if (!fail) {
        _reset = Timer(const Duration(milliseconds: 1600), () {
          if (mounted) setState(() => _state = FxButtonState.idle);
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reduce = fxReduceMotion(context);
    return MotionPlayListener(
      play: widget.play,
      onPlay: () {
        if (_state == FxButtonState.idle || _state == FxButtonState.error) {
          _save();
        }
      },
      child: G1Frame(
        maxWidth: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            G1CardSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const G1Ltr('SAVE20'),
                  Text(
                    'خصم 20% — توفير 50 ر.س',
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FxProgressButton(
              key: const Key('g1-04-button'),
              state: _state,
              onPressed: _save,
              color: scheme.primary,
              successColor: const Color(0xFF2E7D32),
              errorColor: scheme.error,
              height: 50,
              duration: Duration(milliseconds: reduce ? 150 : 360),
              curve: FxCurves.glide,
              collapsedDiameter: 50,
              collapsedStates: reduce
                  ? const <FxButtonState>{}
                  : const {FxButtonState.loading},
              switchInCurve: reduce
                  ? FxCurves.smoothStep
                  : const Interval(200 / 360, 1, curve: FxCurves.smoothStep),
              switchOutCurve: reduce
                  ? FxCurves.smoothStep
                  : const Interval(
                      1 - 120 / 360,
                      1,
                      curve: FxCurves.smoothStep,
                    ),
              successPulse: true,
              errorShake: true,
              successChild: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check, color: Colors.white),
                  SizedBox(width: 6),
                  Text('تم الحفظ'),
                ],
              ),
              retryChild: const Text('إعادة المحاولة'),
              loadingLabel: 'جارٍ الحفظ',
              successLabel: 'حُفظ الكوبون',
              errorLabel: 'تعذّر الحفظ، إعادة المحاولة',
              child: Text(_saved ? 'حفظ مرة أخرى' : 'حفظ الكوبون'),
            ),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: AnimatedOpacity(
                opacity: _state == FxButtonState.error ? 1 : 0,
                duration: const Duration(milliseconds: 150),
                child: Text(
                  'تعذّر الحفظ',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              key: const Key('g1-04-fail'),
              value: _failNext,
              onChanged: (v) => setState(() => _failNext = v),
              title: const Text('محاكاة فشل الطلب التالي'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 05 Layout Animation ───────────────────────────────────────────────────

class LayoutMorphScene extends StatefulWidget {
  const LayoutMorphScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<LayoutMorphScene> createState() => _LayoutMorphSceneState();
}

class _LayoutMorphSceneState extends State<LayoutMorphScene> {
  static const List<G1Coupon> _coupons = [
    G1Coupon('SAVE20', 'خصم 20%', 50),
    G1Coupon('FLAT30', 'خصم ثابت', 30),
    G1Coupon('WEEKEND10', 'عطلة نهاية الأسبوع', 25),
    G1Coupon('NEW40', 'كوبون الترحيب', 40),
  ];

  bool _grid = false;

  void _set(bool grid) {
    if (grid == _grid) return;
    setState(() => _grid = grid);
    g1Announce(context, grid ? 'عرض الشبكة' : 'عرض القائمة');
  }

  Widget _card(BuildContext context, G1Coupon c) {
    final text = Theme.of(context).textTheme;
    return FxLayoutMorphItem(
      id: c.code,
      borderRadius: BorderRadius.circular(16),
      child: G1CardSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.local_offer_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 4),
            G1Ltr(c.code, style: text.titleSmall),
            Text(c.title, style: text.bodySmall),
            Text('توفير ${c.saving} ر.س', style: text.bodyMedium),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MotionPlayListener(
      play: widget.play,
      onPlay: () => _set(!_grid),
      child: G1Frame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<bool>(
              key: const Key('g1-05-toggle'),
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('قائمة'),
                  icon: Icon(Icons.view_list),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('شبكة'),
                  icon: Icon(Icons.grid_view),
                ),
              ],
              selected: {_grid},
              onSelectionChanged: (s) => _set(s.first),
            ),
            const SizedBox(height: 16),
            FxLayoutMorph(
              layoutKey: _grid,
              child: _grid
                  ? Column(
                      spacing: 12,
                      children: [
                        for (var r = 0; r < _coupons.length; r += 2)
                          Row(
                            spacing: 12,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _card(context, _coupons[r])),
                              Expanded(child: _card(context, _coupons[r + 1])),
                            ],
                          ),
                      ],
                    )
                  : Column(
                      spacing: 12,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [for (final c in _coupons) _card(context, c)],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
