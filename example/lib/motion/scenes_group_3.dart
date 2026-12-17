import 'package:save_points_animations_example/motion/g3/scene_21_25.dart';
import 'package:save_points_animations_example/motion/g3/scene_26_30.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

/// Gallery scenes 21–30.
final List<MotionScene> group3Scenes = <MotionScene>[
  MotionScene(
    number: 21,
    titleAr: 'الظهور من الضبابية',
    titleEn: 'Blur Reveal',
    hint: 'اضغط «كشف الرمز» لإظهار الكوبون، واضغط ثانية لإخفائه.',
    builder: (context, play) => BlurRevealScene(play: play),
  ),
  MotionScene(
    number: 22,
    titleAr: 'تمرير متعدد الطبقات',
    titleEn: 'Parallax Scroll',
    hint: 'مرّر القائمة لأعلى: تتحرك طبقات الرأس بسرعات مختلفة.',
    builder: (context, play) => ParallaxScrollScene(play: play),
  ),
  MotionScene(
    number: 23,
    titleAr: 'إمالة ثلاثية الأبعاد',
    titleEn: '3D Tilt',
    hint: 'المس البطاقة وحرّك إصبعك، ثم ارفعه لتعود.',
    builder: (context, play) => TiltScene(play: play),
  ),
  MotionScene(
    number: 24,
    titleAr: 'تحوّل سائل',
    titleEn: 'Liquid Morph',
    hint: 'اضغط «بدّل العرض» أو الكتلة نفسها.',
    builder: (context, play) => LiquidMorphScene(play: play),
  ),
  MotionScene(
    number: 25,
    titleAr: 'من التحميل إلى المحتوى',
    titleEn: 'Skeleton To Content',
    hint: 'اختر نوع الاستجابة ثم اضغط «تحديث».',
    builder: (context, play) => SkeletonScene(play: play),
  ),
  MotionScene(
    number: 26,
    titleAr: 'ظهور النص كلمة بكلمة',
    titleEn: 'Text Reveal',
    hint: 'تظهر العبارة عند فتح المشهد. اضغط «أعد» للتكرار.',
    builder: (context, play) => TextRevealScene(play: play),
  ),
  MotionScene(
    number: 27,
    titleAr: 'تدرّج لوني متحرك',
    titleEn: 'Animated Gradient',
    hint: 'اضغط «غيّر الألوان» عدة مرات متتالية.',
    builder: (context, play) => RotatingGradientScene(play: play),
  ),
  MotionScene(
    number: 28,
    titleAr: 'البطاقة القابلة للتمدد',
    titleEn: 'Expandable Card',
    hint: 'اضغط رأس البطاقة لعرض الشروط أو طيّها.',
    builder: (context, play) => ExpandableCardScene(play: play),
  ),
  MotionScene(
    number: 29,
    titleAr: 'حركة مرتبطة بالتمرير',
    titleEn: 'Scroll Linked Animation',
    hint: 'مرّر القائمة: يمتلئ الشريط وتدور الزخرفة.',
    builder: (context, play) => ScrollLinkedScene(play: play),
  ),
  MotionScene(
    number: 30,
    titleAr: 'إشعار زجاجي عائم',
    titleEn: 'Floating Glass Notification',
    hint: 'اضغط «أرسل إشعارًا»، ثم اسحبه لأعلى أو اضغط إغلاق.',
    builder: (context, play) => GlassNotificationScene(play: play),
  ),
];
