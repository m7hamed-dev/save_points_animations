import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// A tappable header with a collapsible [body] that animates open/closed while
/// a chevron rotates. The header is keyboard-focusable; Enter / Space toggle it.
///
/// ```dart
/// FxExpandable(
///   header: const Text('Details'),
///   body: const Padding(padding: EdgeInsets.all(12), child: Text('…')),
/// );
/// ```
///
/// The body's height is always measured, so larger text or new content
/// resizes it. A collapsed body cannot take keyboard focus. Collapsing
/// mid-opening (or the reverse) continues from the current height.
///
/// Give the body its own, shorter fade with [fadeDuration], and stagger its
/// lines with [bodyBuilder], which receives the linear open progress:
///
/// ```dart
/// FxExpandable(
///   duration: const Duration(milliseconds: 460),
///   curve: FxCurves.glide,
///   fadeDuration: const Duration(milliseconds: 340),
///   header: const Text('Terms'),
///   body: const SizedBox.shrink(),
///   bodyBuilder: (context, progress, body) => Column(
///     children: [
///       for (var i = 0; i < 3; i++)
///         FadeTransition(
///           opacity: CurvedAnimation(
///             parent: progress,
///             curve: Interval(0.14 + i * 0.1, 0.8 + i * 0.1),
///           ),
///           child: Text('Line $i'),
///         ),
///     ],
///   ),
/// );
/// ```
class FxExpandable extends StatefulWidget {
  /// Creates an expandable section.
  ///
  /// ```dart
  /// FxExpandable(header: const Text('More'), body: const Text('…'));
  /// ```
  const FxExpandable({
    super.key,
    required this.header,
    required this.body,
    this.initiallyExpanded = false,
    this.duration = const Duration(milliseconds: 280),
    this.curve = Curves.easeInOut,
    this.chevronColor = const Color(0xFF888888),
    this.fadeDuration,
    this.bodyBuilder,
    this.expanded,
    this.onExpansionChanged,
  });

  /// The always-visible, tappable header.
  final Widget header;

  /// The collapsible content.
  final Widget body;

  /// Whether the body starts open. Ignored when [expanded] is set.
  final bool initiallyExpanded;

  /// When set, the app owns the open state: the header asks for a change
  /// through [onExpansionChanged] and the body animates whenever this value
  /// changes. `null` (the default) lets the header toggle it internally.
  final bool? expanded;

  /// Called with the requested state when the header is activated (by tap,
  /// Enter or Space).
  final ValueChanged<bool>? onExpansionChanged;

  /// How long the height (and the chevron's half turn) takes.
  final Duration duration;

  /// The easing of the height, the chevron and the fade.
  final Curve curve;

  /// The chevron's color (also the focus ring's).
  final Color chevronColor;

  /// When set, the body also fades in over this span from the start of the
  /// opening (and out over the same span at the end of the closing). It is
  /// capped at [duration]. `null` (the default) adds no fade.
  final Duration? fadeDuration;

  /// When set, builds the body from the linear open progress (`0 → 1` over
  /// [duration] while opening, `1 → 0` while closing) and [body], e.g. to
  /// stagger its lines. `null` (the default) shows [body] as is.
  final Widget Function(
    BuildContext context,
    Animation<double> progress,
    Widget body,
  )?
  bodyBuilder;

  @override
  State<FxExpandable> createState() => _FxExpandableState();
}

class _FxExpandableState extends State<FxExpandable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late CurvedAnimation _curved;
  CurvedAnimation? _fade;

  late bool _expanded = widget.expanded ?? widget.initiallyExpanded;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: _expanded ? 1 : 0,
    );
    _curved = CurvedAnimation(parent: _controller, curve: widget.curve);
    _syncFade();
  }

  /// (Re)creates the body fade for the current [FxExpandable.fadeDuration].
  void _syncFade() {
    _fade?.dispose();
    _fade = null;
    final fade = widget.fadeDuration;
    if (fade == null) return;
    final total = widget.duration.inMicroseconds;
    final end = total <= 0
        ? 1.0
        : (fade.inMicroseconds / total).clamp(0.0, 1.0);
    _fade = CurvedAnimation(
      parent: _controller,
      curve: end <= 0
          ? const Threshold(0)
          : Interval(0, end, curve: widget.curve),
    );
  }

  @override
  void didUpdateWidget(covariant FxExpandable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.duration != oldWidget.duration) {
      _controller.duration = widget.duration;
    }
    if (widget.curve != oldWidget.curve) {
      _curved.dispose();
      _curved = CurvedAnimation(parent: _controller, curve: widget.curve);
    }
    final expanded = widget.expanded;
    if (expanded != null && expanded != _expanded) _setExpanded(expanded);
    if (widget.fadeDuration != oldWidget.fadeDuration ||
        widget.duration != oldWidget.duration ||
        widget.curve != oldWidget.curve) {
      _syncFade();
    }
  }

  void _toggle() {
    final next = !_expanded;
    widget.onExpansionChanged?.call(next);
    // Controlled: wait for the app to pass the new [FxExpandable.expanded].
    if (widget.expanded != null) return;
    _setExpanded(next);
  }

  void _setExpanded(bool value) {
    setState(() => _expanded = value);
    // From the current height either way, so a reversal mid-way is smooth.
    if (_expanded) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _fade?.dispose();
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  Widget _body(BuildContext context) {
    final builder = widget.bodyBuilder;
    Widget body = builder == null
        ? widget.body
        : builder(context, _controller.view, widget.body);
    final fade = _fade;
    if (fade != null) body = FadeTransition(opacity: fade, child: body);
    return body;
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            enabled: true,
            expanded: _expanded,
            // Enter / Space toggle the header when it has keyboard focus.
            child: FxFocusableControl(
              enabled: true,
              onActivate: _toggle,
              builder: (context, showFocus) => FxFocusRing(
                visible: showFocus,
                color: widget.chevronColor,
                borderRadius: .circular(6),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggle,
                  child: Row(
                    children: [
                      Expanded(child: widget.header),
                      RotationTransition(
                        turns: Tween<double>(
                          begin: 0,
                          end: 0.5,
                        ).animate(_curved),
                        child: CustomPaint(
                          size: const Size(14, 14),
                          painter: _ChevronPainter(widget.chevronColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizeTransition(
            sizeFactor: _curved,
            alignment: Alignment.topCenter,
            // A collapsed (or collapsing) body is clipped away: keep keyboard
            // focus out of it.
            child: ExcludeFocus(excluding: !_expanded, child: _body(context)),
          ),
        ],
      ),
    );
  }
}

class _ChevronPainter extends CustomPainter {
  _ChevronPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(size.width * 0.2, size.height * 0.38)
      ..lineTo(size.width * 0.5, size.height * 0.66)
      ..lineTo(size.width * 0.8, size.height * 0.38);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) => oldDelegate.color != color;
}
