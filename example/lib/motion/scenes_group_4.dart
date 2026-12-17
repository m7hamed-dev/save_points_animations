import 'package:save_points_animations_example/motion/g4/scene_31_35.dart';
import 'package:save_points_animations_example/motion/g4/scene_36_40.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

/// Gallery scenes 31–40.
final List<MotionScene> group4Scenes = <MotionScene>[
  MotionScene(
    number: 31,
    titleAr: 'تقشير الكوبون',
    titleEn: 'Sticker Peel',
    hint: 'اسحب الطرف المطوي أعلى اليمين لكشف الخصم.',
    builder: (context, play) => StickerPeelScene(play: play),
  ),
  MotionScene(
    number: 32,
    titleAr: 'السحب للتأكيد',
    titleEn: 'Slide to Confirm',
    hint: 'اسحب المقبض حتى النهاية. «إعادة المثال» تبدأ من جديد.',
    builder: (context, play) => SlideToConfirmScene(play: play),
  ),
  MotionScene(
    number: 33,
    titleAr: 'رزمة البطاقات',
    titleEn: 'Swipeable Card Stack',
    hint: 'اقذف البطاقة الأمامية يمينًا أو يسارًا.',
    builder: (context, play) => CardStackScene(play: play),
  ),
  MotionScene(
    number: 34,
    titleAr: 'لوحة سفلية مرنة',
    titleEn: 'Snapping Bottom Sheet',
    hint: 'اسحب المقبض لأعلى أو انقره للتنقّل بين الأوضاع.',
    builder: (context, play) => SnapSheetScene(play: play),
  ),
  MotionScene(
    number: 35,
    titleAr: 'بطاقة الخدش',
    titleEn: 'Scratch to Reveal',
    hint: 'اخدش الطبقة الفضية بإصبعك أو اضغط «كشف».',
    builder: (context, play) => ScratchRevealScene(play: play),
  ),
  MotionScene(
    number: 36,
    titleAr: 'مؤشّر التنقّل المرن',
    titleEn: 'Elastic Navigation Bar',
    hint: 'اختر تبويبًا من الشريط السفلي.',
    builder: (context, play) => ElasticNavScene(play: play),
  ),
  MotionScene(
    number: 37,
    titleAr: 'السحب للتحديث',
    titleEn: 'Pull to Refresh',
    hint: 'اسحب القائمة لأسفل من أعلاها ثم أفلت.',
    builder: (context, play) => PullRefreshScene(play: play),
  ),
  MotionScene(
    number: 38,
    titleAr: 'قلب بطاقة العضوية',
    titleEn: '3D Card Flip',
    hint: 'انقر البطاقة أو اسحبها أفقيًا لقلبها.',
    builder: (context, play) => CardFlipScene(play: play),
  ),
  MotionScene(
    number: 39,
    titleAr: 'الضغط المطوّل للمكافأة',
    titleEn: 'Hold to Claim',
    hint: 'اضغط على الزر مطوّلًا ثانية كاملة.',
    builder: (context, play) => HoldClaimScene(play: play),
  ),
  MotionScene(
    number: 40,
    titleAr: 'قائمة دائرية',
    titleEn: 'Radial Action Menu',
    hint: 'اضغط «+» ثم اختر إجراءً.',
    builder: (context, play) => RadialMenuScene(play: play),
  ),
];
