import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g1/g1_common.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

// ── 06 Rolling Numbers ────────────────────────────────────────────────────

class RollingNumbersScene extends StatefulWidget {
  const RollingNumbersScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<RollingNumbersScene> createState() => _RollingNumbersSceneState();
}

class _RollingNumbersSceneState extends State<RollingNumbersScene> {
  static const List<(String, int)> _options = [
    ('خصم 20%', 200),
    ('خصم 25 ر.س', 225),
    ('خصم 35 ر.س', 215),
  ];

  static const Duration _roll = Duration(milliseconds: 465);
  static const Duration _stagger = Duration(milliseconds: 30);

  int _total = g1Basket;
  int? _selected;
  int _step = 0;
  Timer? _announce;

  @override
  void dispose() {
    _announce?.cancel();
    super.dispose();
  }

  void _choose(int index) {
    setState(() {
      _selected = index;
      _total = _options[index].$2;
    });
    // One announcement, once the last digit has settled; a newer choice
    // replaces a pending one.
    _announce?.cancel();
    _announce = Timer(_roll + _stagger * 3, () {
      if (!mounted) return;
      g1Announce(context, 'الإجمالي $_total ريال، وفّرت ${g1Basket - _total}');
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const tabular = [FontFeature.tabularFigures()];
    final big = (theme.textTheme.displaySmall ?? const TextStyle()).copyWith(
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
      fontFeatures: tabular,
    );
    final small = (theme.textTheme.titleMedium ?? const TextStyle()).copyWith(
      color: scheme.onTertiaryContainer,
      fontFeatures: tabular,
    );
    return MotionPlayListener(
      play: widget.play,
      onPlay: () => _choose(_step++ % _options.length),
      child: G1Frame(
        maxWidth: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            G1CardSurface(
              child: Column(
                children: [
                  Text('الإجمالي', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      FxOdometer(
                        key: const Key('g1-06-total'),
                        value: _total,
                        textStyle: big,
                        duration: _roll,
                        curve: FxCurves.glide,
                        digitStagger: _stagger,
                        directionFromTotal: true,
                        semanticsLabel: 'الإجمالي $_total ريال',
                      ),
                      Text('ر.س', style: theme.textTheme.titleLarge),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        Text('وفّرت', style: small),
                        FxOdometer(
                          key: const Key('g1-06-saving'),
                          value: g1Basket - _total,
                          textStyle: small,
                          duration: _roll,
                          curve: FxCurves.glide,
                          digitStagger: _stagger,
                          directionFromTotal: true,
                          semanticsLabel: 'وفّرت ${g1Basket - _total} ريال',
                        ),
                        Text('ر.س', style: small),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('اختر خصمًا', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _options.length; i++)
                  ChoiceChip(
                    key: ValueKey('g1-06-option-$i'),
                    selected: _selected == i,
                    onSelected: (_) => _choose(i),
                    label: Text('${_options[i].$1} ← ${_options[i].$2} ر.س'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── 07 Staggered Entrance ─────────────────────────────────────────────────

class StaggerScene extends StatefulWidget {
  const StaggerScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<StaggerScene> createState() => _StaggerSceneState();
}

class _StaggerSceneState extends State<StaggerScene> {
  int _replays = 0;

  void _replay() => setState(() => _replays++);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const offers = [
      ('عرض الإلكترونيات', 'خصم حتى 30%', Icons.devices),
      ('عرض البقالة', 'توفير 25 ر.س', Icons.local_grocery_store),
      ('عرض المطاعم', 'وجبة ثانية مجانًا', Icons.restaurant),
    ];
    return MotionPlayListener(
      play: widget.play,
      onPlay: _replay,
      child: G1Frame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children:
                  [
                        for (final (title, subtitle, icon) in offers)
                          Padding(
                            key: ValueKey(title),
                            padding: const EdgeInsets.only(bottom: 12),
                            child: G1CardSurface(
                              child: Row(
                                children: [
                                  Icon(icon),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(title, style: text.titleMedium),
                                        Text(subtitle, style: text.bodyMedium),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ]
                      .animateList()
                      .fade()
                      // Moves before the scale so the offsets stay exact pixels;
                      // X comes from the reading start (right in RTL).
                      .moveY(16)
                      .effect(const MoveEffect(beginX: -36, directional: true))
                      .scale(begin: 0.94)
                      .interval(const Duration(milliseconds: 145))
                      .duration(const Duration(milliseconds: 600))
                      .curve(FxCurves.glide)
                      .replay(_replays)
                      .build(),
            ),
            const SizedBox(height: 8),
            Center(
              child: FilledButton.icon(
                key: const Key('g1-07-replay'),
                onPressed: _replay,
                icon: const Icon(Icons.replay),
                label: const Text('أعد العرض'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 08 Animated State Switcher ────────────────────────────────────────────

enum _Load { loading, success, empty, error }

class StateSwitcherScene extends StatefulWidget {
  const StateSwitcherScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<StateSwitcherScene> createState() => _StateSwitcherSceneState();
}

class _StateSwitcherSceneState extends State<StateSwitcherScene> {
  /// Fake network latency for a retry — not a motion duration.
  static const Duration demoLatency = Duration(milliseconds: 950);

  _Load _state = _Load.success;
  int _generation = 0;
  Timer? _request;
  final FocusNode _retryFocus = FocusNode(debugLabel: 'retry');

  @override
  void dispose() {
    _request?.cancel();
    _retryFocus.dispose();
    super.dispose();
  }

  static String _label(_Load s) => switch (s) {
    _Load.loading => 'تحميل',
    _Load.success => 'نجاح',
    _Load.empty => 'فراغ',
    _Load.error => 'خطأ',
  };

  static String _announcement(_Load s) => switch (s) {
    _Load.loading => 'جارٍ التحميل',
    _Load.success => 'تم تحميل العروض',
    _Load.empty => 'لا توجد عروض',
    _Load.error => 'تعذّر التحميل، أعد المحاولة',
  };

  void _show(_Load s) {
    setState(() => _state = s);
    g1Announce(context, _announcement(s));
  }

  /// The user's latest choice always wins: it outdates any pending retry.
  void _choose(_Load s) {
    _generation++;
    _request?.cancel();
    final hadFocus = _retryFocus.hasFocus;
    _show(s);
    if (s == _Load.error && hadFocus) _focusRetry();
  }

  void _retry() {
    final generation = ++_generation;
    _show(_Load.loading);
    _request?.cancel();
    _request = Timer(demoLatency, () {
      if (!mounted || generation != _generation) return;
      _show(_Load.success);
    });
  }

  void _focusRetry() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _state == _Load.error) _retryFocus.requestFocus();
  });

  Widget _content(BuildContext context, _Load s, {bool live = true}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget label(String text) => Semantics(
      liveRegion: live,
      child: Text(text, textAlign: TextAlign.center),
    );
    switch (s) {
      case _Load.loading:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            label('جارٍ التحميل…'),
          ],
        );
      case _Load.success:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (code, text) in const [
              ('SAVE20', 'خصم 20%'),
              ('FLAT30', 'خصم 30 ر.س'),
              ('NEW40', 'خصم 40 ر.س'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: G1CardSurface(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Expanded(child: Text(text)),
                      G1Ltr(code, style: theme.textTheme.labelLarge),
                    ],
                  ),
                ),
              ),
          ],
        );
      case _Load.empty:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 40, color: scheme.outline),
            const SizedBox(height: 8),
            label('لا توجد عروض'),
          ],
        );
      case _Load.error:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off, size: 40, color: scheme.error),
            const SizedBox(height: 8),
            label('تعذّر التحميل'),
            const SizedBox(height: 8),
            FilledButton(
              key: live ? const Key('g1-08-retry') : null,
              focusNode: live ? _retryFocus : null,
              onPressed: live ? _retry : null,
              child: const Text('إعادة المحاولة'),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = fxReduceMotion(context);
    return MotionPlayListener(
      play: widget.play,
      onPlay: () => _choose(_Load.values[(_state.index + 1) % 4]),
      child: G1Frame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in _Load.values)
                  ChoiceChip(
                    key: ValueKey('g1-08-${s.name}'),
                    label: Text(_label(s)),
                    selected: _state == s,
                    onSelected: (_) => _choose(s),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            // The area is as tall as the tallest state, measured, so nothing
            // below it moves when the state changes.
            Stack(
              key: const Key('g1-08-area'),
              alignment: Alignment.center,
              children: [
                for (final s in _Load.values)
                  TickerMode(
                    enabled: false,
                    child: ExcludeFocus(
                      child: Visibility(
                        visible: false,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: _content(context, s, live: false),
                      ),
                    ),
                  ),
                FxSwitcher(
                  effect: FxSwitcherEffect.riseBlur,
                  duration: Duration(milliseconds: reduce ? 150 : 430),
                  reverseDuration: Duration(milliseconds: reduce ? 150 : 215),
                  curve: reduce ? FxCurves.smoothStep : FxCurves.glide,
                  switchOutCurve: FxCurves.smoothStep,
                  child: KeyedSubtree(
                    key: ValueKey(_state),
                    child: _content(context, _state),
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

// ── 09 Interactive Hero ───────────────────────────────────────────────────

class DragHeroScene extends StatefulWidget {
  const DragHeroScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<DragHeroScene> createState() => _DragHeroSceneState();
}

class _DragHeroSceneState extends State<DragHeroScene> {
  final GlobalKey _card = GlobalKey();
  final FocusNode _cardFocus = FocusNode(debugLabel: 'gift card');
  bool _open = false;
  bool _heroShown = false;

  @override
  void dispose() {
    _cardFocus.dispose();
    super.dispose();
  }

  void _setOpen(bool open) => setState(() {
    _open = open;
    if (open) _heroShown = true;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: () => _setOpen(!_open),
      child: Stack(
        children: [
          Positioned.fill(
            child: G1Frame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('بطاقاتك', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Opacity(
                    opacity: _heroShown ? 0 : 1,
                    child: Semantics(
                      button: true,
                      label: 'بطاقة هدية بقيمة 150 ريالًا',
                      child: InkWell(
                        key: _card,
                        focusNode: _cardFocus,
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _setOpen(true),
                        child: _GiftFace(scheme: scheme, theme: theme),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const G1CardSurface(child: Text('كوبون SAVE20 — خصم 20%')),
                  const SizedBox(height: 12),
                  const G1CardSurface(child: Text('كوبون FLAT30 — خصم 30 ر.س')),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: FxDragDismissHero(
              open: _open,
              originKey: _card,
              onDismissed: () => _setOpen(false),
              onAnimationEnd: (open) {
                if (open) return;
                setState(() => _heroShown = false);
                g1Announce(context, 'أُغلقت التفاصيل');
                _cardFocus.requestFocus();
              },
              child: Material(
                color: scheme.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _GiftFace(scheme: scheme, theme: theme, square: true),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'تفاصيل البطاقة',
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'رصيد قابل للاستخدام في كل الأقسام حتى نهاية '
                              'السنة. اسحب البطاقة لأسفل لإغلاقها، أو استخدم '
                              'زر الإغلاق.',
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              key: const Key('g1-09-close'),
                              onPressed: () => _setOpen(false),
                              icon: const Icon(Icons.close),
                              label: const Text('إغلاق'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GiftFace extends StatelessWidget {
  const _GiftFace({
    required this.scheme,
    required this.theme,
    this.square = false,
  });

  final ColorScheme scheme;
  final ThemeData theme;
  final bool square;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [scheme.primary, scheme.tertiary]),
        borderRadius: square ? null : BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(Icons.redeem, color: scheme.onPrimary, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'بطاقة هدية',
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onPrimary,
              ),
            ),
          ),
          G1Ltr(
            '150',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: scheme.onPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 4),
          Text('ر.س', style: TextStyle(color: scheme.onPrimary)),
        ],
      ),
    );
  }
}

// ── 10 Fluid Page Transition ──────────────────────────────────────────────

class FluidPageScene extends StatefulWidget {
  const FluidPageScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<FluidPageScene> createState() => _FluidPageSceneState();
}

class _FluidPageSceneState extends State<FluidPageScene> {
  final GlobalKey<NavigatorState> _nav = GlobalKey<NavigatorState>();
  final ValueNotifier<Set<String>> _saved = ValueNotifier<Set<String>>({});
  bool _walletOpen = false;

  @override
  void dispose() {
    _saved.dispose();
    super.dispose();
  }

  void _openWallet(BuildContext context) {
    if (_walletOpen) return;
    _walletOpen = true;
    g1Announce(context, 'المحفظة');
    Navigator.of(context)
        .push(
          FxPageRoute<void>.fluid(builder: (_) => _WalletPage(saved: _saved)),
        )
        .whenComplete(() {
          _walletOpen = false;
          if (mounted) g1Announce(this.context, 'العروض');
        });
  }

  void _back() => _nav.currentState?.maybePop();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: () {
        final nav = _nav.currentState;
        if (nav == null) return;
        if (_walletOpen) {
          nav.maybePop();
        } else {
          _openWallet(nav.context);
        }
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _back,
          const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): _back,
        },
        child: NavigatorPopHandler(
          onPopWithResult: (_) => _back(),
          child: ColoredBox(
            // Shows behind the receding page.
            color: scheme.surfaceContainerHighest,
            child: Navigator(
              key: _nav,
              onGenerateRoute: (settings) => PageRouteBuilder<void>(
                settings: settings,
                pageBuilder: (context, _, _) => _OffersPage(
                  saved: _saved,
                  onOpenWallet: () => _openWallet(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OffersPage extends StatelessWidget {
  const _OffersPage({required this.saved, required this.onOpenWallet});

  final ValueNotifier<Set<String>> saved;
  final VoidCallback onOpenWallet;

  static const List<G1Coupon> coupons = [
    G1Coupon('SAVE20', 'خصم 20%', 50),
    G1Coupon('FLAT30', 'خصم ثابت', 30),
    G1Coupon('WEEKEND10', 'عطلة نهاية الأسبوع', 25),
    G1Coupon('NEW40', 'كوبون الترحيب', 40),
    G1Coupon('FRIDAY45', 'عرض الجمعة', 45),
    G1Coupon('SNACK15', 'خصم الوجبات', 15),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: ValueListenableBuilder<Set<String>>(
        valueListenable: saved,
        builder: (context, set, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Semantics(
                    header: true,
                    child: Text('العروض', style: theme.textTheme.titleLarge),
                  ),
                  FilledButton.tonalIcon(
                    key: const Key('g1-10-wallet'),
                    onPressed: onOpenWallet,
                    icon: const Icon(Icons.account_balance_wallet_outlined),
                    label: Text('المحفظة (${set.length})'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                key: const Key('g1-10-offers-list'),
                padding: const EdgeInsets.all(16),
                itemCount: coupons.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final c = coupons[i];
                  final isSaved = set.contains(c.code);
                  return G1CardSurface(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              G1Ltr(c.code, style: theme.textTheme.titleSmall),
                              Text('${c.title} — توفير ${c.saving} ر.س'),
                            ],
                          ),
                        ),
                        TextButton(
                          key: ValueKey('g1-10-save-${c.code}'),
                          onPressed: isSaved
                              ? null
                              : () {
                                  saved.value = {...set, c.code};
                                  g1Announce(context, 'حُفظ ${c.code}');
                                },
                          child: Text(isSaved ? 'محفوظ' : 'حفظ'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletPage extends StatelessWidget {
  const _WalletPage({required this.saved});

  final ValueNotifier<Set<String>> saved;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
            child: Row(
              children: [
                IconButton(
                  key: const Key('g1-10-back'),
                  tooltip: 'رجوع',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back),
                ),
                Expanded(
                  child: Focus(
                    autofocus: true,
                    child: Semantics(
                      header: true,
                      child: Text('المحفظة', style: theme.textTheme.titleLarge),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ValueListenableBuilder<Set<String>>(
              valueListenable: saved,
              builder: (context, set, _) => set.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'لا توجد كوبونات محفوظة بعد',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final code in set)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: G1CardSurface(
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.confirmation_number_outlined,
                                  ),
                                  const SizedBox(width: 12),
                                  G1Ltr(
                                    code,
                                    key: ValueKey('g1-10-wallet-$code'),
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
