import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_points_animations/save_points_animations.dart';

import 'g3_probe.dart';

const _sentence = 'كل كوبون يقرّبك من هديتك القادمة';
final _words = _sentence.split(' ');

Widget _reveal({
  Key? key,
  TextDirection direction = TextDirection.rtl,
  String text = _sentence,
  double textScale = 1,
  double width = 400,
  bool reduce = false,
}) => g3Host(
  direction: direction,
  textScale: textScale,
  reduceMotion: reduce,
  size: Size(width, 800),
  Align(
    alignment: AlignmentDirectional.topStart,
    child: FxWordsText(
      text,
      key: key,
      interval: const Duration(milliseconds: 155),
      wordDuration: const Duration(milliseconds: 520),
      curve: FxCurves.glide,
      wordOffset: const Offset(12, 10),
      wordBlur: 7,
      semanticsAsSentence: true,
      style: const TextStyle(fontSize: 28),
    ),
  ),
);

void main() {
  double opacity(WidgetTester tester, String w) =>
      g3Opacity(tester, find.text(w));

  testWidgets('26 text reveal: word 1 starts at 0 and settles at 520ms, word '
      '2 starts at 155ms, the last ends at 1295ms', (tester) async {
    await tester.pumpWidget(_reveal());
    await tester.pump(); // the chains start on the first frame
    expect(opacity(tester, _words[0]), 0);
    await tester.pump(const Duration(milliseconds: 150));
    expect(opacity(tester, _words[0]), greaterThan(0));
    expect(opacity(tester, _words[1]), 0, reason: 'word 2 waits until 155ms');
    await tester.pump(const Duration(milliseconds: 20)); // 170
    expect(opacity(tester, _words[1]), greaterThan(0));
    await tester.pump(const Duration(milliseconds: 340)); // 510
    double lift(String w) => g3Transform(tester, find.text(w)).entry(1, 3);
    expect(lift(_words[0]), greaterThan(0), reason: 'still settling');
    await tester.pump(const Duration(milliseconds: 10)); // 520
    expect(lift(_words[0]), 0);
    expect(opacity(tester, _words[0]), 1);
    expect(g3Blurred(tester, find.text(_words[0])), isFalse);
    await tester.pump(const Duration(milliseconds: 765)); // 1285
    expect(lift(_words.last), greaterThan(0), reason: 'last word settling');
    await tester.pump(const Duration(milliseconds: 10)); // 1295
    expect(lift(_words.last), 0);
    for (final w in _words) {
      expect(opacity(tester, w), 1, reason: w);
    }
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.binding.transientCallbackCount, 0, reason: 'all done');
  });

  testWidgets('26 text reveal: the full sentence space is reserved, bounds '
      'never change', (tester) async {
    await tester.pumpWidget(_reveal());
    final box = find.byType(FxWordsText);
    final size = tester.getSize(box);
    // Before the first tick every word sits at its place + (12, 10).
    final start = {for (final w in _words) w: tester.getRect(find.text(w))};
    for (var t = 0; t < 1400; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getSize(box), size);
      for (final w in _words) {
        expect(tester.getSize(find.text(w)), start[w]!.size, reason: w);
      }
    }
    for (final w in _words) {
      expect(
        tester.getRect(find.text(w)),
        start[w]!.shift(const Offset(-12, -10)),
        reason: 'each word ends exactly where it was laid out',
      );
    }
  });

  testWidgets('26 text reveal: words come from 12px toward the reading start '
      'and 10px below (RTL right, LTR left)', (tester) async {
    Future<Offset> startOffset(TextDirection d) async {
      await tester.pumpWidget(_reveal(direction: d, key: ValueKey(d)));
      await tester.pump();
      final m = g3Transform(tester, find.text(_words[0]));
      return Offset(m.entry(0, 3), m.entry(1, 3));
    }

    final rtl = await startOffset(TextDirection.rtl);
    expect(rtl.dx, closeTo(12, 0.5));
    expect(rtl.dy, closeTo(10, 0.5));
    expect(g3Blurred(tester, find.text(_words[0])), isTrue);
    final ltr = await startOffset(TextDirection.ltr);
    expect(ltr.dx, closeTo(-12, 0.5));
    expect(ltr.dy, closeTo(10, 0.5));
  });

  testWidgets('26 text reveal: Arabic words are never split into letters', (
    tester,
  ) async {
    await tester.pumpWidget(_reveal());
    final texts = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(FxWordsText),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data)
        .toList();
    expect(texts, _words);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('26 text reveal: a screen reader reads the sentence once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_reveal());
    await tester.pump(const Duration(seconds: 2));
    expect(find.bySemanticsLabel(_sentence), findsOneWidget);
    expect(find.bySemanticsLabel('كوبون'), findsNothing);
    handle.dispose();
  });

  testWidgets('26 text reveal: at 2.0 text scale and 320px it wraps to ≥2 '
      'lines, revealed in reading order', (tester) async {
    await tester.pumpWidget(_reveal(textScale: 2, width: 320));
    final tops = {for (final w in _words) tester.getRect(find.text(w)).top};
    expect(tops.length, greaterThanOrEqualTo(2));
    // RTL: the first word sits at the right of the first line.
    final first = tester.getRect(find.text(_words[0]));
    final second = tester.getRect(find.text(_words[1]));
    expect(first.left, greaterThan(second.left));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final order = [for (final w in _words) opacity(tester, w)];
    for (var i = 1; i < order.length; i++) {
      expect(order[i], lessThanOrEqualTo(order[i - 1]));
    }
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('26 text reveal: a new key replays from the first word', (
    tester,
  ) async {
    await tester.pumpWidget(_reveal(key: const ValueKey(0)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(opacity(tester, _words[0]), 1);
    await tester.pumpWidget(_reveal(key: const ValueKey(1)));
    await tester.pump();
    expect(opacity(tester, _words[0]), 0);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('26 text reveal: reduced motion shows the sentence without '
      'moving', (tester) async {
    await tester.pumpWidget(_reveal(reduce: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    for (final w in _words) {
      expect(opacity(tester, w), 1);
      expect(g3Transform(tester, find.text(w)).entry(1, 3), 0);
    }
  });

  testWidgets('26 FxWordsText defaults unchanged: fade only, read word by '
      'word', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(g3Host(const FxWordsText('a b')));
    await tester.pump();
    expect(g3Blurred(tester, find.text('a')), isFalse);
    expect(g3Transform(tester, find.text('b')).entry(1, 3), 0);
    await tester.pump(const Duration(seconds: 2));
    expect(find.bySemanticsLabel('a'), findsOneWidget);
    expect(find.bySemanticsLabel('a b'), findsNothing);
    handle.dispose();
  });
}
