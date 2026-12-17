import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';

Widget _host(Widget child, {bool reduce = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(
    textDirection: TextDirection.rtl,
    child: Center(child: child),
  ),
);

Finder get _shake => find.byType(FxErrorShake);

double _dx(WidgetTester tester) {
  final t = tester.widget<Transform>(
    find.descendant(of: _shake, matching: find.byType(Transform)).first,
  );
  return t.transform.getTranslation().x;
}

/// A coupon field verified by Enter or by a button, like the scene.
class _CodeForm extends StatefulWidget {
  const _CodeForm();

  @override
  State<_CodeForm> createState() => _CodeFormState();
}

class _CodeFormState extends State<_CodeForm> {
  final controller = TextEditingController(text: 'SAVE02');
  final focus = FocusNode();
  int errors = 0;
  int checks = 0;
  String? error;
  bool applied = false;

  void verify() {
    checks++;
    setState(() {
      if (controller.text == 'SAVE20') {
        applied = true;
        error = null;
      } else {
        errors++;
        error = 'الرمز غير صحيح، تحقّق من الأرقام';
      }
    });
  }

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      child: Row(
        children: [
          Expanded(
            child: FxErrorShake(
              trigger: errors,
              child: TextField(
                controller: controller,
                focusNode: focus,
                // Keep the caret in the field after Enter.
                onEditingComplete: () {},
                onSubmitted: (_) => verify(),
                onChanged: (_) => setState(() => error = null),
                decoration: InputDecoration(errorText: error),
              ),
            ),
          ),
          TextButton(onPressed: verify, child: const Text('تحقق')),
        ],
      ),
    );
  }
}

Future<List<double>> _sample(WidgetTester tester) async {
  final samples = <double>[_dx(tester)];
  for (final step in const [60, 60, 300]) {
    await tester.pump(Duration(milliseconds: step));
    samples.add(_dx(tester));
  }
  return samples;
}

void main() {
  testWidgets('13 error shake: offsets are 7 at 60ms, −6 at 120ms and 0 at '
      '420ms', (tester) async {
    await tester.pumpWidget(
      _host(const FxErrorShake(trigger: 0, child: Text('x'))),
    );
    expect(_dx(tester), 0);
    await tester.pumpWidget(
      _host(const FxErrorShake(trigger: 1, child: Text('x'))),
    );
    await tester.pump();
    final seen = <double>[];
    for (var t = 0; t <= 420; t += 30) {
      seen.add(_dx(tester));
      if (t == 60) expect(_dx(tester), closeTo(7, 0.01));
      if (t == 120) expect(_dx(tester), closeTo(-6, 0.01));
      if (t == 180) expect(_dx(tester), closeTo(5, 0.01));
      if (t == 420) expect(_dx(tester), 0);
      await tester.pump(const Duration(milliseconds: 30));
    }
    // Linear between keys: half-way from 0 to 7 at 30ms.
    expect(seen[1], closeTo(3.5, 0.01));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('13 error shake: Enter and the verify button behave the same', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: _CodeForm()));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    final state = tester.state<_CodeFormState>(find.byType(_CodeForm));

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final byEnter = await _sample(tester);
    expect(find.text('الرمز غير صحيح، تحقّق من الأرقام'), findsOneWidget);
    expect(state.focus.hasFocus, isTrue, reason: 'the caret stays put');
    expect(state.controller.text, 'SAVE02');

    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('تحقق'));
    await tester.pump();
    final byButton = await _sample(tester);
    expect(byButton, byEnter);
    expect(byEnter, [0, closeTo(7, 0.01), closeTo(-6, 0.01), 0]);
    expect(state.checks, 2);
    expect(state.errors, 2);
    expect(find.text('الرمز غير صحيح، تحقّق من الأرقام'), findsOneWidget);
  });

  testWidgets('13 error shake: typing clears the error at once', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: _CodeForm()));
    await tester.tap(find.text('تحقق'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('الرمز غير صحيح، تحقّق من الأرقام'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'SAVE0');
    await tester.pump();
    expect(find.text('الرمز غير صحيح، تحقّق من الأرقام'), findsNothing);
    // The running shake finishes rather than jumping.
    expect(_dx(tester), isNot(0));
    await tester.pump(const Duration(milliseconds: 400));
    expect(_dx(tester), 0);
  });

  testWidgets('13 error shake: a valid code never moves the field', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: _CodeForm()));
    await tester.enterText(find.byType(TextField), 'SAVE20');
    await tester.tap(find.text('تحقق'));
    await tester.pump();
    for (var i = 0; i < 30; i++) {
      expect(_dx(tester), 0);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      tester.state<_CodeFormState>(find.byType(_CodeForm)).applied,
      isTrue,
    );
  });

  testWidgets('13 error shake: a new error mid-shake restarts it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const FxErrorShake(trigger: 0, child: Text('x'))),
    );
    await tester.pumpWidget(
      _host(const FxErrorShake(trigger: 1, child: Text('x'))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(
      _host(const FxErrorShake(trigger: 2, child: Text('x'))),
    );
    await tester.pump();
    expect(_dx(tester), 0);
    await tester.pump(const Duration(milliseconds: 60));
    expect(_dx(tester), closeTo(7, 0.01));
  });

  testWidgets('13 error shake: reduced motion does not move', (tester) async {
    await tester.pumpWidget(
      _host(const FxErrorShake(trigger: 0, child: Text('x')), reduce: true),
    );
    await tester.pumpWidget(
      _host(const FxErrorShake(trigger: 1, child: Text('x')), reduce: true),
    );
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      expect(_dx(tester), 0);
      await tester.pump(const Duration(milliseconds: 50));
    }
  });

  testWidgets('13 error shake: leaving mid-shake is clean', (tester) async {
    await tester.pumpWidget(
      _host(const FxErrorShake(trigger: 0, child: Text('x'))),
    );
    await tester.pumpWidget(
      _host(const FxErrorShake(trigger: 1, child: Text('x'))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(_host(const SizedBox()));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
