import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g2/g2_common.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

// ── 16 Badge Pop ───────────────────────────────────────────────────────────

/// The badge pop keyframes: 0.35 → 1.38 (40%) → 0.89 (70%) → 1.
final Animatable<double> _badgePop = TweenSequence<double>([
  TweenSequenceItem(tween: Tween(begin: 0.35, end: 1.38), weight: 40),
  TweenSequenceItem(tween: Tween(begin: 1.38, end: 0.89), weight: 30),
  TweenSequenceItem(tween: Tween(begin: 0.89, end: 1.0), weight: 30),
]);

class BadgePopScene extends StatefulWidget {
  const BadgePopScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<BadgePopScene> createState() => _BadgePopSceneState();
}

class _BadgePopSceneState extends State<BadgePopScene> {
  int _unread = 2;
  int _arrivals = 0;
  String _announced = '';

  void _arrive() => setState(() {
    _unread++;
    _arrivals++;
    _announced = 'إشعار جديد، لديك $_unread إشعارات';
  });

  void _readAll() => setState(() {
    _unread = 0;
    _announced = 'قُرئت كل الإشعارات';
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _arrive,
      child: G2Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: _unread == 0
                  ? 'الإشعارات'
                  : 'الإشعارات، $_unread غير مقروءة',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FxBellSwing(
                  trigger: _arrivals,
                  child: FxBadge(
                    count: _unread,
                    color: scheme.error,
                    textColor: scheme.onError,
                    popScale: _badgePop,
                    popDuration: const Duration(milliseconds: 435),
                    directionalAlignment: AlignmentDirectional.topEnd,
                    hideDuration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.notifications,
                      size: 56,
                      color: scheme.primary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _arrive,
                  icon: const Icon(Icons.add_alert),
                  label: const Text('إشعار جديد'),
                ),
                OutlinedButton.icon(
                  onPressed: _unread == 0 ? null : _readAll,
                  icon: const Icon(Icons.done_all),
                  label: const Text('قراءة الكل'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            G2Status(_announced),
          ],
        ),
      ),
    );
  }
}

// ── 17 Add To Cart ─────────────────────────────────────────────────────────

class AddToCartScene extends StatelessWidget {
  const AddToCartScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  Widget build(BuildContext context) =>
      // The defaults are the guide's values: a 69px arc over 720ms, turning
      // 26° counter-clockwise down to 0.2, arriving at 600ms.
      FxFlyToTarget(child: _AddToCartBody(play: play));
}

class _AddToCartBody extends StatefulWidget {
  const _AddToCartBody({required this.play});

  final ValueListenable<int> play;

  @override
  State<_AddToCartBody> createState() => _AddToCartBodyState();
}

class _AddToCartBodyState extends State<_AddToCartBody> {
  final GlobalKey _product = GlobalKey();
  final GlobalKey _cartIcon = GlobalKey();

  /// Items accepted into the cart (the data).
  int _cart = 0;

  /// What the badge shows: catches up as each copy lands.
  int _shown = 0;
  int _landings = 0;
  String _announced = '';
  bool _toast = false;
  Timer? _toastTimer;

  void _add() {
    // Counted once, as soon as it is accepted.
    setState(() {
      _cart++;
      _announced = 'أُضيفت القهوة إلى السلّة، $_cart في السلّة';
    });
    if (fxReduceMotion(context)) _showToast();
    FxFlyToTarget.of(context).fly(
      from: _product,
      to: _cartIcon,
      child: const Icon(Icons.coffee, size: 40, color: Colors.brown),
      onArrive: () {
        if (!mounted) return;
        setState(() {
          _shown = math.min(_shown + 1, _cart);
          _landings++;
        });
      },
    );
  }

