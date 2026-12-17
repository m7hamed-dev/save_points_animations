import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g4/g4_common.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

// ── 31 Sticker Peel ────────────────────────────────────────────────────────

class StickerPeelScene extends StatefulWidget {
  const StickerPeelScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<StickerPeelScene> createState() => _StickerPeelSceneState();
}

class _StickerPeelSceneState extends State<StickerPeelScene> {
  final FxStickerPeelController _peel = FxStickerPeelController();
  bool _revealed = false;

  void _play() => _peel.isRevealed ? _peel.cover() : _peel.reveal();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G4Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('اسحب الطرف المطوي', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: FxStickerPeel(
                controller: _peel,
                backColor: dark
                    ? const Color(0xFF3A3630)
                    : const Color(0xFFF4F1EA),
                revealLabel: 'اكشف الخصم',
                coverLabel: 'أعد الغطاء',
                onRevealed: () => setState(() => _revealed = true),
                onCovered: () => setState(() => _revealed = false),
                cover: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: dark
                          ? const [Color(0xFF7A5C12), Color(0xFF4E3A0B)]
                          : const [Color(0xFFF6C744), Color(0xFFE09A1B)],
                    ),
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'خصم المفاجأة',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                child: ColoredBox(
                  color: scheme.primaryContainer,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 180),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'خصم 30%',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          G4Ltr(
                            'PICK30',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: scheme.onPrimaryContainer,
                              letterSpacing: 3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            G4Status(
              _revealed
                  ? 'كُشف الخصم: PICK30، 30%'
                  : 'اسحب من أعلى اليمين أو اضغط Enter',
            ),
          ],
        ),
      ),
    );
  }
}

// ── 32 Slide to Confirm ────────────────────────────────────────────────────

class SlideToConfirmScene extends StatefulWidget {
  const SlideToConfirmScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<SlideToConfirmScene> createState() => _SlideToConfirmSceneState();
}

class _SlideToConfirmSceneState extends State<SlideToConfirmScene> {
  final FxSlideToConfirmController _slider = FxSlideToConfirmController();
  bool _confirmed = false;

  // Demo only: confirming here never places a real order.
  void _onConfirmed() => setState(() => _confirmed = true);

  void _reset() {
    _slider.reset();
    setState(() => _confirmed = false);
  }

