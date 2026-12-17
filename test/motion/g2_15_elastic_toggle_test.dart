import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

const Color _on = Color(0xFF448AFF);
const Color _off = Color(0xFFBDBDBD);

Widget _host(
  Widget child, {
  TextDirection dir = TextDirection.rtl,
  bool reduce = false,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(
    textDirection: dir,
    child: Center(child: child),
  ),
);

class _Alerts extends StatefulWidget {
  const _Alerts();

  @override
  State<_Alerts> createState() => _AlertsState();
}

class _AlertsState extends State<_Alerts> {
  bool on = false;

  @override
  Widget build(BuildContext context) => FxAnimatedToggle(
    value: on,
    onChanged: (v) => setState(() => on = v),
    thumbDuration: const Duration(milliseconds: 480),
    curve: FxCurves.glide,
    colorDuration: const Duration(milliseconds: 300),
    colorCurve: FxCurves.smoothStep,
    thumbStretch: const Size(1.38, 0.82),
    stretchDuration: const Duration(milliseconds: 490),
  );
}

Finder get _toggle => find.byType(FxAnimatedToggle);

Finder get _thumb => find.descendant(
  of: _toggle,
  matching: find.byWidgetPredicate(
    (w) =>
        w is Container &&
        w.decoration is BoxDecoration &&
        (w.decoration! as BoxDecoration).shape == BoxShape.circle,
  ),
);

Color _track(WidgetTester tester) {
  final box = tester
      .widgetList<DecoratedBox>(
        find.descendant(of: _toggle, matching: find.byType(DecoratedBox)),
      )
      .map((d) => d.decoration as BoxDecoration)
      .firstWhere((d) => d.shape == BoxShape.rectangle);
  return box.color!;
}

void main() {
  testWidgets('15 elastic toggle: in RTL the thumb reaches the far left at '
      '480ms, the track colour is done at 300ms and the thumb stretches to '
      '1.38 then is round again at 490ms', (tester) async {
    await tester.pumpWidget(_host(const _Alerts()));
    final track = tester.getRect(_toggle);
    final diameter = tester.getRect(_thumb).height;
    // Off sits at the right under RTL.
    expect(tester.getRect(_thumb).right, closeTo(track.right - 30 * 0.12, 0.5));

    await tester.tap(_toggle);
    await tester.pump();
    expect(
      tester.getSemantics(_toggle),
      isSemantics(isButton: true, hasToggledState: true, isToggled: true),
    );
    var widest = 0.0;
    for (var t = 0; t < 490; t += 7) {
      final r = tester.getRect(_thumb);
      if (r.width > widest) widest = r.width;
      if (t == 168) {
        expect(r.width / diameter, closeTo(1.38, 0.02));
        expect(r.height / diameter, closeTo(0.82, 0.02));
      }
      if (t == 483) {
        // The slide is done (480ms); only the shape is still settling.
        expect(
          r.center.dx,
          closeTo(track.left + 30 * 0.12 + diameter / 2, 0.5),
        );
      }
      await tester.pump(const Duration(milliseconds: 7));
    }
    expect(widest / diameter, closeTo(1.38, 0.01));
    await tester.pump(const Duration(milliseconds: 7)); // ≥ 490ms
    final end = tester.getRect(_thumb);
    expect(end.left, closeTo(track.left + 30 * 0.12, 0.5));
    expect(end.width, closeTo(diameter, 0.01));
    expect(end.height, closeTo(diameter, 0.01));
    expect(_track(tester), _on);
  });

  testWidgets('15 elastic toggle: the track colour completes at 300ms', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const _Alerts()));
    await tester.tap(_toggle);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(_track(tester), isNot(_on));
    expect(_track(tester), isNot(_off));
    await tester.pump(const Duration(milliseconds: 150));
    expect(_track(tester), _on);
    // The thumb is still on its way.
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('15 elastic toggle: a second tap at 240ms returns from where '
      'the thumb is, without a jump', (tester) async {
    await tester.pumpWidget(_host(const _Alerts()));
    final home = tester.getCenter(_thumb).dx;
    await tester.tap(_toggle);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    final mid = tester.getCenter(_thumb).dx;
    expect(mid, lessThan(home - 5));
    await tester.tap(_toggle);
    await tester.pump();
    expect(tester.getCenter(_thumb).dx, closeTo(mid, 1));
    expect(
      tester.getSemantics(_toggle),
      isSemantics(isButton: true, hasToggledState: true, isToggled: false),
    );
    var previous = tester.getCenter(_thumb).dx;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final x = tester.getCenter(_thumb).dx;
      expect((x - previous).abs(), lessThan(8), reason: 'no jump');
      previous = x;
    }
    expect(tester.getCenter(_thumb).dx, closeTo(home, 0.5));
  });

  testWidgets('15 elastic toggle: in LTR the thumb starts left and moves '
      'right', (tester) async {
    await tester.pumpWidget(_host(const _Alerts(), dir: TextDirection.ltr));
    final start = tester.getCenter(_thumb).dx;
    expect(start, lessThan(tester.getCenter(_toggle).dx));
    await tester.tap(_toggle);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      tester.getCenter(_thumb).dx,
      greaterThan(tester.getCenter(_toggle).dx),
    );
  });

  testWidgets('15 elastic toggle: reduced motion flips at once without a '
      'stretch', (tester) async {
    await tester.pumpWidget(_host(const _Alerts(), reduce: true));
    final diameter = tester.getRect(_thumb).height;
    final track = tester.getRect(_toggle);
    await tester.tap(_toggle);
    await tester.pump();
    final r = tester.getRect(_thumb);
    expect(r.left, closeTo(track.left + 30 * 0.12, 0.5));
    expect(r.width, closeTo(diameter, 0.01));
    expect(_track(tester), _on);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('15 elastic toggle: the default switch keeps a round thumb', (
    tester,
  ) async {
    var on = false;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => FxAnimatedToggle(
            value: on,
            onChanged: (v) => setState(() => on = v),
          ),
        ),
      ),
    );
    final diameter = tester.getRect(_thumb).width;
    await tester.tap(_toggle);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 110));
    expect(tester.getRect(_thumb).width, closeTo(diameter, 0.01));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.hasRunningAnimations, isFalse);
    expect(_track(tester), _on);
  });
}