  void _showToast() {
    _toastTimer?.cancel();
    setState(() => _toast = true);
    _toastTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _toast = false);
    });
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _add,
      child: G2Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('المتجر', style: text.titleMedium)),
                Semantics(
                  label: 'السلّة، $_cart',
                  excludeSemantics: true,
                  child: G2Pulse(
                    trigger: _landings,
                    child: FxBadge(
                      count: _shown,
                      showZero: true,
                      color: scheme.primary,
                      textColor: scheme.onPrimary,
                      directionalAlignment: AlignmentDirectional.topEnd,
                      child: Icon(
                        Icons.shopping_cart_outlined,
                        key: _cartIcon,
                        size: 32,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.coffee,
                      key: _product,
                      size: 40,
                      color: Colors.brown,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('قهوة مختصة', style: text.titleMedium),
                          const Text('50 ر.س'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(onPressed: _add, child: const Text('أضف')),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AnimatedOpacity(
              opacity: _toast ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: const Text(
                'أُضيف إلى السلّة',
                textAlign: TextAlign.center,
              ),
            ),
            G2Status(_announced),
          ],
        ),
      ),
    );
  }
}

// ── 18 Ripple Pulse ────────────────────────────────────────────────────────

class RipplePulseScene extends StatefulWidget {
  const RipplePulseScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<RipplePulseScene> createState() => _RipplePulseSceneState();
}

class _RipplePulseSceneState extends State<RipplePulseScene> {
  bool _selected = false;
  int _selections = 0;

