import 'package:save_points_animations_example/motion/g1/scene_01_05.dart';
import 'package:save_points_animations_example/motion/g1/scene_06_10.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

/// Gallery scenes 01–10.
final List<MotionScene> group1Scenes = <MotionScene>[
  MotionScene(
    number: 1,
    titleAr: 'القائمة المتحركة الذكية',
    titleEn: 'Smart Animated List',
    hint: 'أضف كوبونًا أو رتّب حسب التوفير أو احذف بطاقة.',
    builder: (context, play) => SmartListScene(play: play),
  ),
  MotionScene(
    number: 2,
    titleAr: 'التحول المشترك للعنصر',
    titleEn: 'Shared Element Morph',
    hint: 'اضغط البطاقة لفتح التفاصيل، ثم اضغطها أو ارجع لإغلاقها.',
    builder: (context, play) => SharedMorphScene(play: play),
  ),
  MotionScene(
    number: 3,
    titleAr: 'الضغط النابض',
    titleEn: 'Spring Press',
    hint: 'اضغط زر الهدية مطولًا ثم ارفع إصبعك، أو اسحبه خارج الزر للإلغاء.',
    builder: (context, play) => SpringPressScene(play: play),
  ),
  MotionScene(
    number: 4,
    titleAr: 'الزر المتحول',
    titleEn: 'Morphing Button',
    hint: 'اضغط «حفظ الكوبون»: يفشل الطلب الأول، ثم أعد المحاولة.',
    builder: (context, play) => MorphingButtonScene(play: play),
  ),
  MotionScene(
    number: 5,
    titleAr: 'تحول التخطيط',
    titleEn: 'Layout Animation',
    hint: 'بدّل بين عرض القائمة والشبكة.',
    builder: (context, play) => LayoutMorphScene(play: play),
  ),
  MotionScene(
    number: 6,
    titleAr: 'الأرقام المتدحرجة',
    titleEn: 'Rolling Numbers',
    hint: 'اختر خصمًا وراقب الإجمالي والتوفير.',
    builder: (context, play) => RollingNumbersScene(play: play),
  ),
  MotionScene(
    number: 7,
    titleAr: 'الظهور المتتابع',
    titleEn: 'Staggered Entrance',
    hint: 'تظهر العروض عند فتح المشهد. اضغط «أعد العرض» للتكرار.',
    builder: (context, play) => StaggerScene(play: play),
  ),
  MotionScene(
    number: 8,
    titleAr: 'مبدّل الحالات',
    titleEn: 'Animated State Switcher',
    hint: 'اختر حالة: تحميل أو نجاح أو فراغ أو خطأ، وجرّب إعادة المحاولة.',
    builder: (context, play) => StateSwitcherScene(play: play),
  ),
  MotionScene(
    number: 9,
    titleAr: 'البطاقة القابلة للسحب',
    titleEn: 'Interactive Hero',
    hint: 'اضغط بطاقة الهدية، ثم اسحب التفاصيل لأسفل لإغلاقها.',
    builder: (context, play) => DragHeroScene(play: play),
  ),
  MotionScene(
    number: 10,
    titleAr: 'الانتقال السائل بين الصفحات',
    titleEn: 'Fluid Page Transition',
    hint: 'احفظ كوبونًا ثم افتح المحفظة، وارجع بالزر أو بزر الرجوع.',
    builder: (context, play) => FluidPageScene(play: play),
  ),
];