  // Auto-play shows the hint nudge; it never confirms.
  void _play() => _confirmed ? _reset() : _slider.hint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget row(String label, String value, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            value,
            style: bold ? const TextStyle(fontWeight: FontWeight.w800) : null,
          ),
        ],
      ),
    );
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G4Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    row('المجموع', '250 ريالًا'),
                    row('الخصم', '−50 ريالًا'),
                    const Divider(),
                    row('الإجمالي', '200 ريال', bold: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FxSlideToConfirm(
              controller: _slider,
              label: Text(_confirmed ? 'تم التأكيد' : 'اسحب للتأكيد'),
              onConfirmed: _onConfirmed,
              trackColor: scheme.primary,
              thumbColor: scheme.onPrimary,
              textColor: scheme.onPrimary,
              fillColor: scheme.onPrimary.withValues(alpha: 0.18),
              threshold: 0.84,
              completeDuration: const Duration(milliseconds: 320),
              returnDuration: const Duration(milliseconds: 410),
              completeCurve: FxCurves.glide,
              returnCurve: FxCurves.springBack,
              hintOnTap: true,
              confirmActionLabel: 'تأكيد الطلب',
            ),
            const SizedBox(height: 12),
            G4Status(
              _confirmed
                  ? 'تم تأكيد الطلب بقيمة 200 ريال (مثال)'
                  : 'اسحب المقبض حتى النهاية',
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

// ── 33 Swipeable Card Stack ────────────────────────────────────────────────

class CardStackScene extends StatefulWidget {
  const CardStackScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<CardStackScene> createState() => _CardStackSceneState();
}

class _CardStackSceneState extends State<CardStackScene> {
  static const _offers = <(String, String, Color)>[
    ('خصم 20% على المطاعم', 'SAVE20', Color(0xFF6A11CB)),
    ('توصيل مجاني فوق 100 ريال', 'FREESHIP', Color(0xFF00897B)),
    ('اشترِ 1 واحصل على 1', 'BOGO', Color(0xFFD84315)),
  ];

  final FxSwipeCardsController _deck = FxSwipeCardsController();
  int _index = 0;
  bool _nextRight = true;

  void _throw(bool toRight) => _deck.swipe(toRight: toRight);

  void _play() {
    _throw(_nextRight);
    _nextRight = !_nextRight;
  }

  Widget _card(BuildContext context, (String, String, Color) offer) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: offer.$3,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12)],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              offer.$1,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: G4Ltr(
                offer.$2,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  letterSpacing: 3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G4Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Room above for the lifted back cards.
            const SizedBox(height: 36),
            SizedBox(
              height: 210,
              child: FxSwipeCards(
                controller: _deck,
                onSwiped: (i, _) =>
                    setState(() => _index = (i + 1) % _offers.length),
                threshold: 0.24,
                flingVelocity: 550,
                flingMinDistance: 25,
                maxRotation: 22 * math.pi / 180,
                loop: true,
                visibleCards: 3,
                stackLift: 16,
                stackScaleStep: 0.057,
                stackTilt: 4 * math.pi / 180,
                throwDuration: const Duration(milliseconds: 365),
                returnDuration: const Duration(milliseconds: 390),
                promoteDuration: const Duration(milliseconds: 460),
                throwCurve: FxCurves.glide,
                returnCurve: FxCurves.springBack,
                cards: [for (final o in _offers) _card(context, o)],
              ),
            ),
            const SizedBox(height: 16),
            G4Status(
              'العرض ${_index + 1} من ${_offers.length}: '
              '${_offers[_index].$1}',
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _throw(false),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('السابق'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _throw(true),
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('التالي'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── 34 Snapping Bottom Sheet ───────────────────────────────────────────────

class SnapSheetScene extends StatefulWidget {
  const SnapSheetScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<SnapSheetScene> createState() => _SnapSheetSceneState();
}

class _SnapSheetSceneState extends State<SnapSheetScene> {
  static const _labels = ['مطوية', 'جزئية', 'موسّعة'];

  final FxSnapSheetController _sheet = FxSnapSheetController();
  int _snap = 0;
  int _used = 0;

  void _play() => _sheet.snapTo((_sheet.index + 1) % _labels.length);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final page = ColoredBox(
      color: scheme.surfaceContainerLow,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('المحفظة', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text('الرصيد: 1,250 نقطة', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => setState(() => _used++),
            child: Text(_used == 0 ? 'استخدم كوبونًا' : 'استُخدم ($_used)'),
          ),
          const SizedBox(height: 8),
          for (final c in const ['SAVE20', 'FREESHIP', 'OUD25'])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.local_offer_outlined),
              title: G4Ltr(c),
            ),
        ],
      ),
    );
    final details = SingleChildScrollView(
      // The sheet's own drag moves it; its content does not scroll.
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'تفاصيل المحفظة',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'إغلاق',
                onPressed: () => _sheet.snapTo(0),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.savings_outlined),
            title: Text('وفّرت هذا الشهر 120 ريالًا'),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.schedule),
            title: Text('كوبونان ينتهيان هذا الأسبوع'),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.card_giftcard),
            title: Text('هدية 100 نقطة بانتظارك'),
          ),
        ],
      ),
    );
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G4FillFrame(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: G4Status('التفاصيل: ${_labels[_snap]}'),
            ),
            Expanded(
              child: ClipRect(
                child: FxSnapSheet(
                  controller: _sheet,
                  onSnapChanged: (i) => setState(() => _snap = i),
                  handleLabel: 'التفاصيل',
                  snapLabels: _labels,
                  color: scheme.surfaceContainerHigh,
                  handleColor: scheme.outlineVariant,
                  scrimOpacity: dark ? 0.45 : 0.32,
                  body: page,
                  child: details,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 35 Scratch to Reveal ───────────────────────────────────────────────────

class ScratchRevealScene extends StatefulWidget {
  const ScratchRevealScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<ScratchRevealScene> createState() => _ScratchRevealSceneState();
}

class _ScratchRevealSceneState extends State<ScratchRevealScene> {
  final FxScratchCardController _card = FxScratchCardController();
  bool _revealed = false;

  void _reveal() => _card.reveal();

  void _reset() {
    _card.reset();
    setState(() => _revealed = false);
  }

  void _play() => _revealed ? _reset() : _reveal();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G4Frame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('اخدش الطبقة الفضية', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 170,
                child: FxScratchCard(
                  controller: _card,
                  coverColor: dark
                      ? const Color(0xFF8E8E93)
                      : const Color(0xFFC0C0C8),
                  revealThreshold: 0.46,
                  semanticsLabel: 'بطاقة خدش، استخدم زر كشف',
                  onRevealed: () => setState(() => _revealed = true),
                  child: ColoredBox(
                    color: scheme.tertiaryContainer,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          G4Ltr(
                            'OUD25',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: scheme.onTertiaryContainer,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3,
                            ),
                          ),
                          Text(
                            'خصم 25%',
                            style: TextStyle(color: scheme.onTertiaryContainer),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            G4Status(
              _revealed ? 'كُشف: OUD25، خصم 25%' : 'اخدش حتى يظهر الرمز',
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _revealed ? null : _reveal,
                  icon: const Icon(Icons.auto_fix_high),
                  label: const Text('كشف'),
                ),
                OutlinedButton.icon(
                  onPressed: _reset,
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('إعادة'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