  void _select() => setState(() {
    _selected = true;
    _selections++;
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _select,
      child: G2Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 200,
                child: CustomPaint(
                  painter: _MapPainter(
                    land: scheme.surfaceContainerHighest,
                    road: scheme.outlineVariant,
                  ),
                  child: Center(
                    child: FxRippleBurst(
                      trigger: _selections,
                      color: scheme.primary,
                      child: G2Pulse(
                        trigger: _selections,
                        child: IconButton(
                          tooltip: 'فرع الملقا',
                          onPressed: _select,
                          isSelected: _selected,
                          icon: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 150),
                            child: Icon(
                              Icons.location_on,
                              key: ValueKey(_selected),
                              size: 40,
                              color: _selected
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.store_outlined),
                title: const Text('فرع الملقا'),
                subtitle: const Text('طريق الملك فهد'),
                selected: _selected,
                onTap: _select,
              ),
            ),
            const SizedBox(height: 8),
            if (_selected)
              G2Rise(
                trigger: _selections,
                child: Semantics(
                  liveRegion: true,
                  label: 'تم تحديد فرع الملقا',
                  excludeSemantics: true,
                  child: const Text(
                    'تم تحديد الفرع',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({required this.land, required this.road});

  final Color land;
  final Color road;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = land);
    final paint = Paint()
      ..color = road
      ..strokeWidth = 6;
    canvas
      ..drawLine(
        Offset(0, size.height * 0.3),
        Offset(size.width, size.height * 0.45),
        paint,
      )
      ..drawLine(
        Offset(size.width * 0.3, 0),
        Offset(size.width * 0.2, size.height),
        paint,
      )
      ..drawLine(
        Offset(size.width * 0.75, 0),
        Offset(size.width * 0.85, size.height),
        paint,
      );
  }

  @override
  bool shouldRepaint(_MapPainter oldDelegate) =>
      oldDelegate.land != land || oldDelegate.road != road;
}

// ── 19 Swipe Reveal ────────────────────────────────────────────────────────

class _Coupon {
  _Coupon(this.code, this.title)
    : controller = FxSwipeRevealController(),
      options = FocusNode(debugLabel: 'options $code'),
      delete = FocusNode(debugLabel: 'delete $code');

  final String code;
  final String title;
  final FxSwipeRevealController controller;

  /// The row's «⋮» button, which gets focus back when the row closes.
  final FocusNode options;
  final FocusNode delete;

  void dispose() {
    controller.dispose();
    options.dispose();
    delete.dispose();
  }
}

class SwipeRevealScene extends StatefulWidget {
  const SwipeRevealScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<SwipeRevealScene> createState() => _SwipeRevealSceneState();
}

class _SwipeRevealSceneState extends State<SwipeRevealScene> {
  /// How long «تراجع» stays available before the delete is final.
  static const Duration _undoWindow = Duration(milliseconds: 5000);

  final List<_Coupon> _coupons = [
    _Coupon('SAVE20', 'خصم 20% على القهوة'),
    _Coupon('FREE50', 'توصيل مجاني فوق 50 ر.س'),
    _Coupon('GIFT25', 'قسيمة هدية 25 ر.س'),
    _Coupon('NEW10', 'خصم 10 ر.س للطلب الأول'),
    _Coupon('WEEK15', 'خصم 15% نهاية الأسبوع'),
    _Coupon('VIP30', 'خصم 30% لأعضاء VIP'),
  ];

  /// The coupon waiting for its undo window to close, and where it was.
  (_Coupon, int)? _pending;
  int _undoShows = 0;
  Timer? _undoTimer;
  String _announced = '';

  void _onOpenChanged(_Coupon coupon, bool open) {
    if (open) {
      // One open row at a time.
      for (final c in _coupons) {
        if (c != coupon) c.controller.close();
      }
    } else if (coupon.delete.hasFocus) {
      // Closing hides the delete button: hand focus back to «⋮».
      coupon.options.requestFocus();
    }
  }

  void _closeAll() {
    for (final c in _coupons) {
      c.controller.close();
    }
  }

  void _delete(_Coupon coupon) {
    final index = _coupons.indexOf(coupon);
    if (index < 0) return;
    _commitPending();
    coupon.controller.close();
    setState(() {
      _coupons.removeAt(index);
      _pending = (coupon, index);
      _undoShows++;
      _announced = 'حُذف ${coupon.code}، تراجع متاح';
    });
    _undoTimer?.cancel();
    _undoTimer = Timer(_undoWindow, () {
      if (mounted) setState(_commitPending);
    });
  }

  /// Makes the pending delete final.
  void _commitPending() {
    _undoTimer?.cancel();
    final pending = _pending;
    if (pending == null) return;
    _pending = null;
    pending.$1.dispose();
  }

  void _undo() {
    final pending = _pending;
    if (pending == null) return;
    _undoTimer?.cancel();
    setState(() {
      _pending = null;
      _coupons.insert(math.min(pending.$2, _coupons.length), pending.$1);
      _announced = 'أُعيد ${pending.$1.code}';
    });
  }

  void _play() {
    if (_coupons.isEmpty) return;
    // Auto-play only reveals the action; it never deletes.
    _coupons.first.controller.toggle();
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    // Leaving the screen makes a pending delete final.
    _commitPending();
    for (final c in _coupons) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pending = _pending;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: Column(
        children: [
          Expanded(
            child: NotificationListener<ScrollStartNotification>(
              onNotification: (_) {
                _closeAll();
                return false;
              },
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  for (final c in _coupons)
                    G2Rise(
                      key: ObjectKey(c),
                      child: Semantics(
                        customSemanticsActions: {
                          const CustomSemanticsAction(label: 'حذف'): () =>
                              _delete(c),
                        },
                        child: FxSwipeReveal(
                          controller: c.controller,
                          onOpenChanged: (open) => _onOpenChanged(c, open),
                          actions: Material(
                            color: scheme.errorContainer,
                            child: InkWell(
                              focusNode: c.delete,
                              onTap: () => _delete(c),
                              child: Semantics(
                                button: true,
                                label: 'حذف ${c.code}',
                                excludeSemantics: true,
                                child: Center(
                                  child: Icon(
                                    Icons.delete_outline,
                                    color: scheme.onErrorContainer,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          child: Material(
                            color: scheme.surface,
                            child: ListTile(
                              title: Text(c.title),
                              subtitle: Text(
                                c.code,
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.start,
                              ),
                              trailing: IconButton(
                                focusNode: c.options,
                                tooltip: 'خيارات ${c.code}',
                                onPressed: c.controller.toggle,
                                icon: const Icon(Icons.more_vert),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (pending != null)
            G2Rise(
              trigger: _undoShows,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Material(
                  color: scheme.inverseSurface,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'حُذف ${pending.$1.code}',
                            style: TextStyle(color: scheme.onInverseSurface),
                          ),
                        ),
                        TextButton(
                          onPressed: _undo,
                          child: Text(
                            'تراجع',
                            style: TextStyle(color: scheme.inversePrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Semantics(
            liveRegion: true,
            label: _announced,
            child: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

// ── 20 Magnetic Hover ──────────────────────────────────────────────────────

class MagneticHoverScene extends StatefulWidget {
  const MagneticHoverScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<MagneticHoverScene> createState() => _MagneticHoverSceneState();
}

class _MagneticHoverSceneState extends State<MagneticHoverScene> {
  bool _saved = false;

  void _toggle() => setState(() => _saved = !_saved);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _toggle,
      child: G2Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'قرّب المؤشر أو إصبعك من الزر داخل الإطار.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                // 60px of attraction room on each side, less if narrow.
                final side = ((constraints.maxWidth - 200) / 2).clamp(
                  0.0,
                  60.0,
                );
                return DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: FxMagneticButton(
                    onTap: _toggle,
                    scaleOnHover: 1,
                    ratio: const Offset(0.42, 0.44),
                    maxOffset: const Size(62, 52),
                    attractionPadding: EdgeInsets.symmetric(
                      horizontal: side,
                      vertical: 60,
                    ),
                    followDuration: const Duration(milliseconds: 160),
                    followCurve: FxCurves.glide,
                    returnDuration: const Duration(milliseconds: 520),
                    returnCurve: FxCurves.springBack,
                    followTouch: true,
                    child: Semantics(
                      label: _saved ? 'محفوظ' : 'احفظ العرض',
                      liveRegion: true,
                      excludeSemantics: true,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _saved ? scheme.secondary : scheme.primary,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: scheme.shadow.withValues(alpha: 0.25),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 16,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _saved ? Icons.bookmark : Icons.bookmark_border,
                                color: _saved
                                    ? scheme.onSecondary
                                    : scheme.onPrimary,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _saved ? 'محفوظ' : 'احفظ العرض',
                                  style: TextStyle(
                                    color: _saved
                                        ? scheme.onSecondary
                                        : scheme.onPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Scenes 16–20, for `group2Scenes`.
final List<MotionScene> group2ScenesB = <MotionScene>[
  MotionScene(
    number: 16,
    titleAr: 'قفزة عدّاد الإشعارات',
    titleEn: 'Badge Pop',
    hint:
        'اضغط «إشعار جديد» ليتأرجح الجرس وتقفز الشارة، و«قراءة الكل» لإخفائها.',
    builder: (context, play) => BadgePopScene(play: play),
  ),
  MotionScene(
    number: 17,
    titleAr: 'الإضافة إلى السلّة',
    titleEn: 'Add To Cart',
    hint: 'اضغط «أضف» لتطير نسخة من القهوة إلى السلّة.',
    builder: (context, play) => AddToCartScene(play: play),
  ),
  MotionScene(
    number: 18,
    titleAr: 'موجات تنبيه',
    titleEn: 'Ripple Pulse',
    hint: 'اضغط الدبوس أو اسم الفرع لتحديده.',
    builder: (context, play) => RipplePulseScene(play: play),
  ),
  MotionScene(
    number: 19,
    titleAr: 'السحب لإظهار الإجراءات',
    titleEn: 'Swipe Reveal',
    hint: 'اسحب كوبونًا أفقيًا أو اضغط ⋮ لإظهار زر الحذف.',
    builder: (context, play) => SwipeRevealScene(play: play),
  ),
  MotionScene(
    number: 20,
    titleAr: 'الانجذاب للمؤشّر',
    titleEn: 'Magnetic Hover',
    hint: 'حرّك المؤشر قرب «احفظ العرض»، واضغطه لحفظ العرض.',
    builder: (context, play) => MagneticHoverScene(play: play),
  ),
];
