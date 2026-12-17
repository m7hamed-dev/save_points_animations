<div dir="rtl">

# فهرس تنفيذ دليل الحركة (01–50)

يربط هذا الفهرس كل بطاقة في [`motion_guide_ar.md`](motion_guide_ar.md) بالمكوّن الذي ينفّذها في `lib/`، وبمشهدها في معرض المثال، وبملف اختبارها.

- **المعرض:** شغّل تطبيق `example/`، ثم اضغط أيقونة «Motion gallery (50)» في شريط التطبيق. لكل مشهد زر «شغّل الحركة» وزر إعادة ضبط. وفي الأعلى مفاتيح لـ RTL/LTR، والوضع الداكن، وتقليل الحركة، والنص الكبير.
- **اختبارات المكتبة:** في `test/motion/`، وكل اسم اختبار يبدأ برقم البطاقة.
- **اختبارات المشاهد:** في `example/test/motion_gN_test.dart`. تشغّل كل مشهد بعروض 320 و390 و736، في الاتجاهين RTL وLTR، وبالنص المكبَّر 1.3×، ومع تقليل الحركة.
- **«جديد»** يعني مكوّنًا عامًا جديدًا. **«موسَّع»** يعني معاملات اختيارية أُضيفت إلى مكوّن موجود، وتُبقي قيمها الافتراضية سلوكه السابق كما هو.

## المجموعة الأولى — حركة الواجهة

| # | البطاقة | المكوّن | النوع | المشهد | الاختبار |
|---|---|---|---|---|---|
| 01 | القائمة المتحركة | `FxSmartList<T>` | جديد | `g1/scene_01_05.dart` | `g1_01_smart_list_test.dart` |
| 02 | من البطاقة إلى التفاصيل | `FxSharedMorph` | جديد | `g1/scene_01_05.dart` | `g1_02_shared_morph_test.dart` |
| 03 | الضغط المرن | `FxSpringPress`، `FxPressKeyframe` | جديد | `g1/scene_01_05.dart` | `g1_03_spring_press_test.dart` |
| 04 | زر يتغيّر مع الطلب | `FxProgressButton` (`collapsedDiameter`، `retryChild`، `errorShake`، `successPulse`…) | موسَّع | `g1/scene_01_05.dart` | `g1_04_morphing_button_test.dart` |
| 05 | تغيّر تخطيط البطاقات | `FxLayoutMorph`، `FxLayoutMorphItem` | جديد | `g1/scene_01_05.dart` | `g1_05_layout_morph_test.dart` |
| 06 | تدحرج الأرقام | `FxOdometer` (`digitStagger`، `directionFromTotal`) | موسَّع | `g1/scene_06_10.dart` | `g1_06_rolling_numbers_test.dart` |
| 07 | الظهور المتتابع | `animateList()` + `FxListBuilder.replay()` | موسَّع | `g1/scene_06_10.dart` | `g1_07_staggered_entrance_test.dart` |
| 08 | الانتقال بين الحالات | `FxSwitcher` (`FxSwitcherEffect.riseBlur`) | موسَّع | `g1/scene_06_10.dart` | `g1_08_state_switcher_test.dart` |
| 09 | بطاقة تتبع السحب | `FxDragDismissHero` | جديد | `g1/scene_06_10.dart` | `g1_09_drag_dismiss_hero_test.dart` |
| 10 | الانتقال بين الصفحات | `FxPageRoute.fluid`، `FxPageTransition.fluid` | موسَّع | `g1/scene_06_10.dart` | `g1_10_fluid_page_test.dart` |

## المجموعة الثانية — تفاعلات صغيرة

| # | البطاقة | المكوّن | النوع | المشهد | الاختبار |
|---|---|---|---|---|---|
| 11 | نبضة المفضّلة | `FxHeartButton` (`burstCount`، `burstDistances`، `popScale`…) | موسَّع | `g2/scene_11_15.dart` | `g2_11_heart_burst_test.dart` |
| 12 | رسم علامة النجاح | `FxAnimatedCheck` (`delay`، `trigger`، `showCircle`) | موسَّع | `g2/scene_11_15.dart` | `g2_12_success_draw_test.dart` |
| 13 | اهتزاز عند الخطأ | `FxErrorShake` | جديد | `g2/scene_11_15.dart` | `g2_13_error_shake_test.dart` |
| 14 | تحوّل الأيقونة | `FxMorphIcon` (`middleBarDuration`، `staggeredCross`) | موسَّع | `g2/scene_11_15.dart` | `g2_14_icon_morph_test.dart` |
| 15 | مفتاح مرن | `FxAnimatedToggle` (`thumbStretch`…) | موسَّع | `g2/scene_11_15.dart` | `g2_15_elastic_toggle_test.dart` |
| 16 | قفزة عدّاد الإشعارات | `FxBadge` (`popScale`، `hideDuration`) + `FxBellSwing` | موسَّع + جديد | `g2/scene_16_20.dart` | `g2_16_badge_pop_test.dart` |
| 17 | الإضافة إلى السلّة | `FxFlyToTarget` | جديد | `g2/scene_16_20.dart` | `g2_17_add_to_cart_test.dart` |
| 18 | موجات تنبيه | `FxRippleBurst` | جديد | `g2/scene_16_20.dart` | `g2_18_ripple_pulse_test.dart` |
| 19 | السحب لإظهار الإجراءات | `FxSwipeReveal`، `FxSwipeRevealController` | جديد | `g2/scene_16_20.dart` | `g2_19_swipe_reveal_test.dart` |
| 20 | الانجذاب للمؤشّر | `FxMagneticButton` (`ratio`، `maxOffset`، `followTouch`…) | موسَّع | `g2/scene_16_20.dart` | `g2_20_magnetic_hover_test.dart` |

