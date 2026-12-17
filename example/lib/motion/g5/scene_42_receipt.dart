import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_points_animations/save_points_animations.dart';
import 'package:save_points_animations_example/motion/g5/g5_frame.dart';
import 'package:save_points_animations_example/motion/motion_scene.dart';

/// 42 — a thermal printer that prints the order receipt (FxReceiptPrinter).
class ReceiptScene extends StatefulWidget {
  const ReceiptScene({super.key, required this.play});

  final ValueListenable<int> play;

  @override
  State<ReceiptScene> createState() => _ReceiptSceneState();
}

enum _Printer { ready, printing, printed }

class _ReceiptSceneState extends State<ReceiptScene> {
  final FxReceiptPrinterController _printer = FxReceiptPrinterController();
  _Printer _state = _Printer.ready;
  int _prints = 0;

  void _print() {
    if (_state != _Printer.ready) return;
    setState(() => _state = _Printer.printing);
    _printer.printReceipt();
  }

  void _play() {
    switch (_state) {
      case _Printer.ready:
        _print();
      case _Printer.printed:
        _printer.tear();
      case _Printer.printing:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionPlayListener(
      play: widget.play,
      onPlay: _play,
      child: G5Frame(
        maxWidth: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _state == _Printer.ready ? _print : null,
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('اطبع'),
                ),
                OutlinedButton(
                  onPressed: _state == _Printer.printed ? _printer.tear : null,
                  child: const Text('افصل الإيصال'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FxReceiptPrinter(
              controller: _printer,
              color: scheme.inverseSurface,
              lightColor: scheme.tertiary,
              onPrinted: () => setState(() {
                _state = _Printer.printed;
                _prints++;
              }),
              onTorn: () => setState(() => _state = _Printer.ready),
              receipt: const _Receipt(),
            ),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                switch (_state) {
                  _Printer.ready => 'الطابعة جاهزة · عدد الطباعات: $_prints',
                  _Printer.printing => 'جارٍ الطباعة…',
                  _Printer.printed => 'اسحب الإيصال لأسفل أو انقره لفصله',
                },
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt();

  @override
  Widget build(BuildContext context) {
    const mono = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);
    Widget line(String label, String amount, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          G5Latin(
            amount,
            style: mono.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'إيصال الطلب',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const Divider(color: Color(0x33000000)),
        line('المشتريات (ريال)', '250'),
        line('الخصم', '-50'),
        line('الإجمالي (ريال)', '200', bold: true),
        const Divider(color: Color(0x33000000)),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            const Text('الرمز: '),
            G5Latin(
              'SAVE20',
              style: mono.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The gallery entry for scene 42.
final MotionScene receiptScene = MotionScene(
  number: 42,
  titleAr: 'طباعة الإيصال',
  titleEn: 'Thermal Receipt Printer',
  hint: 'اضغط «اطبع»، ثم اسحب الإيصال لأسفل أو انقره لفصله.',
  builder: (context, play) => ReceiptScene(play: play),
);
