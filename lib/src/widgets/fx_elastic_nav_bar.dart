import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/core/fx_motion_specs.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';
import 'package:save_points_animations/src/widgets/fx_nav_item.dart';

/// A frosted-glass tab bar whose highlight stretches like elastic between
/// tabs of different widths.
///
/// Each tab shows its icon and label and is as wide as they are. When the
/// selection changes, the highlight's leading edge (the one nearer the new
/// tab) races ahead with an ease-out, while the trailing edge follows with
/// a softer curve: the highlight stretches, then shrinks onto the new tab's
/// measured bounds after [duration]. Choosing another tab mid-way sets off
/// from where the edges are and lands on the last choice. The newly selected
/// icon pulses. Tabs follow the reading order, so they run right to left in
/// right-to-left text.
///
/// Under reduced motion the highlight jumps and the icon does not pulse.
///
/// ```dart
/// FxElasticNavBar(
///   items: const [
///     FxNavItem(icon: Icon(Icons.local_offer), label: 'Offers'),
///     FxNavItem(icon: Icon(Icons.favorite), label: 'Favorites'),
///     FxNavItem(icon: Icon(Icons.wallet), label: 'Wallet'),
///   ],
///   currentIndex: _tab,
///   onTap: (i) => setState(() => _tab = i),
/// );
/// ```
class FxElasticNavBar extends StatefulWidget {
  /// Creates an elastic tab bar.
  const FxElasticNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.height = 64,
    this.duration = const Duration(milliseconds: 480),
    this.tint = const Color(0x66FFFFFF),
    this.indicatorColor = const Color(0x33448AFF),
    this.color = const Color(0xFF444444),
    this.selectedColor = const Color(0xFF448AFF),
    this.blur = 18,
    this.borderRadius = 32,
  });

  /// The tabs, in reading order.
  ///
  /// ```dart
  /// FxElasticNavBar(items: tabs, currentIndex: 0, onTap: select);
  /// ```
  final List<FxNavItem> items;

  /// The selected tab. Owned by the app: change it in [onTap].
  ///
  /// ```dart
  /// FxElasticNavBar(items: tabs, currentIndex: _tab, onTap: select);
  /// ```
  final int currentIndex;

  /// Called with the index of a tab the user picks.
  ///
  /// ```dart
  /// FxElasticNavBar(items: tabs, currentIndex: _tab, onTap: (i) => go(i));
  /// ```
  final ValueChanged<int> onTap;

  /// The bar's height (default 64). Grows with large text if needed.
  ///
  /// ```dart
  /// FxElasticNavBar(height: 72, items: tabs, currentIndex: 0, onTap: f);
  /// ```
  final double height;

  /// How long the highlight takes to land on a new tab (default 480ms).
  ///
  /// ```dart
  /// FxElasticNavBar(duration: const Duration(milliseconds: 400), items: t, currentIndex: 0, onTap: f);
  /// ```
  final Duration duration;

  /// The glass tint over the blurred backdrop.
  ///
  /// ```dart
  /// FxElasticNavBar(tint: const Color(0x66000000), items: t, currentIndex: 0, onTap: f);
  /// ```
  final Color tint;

  /// The highlight's color.
  ///
  /// ```dart
  /// FxElasticNavBar(indicatorColor: const Color(0x3300BFA5), items: t, currentIndex: 0, onTap: f);
  /// ```
  final Color indicatorColor;

  /// The color of unselected icons and labels.
  ///
  /// ```dart
  /// FxElasticNavBar(color: const Color(0xFF9E9E9E), items: t, currentIndex: 0, onTap: f);
  /// ```
  final Color color;

  /// The color of the selected icon and label.
  ///
  /// ```dart
  /// FxElasticNavBar(selectedColor: const Color(0xFF00BFA5), items: t, currentIndex: 0, onTap: f);
  /// ```
  final Color selectedColor;

  /// The backdrop blur's sigma (default 18).
  ///
  /// ```dart
  /// FxElasticNavBar(blur: 10, items: tabs, currentIndex: 0, onTap: f);
  /// ```
  final double blur;

  /// The radius of the bar's and the highlight's corners (default 32).
  ///
  /// ```dart
  /// FxElasticNavBar(borderRadius: 20, items: tabs, currentIndex: 0, onTap: f);
  /// ```
  final double borderRadius;

  @override
  State<FxElasticNavBar> createState() => _FxElasticNavBarState();
}

