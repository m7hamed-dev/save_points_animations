import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;
import 'package:save_points_animations/src/widgets/fx_path_follower.dart';

const Size _size = Size(400, 300);
const Key _hostKey = ValueKey('host');

class _Host extends StatefulWidget {
  const _Host({required this.reached, required this.selected});

  final List<int> reached;
  final List<int> selected;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int station = 0;

  void go(int s) => setState(() => station = s);

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox.fromSize(
        size: _size,
        child: FxPathFollower(
          key: _hostKey,
          station: station,
          onStationSelected: (i) {
            widget.selected.add(i);
            go(i);
          },
          onStationReached: widget.reached.add,
        ),
      ),
    );
  }
}

Widget _wrap(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  bool reduce = false,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(textDirection: direction, child: child),
);

final Finder _marker = find.byKey(const ValueKey('fx-path-follower-marker'));

FxRoute get _route =>
    fxPathFollowerRoute(FxPathFollower.defaultStations, _size);

Offset _markerAt(WidgetTester tester) =>
    tester.getCenter(_marker) - tester.getTopLeft(find.byKey(_hostKey));

double _distanceToPath(Offset p) {
  final route = _route;
  final nearest = route.tangentAt(route.nearestFraction(p))!.position;
  return (nearest - p).distance;
}

/// The direction the marker's child faces, from its transform.
Offset _facing(WidgetTester tester) {
  final t = tester.widget<Transform>(
    find.descendant(of: _marker, matching: find.byType(Transform)).first,
  );
  final m = t.transform.storage;
  final v = Offset(m[0], m[1]);
  return v / v.distance;
}