## المجموعة الثالثة — مؤثرات بصرية

| # | البطاقة | المكوّن | النوع | المشهد | الاختبار |
|---|---|---|---|---|---|
| 21 | الظهور من الضبابية | سلسلة `.animate(target:).blur().fade().scale()` | موجود | `g3/scene_21_25.dart` | `g3_21_blur_reveal_test.dart` |
| 22 | تمرير متعدد الطبقات | `FxScrollParallaxHeader`، `FxScrollLayer` | جديد | `g3/scene_21_25.dart` | `g3_22_parallax_header_test.dart` |
| 23 | إمالة ثلاثية الأبعاد | `FxTiltGlareCard` (`maxTiltXDegrees`، `maxTiltYDegrees`، `followTouch`) | موسَّع | `g3/scene_21_25.dart` | `g3_23_tilt_test.dart` |
| 24 | تحوّل سائل | `FxLiquidMorph` | جديد | `g3/scene_21_25.dart` | `g3_24_liquid_morph_test.dart` |
| 25 | من التحميل إلى المحتوى | `FxSkeletonSwitcher` (+ `shimmerDuration` و`directional` في `FxSkeleton`) | جديد + موسَّع | `g3/scene_21_25.dart` | `g3_25_skeleton_switcher_test.dart` |
| 26 | ظهور النص كلمة بكلمة | `FxWordsText` (`wordOffset`، `wordBlur`، `semanticsAsSentence`) | موسَّع | `g3/scene_26_30.dart` | `g3_26_text_reveal_test.dart` |
| 27 | تدرّج لوني متحرك | `FxRotatingBackdrop` | جديد | `g3/scene_26_30.dart` | `g3_27_rotating_backdrop_test.dart` |
| 28 | البطاقة القابلة للتمدد | `FxExpandable` (`fadeDuration`، `bodyBuilder`، `expanded`) | موسَّع | `g3/scene_26_30.dart` | `g3_28_expandable_test.dart` |
| 29 | حركة مرتبطة بالتمرير | `FxScrollProgressBuilder` | جديد | `g3/scene_26_30.dart` | `g3_29_scroll_progress_builder_test.dart` |
| 30 | إشعار زجاجي عائم | `FxGlassNotification` | جديد | `g3/scene_26_30.dart` | `g3_30_glass_notification_test.dart` |

## المجموعة الرابعة — إيماءات وتفاعلات

| # | البطاقة | المكوّن | النوع | المشهد | الاختبار |
|---|---|---|---|---|---|
| 31 | تقشير الكوبون | `FxStickerPeel`، `FxStickerPeelController` | جديد | `g4/scene_31_35.dart` | `g4_31_sticker_peel_test.dart` |
| 32 | السحب للتأكيد | `FxSlideToConfirm` (`threshold`، `completeDuration`، `returnDuration`…) | موسَّع | `g4/scene_31_35.dart` | `g4_32_slide_to_confirm_test.dart` |
| 33 | رزمة البطاقات | `FxSwipeCards` (`FxSwipeCardsController`، `stackLift`، `promoteDuration`…) | موسَّع | `g4/scene_31_35.dart` | `g4_33_card_stack_test.dart` |
| 34 | لوحة سفلية مرنة | `FxSnapSheet`، `FxSnapSheetController` (+ `flingVelocity` في `FxDraggableSheet`) | جديد + موسَّع | `g4/scene_31_35.dart` | `g4_34_snapping_sheet_test.dart` |
| 35 | بطاقة الخدش | `FxScratchCard` (`revealThreshold`، `onRevealed`، `FxScratchCardController`) | موسَّع | `g4/scene_31_35.dart` | `g4_35_scratch_reveal_test.dart` |
| 36 | مؤشّر التنقّل المرن | `FxElasticNavBar` | جديد | `g4/scene_36_40.dart` | `g4_36_elastic_nav_test.dart` |
| 37 | السحب للتحديث | `FxRefreshIndicator` (`elasticPull: FxRefreshPull()`) | موسَّع | `g4/scene_36_40.dart` | `g4_37_pull_to_refresh_test.dart` |
| 38 | قلب بطاقة العضوية | `FxFlipCard` (`draggable`، `dragThreshold`) | موسَّع | `g4/scene_36_40.dart` | `g4_38_card_flip_test.dart` |
| 39 | الضغط المطوّل للمكافأة | `FxHoldButton` (`pressedScale`، `releaseDuration`، `enabled`) + `FxConfetti` | موسَّع | `g4/scene_36_40.dart` | `g4_39_hold_to_claim_test.dart` |
| 40 | قائمة دائرية | `FxCircularMenu` (`FxCircularMenuController`، `stagger`، `closeDuration`…) | موسَّع | `g4/scene_36_40.dart` | `g4_40_radial_menu_test.dart` |