class _FxElasticNavBarState extends State<FxElasticNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    value: 1,
    duration: widget.duration,
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    value: 1,
    duration: FxMotionSpecs.pulseDuration,
  );
  final GlobalKey _stackKey = GlobalKey();
  List<GlobalKey> _tabKeys = const [];

  /// The highlight's edges when the current move started, or null to sit on
  /// the selected tab.
  (double, double)? _from;

  @override
  void initState() {
    super.initState();
    _syncKeys();
  }

  void _syncKeys() {
    if (_tabKeys.length != widget.items.length) {
      _tabKeys = [for (final _ in widget.items) GlobalKey()];
    }
  }

  @override
  void didUpdateWidget(covariant FxElasticNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _move.duration = widget.duration;
    final keysChanged = _tabKeys.length != widget.items.length;
    if (oldWidget.currentIndex != widget.currentIndex && !keysChanged) {
      // Set off from wherever the edges are now.
      _from = _edges(_move.value, oldWidget.currentIndex);
      if (fxReduceMotion(context)) {
        _move.value = 1;
        _pulse.value = 1;
      } else {
        _move.forward(from: 0);
        _pulse.forward(from: 0);
      }
    }
    if (keysChanged) {
      _from = null;
      _syncKeys();
    }
  }

  @override
  void dispose() {
    _move.dispose();
    _pulse.dispose();
    super.dispose();
  }

  /// Tab [index]'s horizontal bounds in the bar, once laid out.
  (double, double)? _bounds(int index) {
    if (index < 0 || index >= _tabKeys.length) return null;
    final stack = _stackKey.currentContext?.findRenderObject();
    final tab = _tabKeys[index].currentContext?.findRenderObject();
    if (stack is! RenderBox || tab is! RenderBox) return null;
    if (!stack.hasSize || !tab.hasSize || !tab.attached) return null;
    // Both corners, so a scaled-down bar is measured as drawn.
    final left = tab.localToGlobal(Offset.zero, ancestor: stack).dx;
    final right = tab
        .localToGlobal(Offset(tab.size.width, 0), ancestor: stack)
        .dx;
    return (left, right);
  }

  /// The highlight's edges at move progress [t] toward tab [target].
  (double, double)? _edges(double t, int target) {
    final to = _bounds(target);
    if (to == null) return _from;
    final from = _from;
    if (from == null || t >= 1) return to;
    final toCenter = (to.$1 + to.$2) / 2;
    final fromCenter = (from.$1 + from.$2) / 2;
    final lead = Curves.easeOutCubic.transform(t);
    final trail = FxCurves.smoothStep.transform(t);
    double lerp(double a, double b, double k) => a + (b - a) * k;
    if (toCenter >= fromCenter) {
      // Moving right: the right edge leads.
      return (lerp(from.$1, to.$1, trail), lerp(from.$2, to.$2, lead));
    }
    return (lerp(from.$1, to.$1, lead), lerp(from.$2, to.$2, trail));
  }

  Widget _tab(int i) {
    final item = widget.items[i];
    final selected = i == widget.currentIndex;
    final fg = selected ? widget.selectedColor : widget.color;
    return FxFocusableControl(
      enabled: true,
      onActivate: () => widget.onTap(i),
      builder: (context, showFocus) => Semantics(
        button: true,
        selected: selected,
        label: item.label,
        value: '${i + 1} / ${widget.items.length}',
        onTap: () => widget.onTap(i),
        child: FxFocusRing(
          visible: showFocus,
          color: widget.selectedColor,
          borderRadius: .circular(widget.borderRadius),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: () => widget.onTap(i),
            child: Padding(
              key: _tabKeys[i],
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ScaleTransition(
                      scale: selected
                          ? _pulse.drive(FxMotionSpecs.pulseScale)
                          : const AlwaysStoppedAnimation<double>(1),
                      child: IconTheme.merge(
                        data: IconThemeData(color: fg),
                        child: item.icon,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      item.label,
                      maxLines: 1,
                      style: TextStyle(color: fg, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.items.length;
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: .circular(widget.borderRadius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: widget.blur, sigmaY: widget.blur),
          child: Container(
            constraints: BoxConstraints(minHeight: widget.height),
            color: widget.tint,
            padding: const EdgeInsets.all(6),
            child: Stack(
              key: _stackKey,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ElasticPainter(
                      move: _move,
                      edges: () => _edges(_move.value, widget.currentIndex),
                      color: widget.indicatorColor,
                      radius: widget.borderRadius,
                    ),
                  ),
                ),
                // Tabs keep their natural widths, spread evenly; a bar too
                // narrow for them (large text) scales them down instead of
                // cutting labels off.
                LayoutBuilder(
                  builder: (context, constraints) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: constraints.maxWidth,
                        minHeight: widget.height - 12,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [for (var i = 0; i < n; i++) _tab(i)],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ElasticPainter extends CustomPainter {
  _ElasticPainter({
    required this.move,
    required this.edges,
    required this.color,
    required this.radius,
  }) : super(repaint: move);

  final Animation<double> move;
  final (double, double)? Function() edges;
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final e = edges();
    if (e == null) return;
    final rect = Rect.fromLTRB(e.$1, 0, e.$2, size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()..color = color,
    );
  }

  // Edges are measured at paint time, so always repaint on a new frame.
  @override
  bool shouldRepaint(_ElasticPainter oldDelegate) => true;
}