void main() {
  test('46 path follower: travel takes 370 + 2600·f ms', () {
    expect(FxPathFollower.durationFor(0).inMilliseconds, 370);
    expect(FxPathFollower.durationFor(1).inMilliseconds, 2970);
    expect(FxPathFollower.durationFor(2 / 3).inMilliseconds, closeTo(2103, 1));
    expect(FxPathFollower.durationFor(0.5).inMilliseconds, 1670);
  });

  test('46 path follower: the route passes through every station in order', () {
    final route = _route;
    expect(route.stationFractions.first, 0);
    expect(route.stationFractions.last, closeTo(1, 1e-9));
    for (var i = 0; i < route.points.length; i++) {
      if (i > 0) {
        expect(
          route.stationFractions[i],
          greaterThan(route.stationFractions[i - 1]),
        );
      }
      final at = route.tangentAt(route.stationFractions[i])!.position;
      expect((at - route.points[i]).distance, lessThan(1));
    }
    // Three connected cubic segments for four stations.
    expect(route.stationFractions, hasLength(4));
  });

  testWidgets(
    '46 path follower: 1 → 3 stays on the path, faces the tangent and '
    'arrives in 370 + 2600·f ms',
    (tester) async {
      final reached = <int>[], selected = <int>[];
      await tester.pumpWidget(
        _wrap(_Host(reached: reached, selected: selected)),
      );
      final route = _route;
      expect(
        (_markerAt(tester) - route.points[0]).distance,
        lessThan(1),
        reason: 'starts at station 1',
      );

      await tester.tap(find.bySemanticsLabel('3'));
      expect(selected, [2]);
      final f = route.stationFractions[2] - route.stationFractions[0];
      final expected = FxPathFollower.durationFor(f);

      await tester.pump(); // the app rebuilds; the travel starts
      await tester.pump(); // the travel's first frame, t = 0
      var elapsed = Duration.zero;
      Duration? arrival;
      while (elapsed < expected + const Duration(milliseconds: 200)) {
        await tester.pump(const Duration(milliseconds: 16));
        elapsed += const Duration(milliseconds: 16);
        final p = _markerAt(tester);
        expect(_distanceToPath(p), lessThan(1), reason: 'at $elapsed');
        final along = route.tangentAt(route.nearestFraction(p))!.vector;
        final dir = along / along.distance;
        final facing = _facing(tester);
        expect(
          facing.dx * dir.dx + facing.dy * dir.dy,
          greaterThan(0.999),
          reason: 'faces along the route at $elapsed',
        );
        if (arrival == null && reached.contains(2)) arrival = elapsed;
      }
      expect(reached, [1, 2]);
      expect(arrival, isNotNull);
      expect((arrival! - expected).inMilliseconds.abs(), lessThanOrEqualTo(16));
      expect((_markerAt(tester) - route.points[2]).distance, lessThan(1));
    },
  );

  testWidgets('46 path follower: a drag snaps to the path, and dragging back '
      'returns the stage to 1', (tester) async {
    final reached = <int>[], selected = <int>[];
    await tester.pumpWidget(_wrap(_Host(reached: reached, selected: selected)));
    final route = _route;
    final origin = tester.getTopLeft(find.byKey(_hostKey));
    final gesture = await tester.startGesture(tester.getCenter(_marker));
    // Towards station 4, but 30 px off the route.
    for (var i = 1; i <= 20; i++) {
      final target = Offset.lerp(
        route.points[0],
        route.points[3] + const Offset(0, 30),
        i / 20,
      )!;
      await gesture.moveTo(origin + target);
      await tester.pump();
      expect(_distanceToPath(_markerAt(tester)), lessThan(1));
    }
    final near4 = route.nearestFraction(route.points[3]);
    final atEnd = route.nearestFraction(_markerAt(tester));
    expect(atEnd, greaterThan(route.stationFractions[2]));
    expect(near4 - atEnd, lessThan(0.15));
    expect(reached.last, greaterThanOrEqualTo(2));

    // Back to station 1.
    for (var i = 1; i <= 20; i++) {
      final target = Offset.lerp(
        route.points[3],
        route.points[0] - const Offset(20, 0),
        i / 20,
      )!;
      await gesture.moveTo(origin + target);
      await tester.pump();
      expect(_distanceToPath(_markerAt(tester)), lessThan(1));
    }
    await gesture.up();
    await tester.pump();
    expect(reached.last, 0);
    expect((_markerAt(tester) - route.points[0]).distance, lessThan(1));
  });

  testWidgets(
    '46 path follower: tapping another station mid-flight retargets from '
    'the current position without a jump',
    (tester) async {
      final reached = <int>[], selected = <int>[];
      await tester.pumpWidget(
        _wrap(_Host(reached: reached, selected: selected)),
      );
      await tester.tap(find.bySemanticsLabel('4'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      final before = _markerAt(tester);
      await tester.tap(find.bySemanticsLabel('2'));
      await tester.pump();
      final after = _markerAt(tester);
      expect((after - before).distance, lessThan(6));
      await tester.pump(const Duration(seconds: 4));
      expect((_markerAt(tester) - _route.points[1]).distance, lessThan(1));
      expect(reached.last, 1);
    },
  );

  testWidgets(
    '46 path follower: tapping the app\'s current station after a drag '
    'brings the marker back',
    (tester) async {
      final reached = <int>[], selected = <int>[];
      await tester.pumpWidget(
        _wrap(_Host(reached: reached, selected: selected)),
      );
      final route = _route;
      await tester.drag(_marker, const Offset(60, -80));
      await tester.pump();
      expect((_markerAt(tester) - route.points[0]).distance, greaterThan(5));
      await tester.tap(find.bySemanticsLabel('1'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect((_markerAt(tester) - route.points[0]).distance, lessThan(1));
    },
  );

  testWidgets('46 path follower: reduced motion moves the marker at once', (
    tester,
  ) async {
    final reached = <int>[], selected = <int>[];
    await tester.pumpWidget(
      _wrap(_Host(reached: reached, selected: selected), reduce: true),
    );
    await tester.tap(find.bySemanticsLabel('3'));
    await tester.pump();
    expect((_markerAt(tester) - _route.points[2]).distance, lessThan(1));
    expect(reached, [2]);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('46 path follower: RTL does not mirror the route', (
    tester,
  ) async {
    final reached = <int>[], selected = <int>[];
    await tester.pumpWidget(
      _wrap(
        _Host(reached: reached, selected: selected),
        direction: TextDirection.rtl,
      ),
    );
    expect((_markerAt(tester) - _route.points[0]).distance, lessThan(1));
    await tester.tap(find.bySemanticsLabel('2'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect((_markerAt(tester) - _route.points[1]).distance, lessThan(1));
  });

  testWidgets('46 path follower: stations are keyboard buttons in order', (
    tester,
  ) async {
    final reached = <int>[], selected = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: _Host(reached: reached, selected: selected),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, [2]);
    await tester.pump(const Duration(seconds: 3));
    expect(reached.last, 2);
  });

  testWidgets('46 path follower: leaving the screen mid-travel is clean', (
    tester,
  ) async {
    final reached = <int>[], selected = <int>[];
    await tester.pumpWidget(_wrap(_Host(reached: reached, selected: selected)));
    await tester.tap(find.bySemanticsLabel('4'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final count = reached.length;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
    expect(reached.length, count);
    expect(count, lessThan(3));
  });
}