## المجموعة الخامسة — محاكاة وتفاعلات متقدّمة

| # | البطاقة | المكوّن | النوع | المشهد | الاختبار |
|---|---|---|---|---|---|
| 41 | بطاقة خصم معلّقة | `FxPendulum`، `FxPendulumController` | جديد | `g5/scene_41_pendulum.dart` | `g5_pendulum_test.dart` |
| 42 | طباعة الإيصال | `FxReceiptPrinter`، `FxReceiptPrinterController` | جديد | `g5/scene_42_receipt.dart` | `g5_receipt_test.dart` |
| 43 | نقل النقاط بين رصيدين | `FxConnectedVessels` | جديد | `g5/scene_43_vessels.dart` | `g5_vessels_test.dart` |
| 44 | عدسة تفاصيل الكوبون | `FxLoupe` | جديد | `g5/scene_44_loupe.dart` | `g5_loupe_test.dart` |
| 45 | بكرة مواعيد الاستلام | `FxWheelPicker` (`maxGlideItems`، `cylinderRadius`، `focusable`…) | موسَّع | `g5/scene_45_wheel.dart` | `g5_wheel_test.dart` |
| 46 | رحلة الطلب | `FxPathFollower` | جديد | `g6/scene_46_path.dart` | `g6_46_path_follower_test.dart` |
| 47 | ختم بطاقة الولاء | `FxStampCard` | جديد | `g6/scene_47_stamp.dart` | `g6_47_stamp_card_test.dart` |
| 48 | تبديل المظهر باللمس | `FxCircularThemeReveal` | جديد | `g6/scene_48_theme_reveal.dart` | `g6_48_theme_reveal_test.dart` |
| 49 | ظرف الهدية | `FxGiftEnvelope` | جديد | `g6/scene_49_envelope.dart` | `g6_49_gift_envelope_test.dart` |
| 50 | تشكيل الرمز بالجزيئات | `FxParticleMorph` | جديد | `g6/scene_50_particles.dart` | `g6_50_particle_morph_test.dart` |

مسارات المشاهد نسبية إلى `example/lib/motion/`، ومسارات الاختبارات نسبية إلى `test/motion/`.

## أمثلة استخدام قصيرة

</div>

```dart
// 13 — اهتزاز الحقل عند رمز خاطئ: غيّر trigger عند كل خطأ.
FxErrorShake(trigger: _errors, child: codeField);

// 18 — موجات حول زر «فعّل التنبيه».
FxRippleBurst(trigger: _alerts, child: bellButton);

// 29 — تقدّم التمرير من 0 إلى 1.
FxScrollProgressBuilder(
  controller: _scroll,
  builder: (context, p) => LinearProgressIndicator(value: p),
);

// 32 — قيم البطاقة صراحةً؛ الافتراضات القديمة باقية.
FxSlideToConfirm(
  threshold: 0.84,
  completeDuration: const Duration(milliseconds: 320),
  returnDuration: const Duration(milliseconds: 410),
  onConfirmed: _pay,
);

// 43 — الرصيد ملك التطبيق؛ onChanged هو الالتزام، والحركة تتبع value.
FxConnectedVessels(
  value: _wallet,
  labels: const ['المشتريات', 'الهدايا'],
  onChanged: (v) => setState(() => _wallet = v),
);

// 48 — كشف المظهر التالي من نقطة اللمس.
FxCircularThemeReveal(
  isDark: _dark,
  onChanged: (v) => setState(() => _dark = v),
  builder: (context, dark) => WalletScreen(dark: dark),
);
```

<div dir="rtl">

لكل مكوّن جديد مثال أطول في توثيق الصنف (dartdoc)، والمشهد في المعرض هو المثال الكامل.

</div>
