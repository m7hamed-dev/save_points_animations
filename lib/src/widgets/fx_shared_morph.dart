import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// A card that opens **in place** into its own detail view: the card's own
/// box grows from its resting rect to fill the space this widget is given,
/// with no second copy flying above it (unlike a route `Hero`).
///
/// Fill a bounded area with it (e.g. `Positioned.fill` or `Expanded`). While
/// closed the card rests at [collapsedWidthFactor] × [collapsedHeightFactor]
/// of that area, placed by [collapsedAlignment]. [expanded] is app-owned:
/// a tap, Enter / Space, Escape or the system back button only *request* a
/// change through [onExpandedChanged].
///
/// The box (position, size and corner radius) moves over [duration]; the
/// content is laid out again inside the current box every frame, pinned to
/// its top-start corner, so text keeps its size and is never stretched.
/// [details] rise in 15 px and fade in from [detailsDelay] for
/// [detailsDuration]; until the card opens they are hidden from focus and
/// from screen readers. Once open, the content scrolls if it doesn't fit.
///
/// Toggling mid-flight reverses from the current size, taking time in
/// proportion to the distance left. While open, the system back button
/// closes the card instead of the page. Under reduced motion the card
/// changes size at once and its content fades lightly.
///
/// ```dart
/// FxSharedMorph(
///   expanded: _open,
///   onExpandedChanged: (open) => setState(() => _open = open),
///   builder: (context, t) => Row(children: [
///     const Text('20% off'),
///     Transform.rotate(angle: t * math.pi, child: const Icon(Icons.expand_more)),
///   ]),
///   details: const Text('Save SAR 50 with SAVE20'),
/// );
/// ```
class FxSharedMorph extends StatefulWidget {
  /// Creates an in-place expanding card.
  const FxSharedMorph({
    super.key,
    required this.expanded,
    required this.builder,
    this.details,
    this.onExpandedChanged,
    this.onAnimationEnd,
    this.collapsedWidthFactor = 0.88,
    this.collapsedHeightFactor = 0.56,
    this.collapsedAlignment = Alignment.center,
    this.collapsedRadius = 24,
    this.expandedRadius = 0,
    this.color = const Color(0xFFFFFFFF),
    this.shadowColor,
    this.padding = const EdgeInsetsDirectional.all(20),
    this.duration = const Duration(milliseconds: 540),
    this.detailsDelay = const Duration(milliseconds: 130),
    this.detailsDuration = const Duration(milliseconds: 250),
    this.curve = FxCurves.glide,
    this.semanticLabel,
  });

  /// Whether the card is open.
  final bool expanded;

  /// Builds the always-visible content. `progress` is the eased open
  /// progress, 0 (closed) → 1 (open) — handy for turning an arrow.
  final Widget Function(BuildContext context, double progress) builder;

  /// Content revealed below the header once the card opens.
  final Widget? details;

  /// Asks the app to open (`true`) or close (`false`) the card.
  final ValueChanged<bool>? onExpandedChanged;

  /// Called when a move finishes: `true` once fully open, `false` once fully
  /// closed. Separate from [onExpandedChanged], which fires at the request.
  final ValueChanged<bool>? onAnimationEnd;

  /// The closed card's width, as a fraction of the area's width.
  final double collapsedWidthFactor;

  /// The closed card's height, as a fraction of the area's height.
  final double collapsedHeightFactor;

  /// Where the closed card sits in the area.
  final AlignmentGeometry collapsedAlignment;

  /// Corner radius while closed.
  final double collapsedRadius;

  /// Corner radius once open.
  final double expandedRadius;

  /// The card's background.
  final Color color;

  /// When set, the card casts a shadow of this color that deepens as it
  /// opens. Leave null for no shadow (e.g. in dark themes).
  final Color? shadowColor;

  /// Padding around the content, inside the card.
  final EdgeInsetsGeometry padding;

  /// How long opening (or closing) takes.
  final Duration duration;

  /// When [details] start to appear after opening begins.
  final Duration detailsDelay;

  /// How long [details] take to appear.
  final Duration detailsDuration;

  /// The easing of every part of the move.
  final Curve curve;

  /// Screen-reader label for the card.
  final String? semanticLabel;

  @override
  State<FxSharedMorph> createState() => _FxSharedMorphState();
}

class _FxSharedMorphState extends State<FxSharedMorph>
    with TickerProviderStateMixin, FxMotionAware {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.expanded ? 1 : 0,
  )..addStatusListener(_onStatus);

  // A light content fade used under reduced motion; rests at 1.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    value: 1,
  );

  final ScrollController _scroll = ScrollController();

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) widget.onAnimationEnd?.call(true);
    if (status == AnimationStatus.dismissed) {
      widget.onAnimationEnd?.call(false);
    }
  }

  @override
  void didUpdateWidget(FxSharedMorph oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (oldWidget.expanded == widget.expanded) return;
    if (!widget.expanded && _scroll.hasClients) _scroll.jumpTo(0);
    if (reduceMotion) {
      _controller.value = widget.expanded ? 1 : 0;
      _fade.forward(from: 0);
    } else if (widget.expanded) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _fade.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _request(bool open) => widget.onExpandedChanged?.call(open);

  double _detailsProgress(double v) {
    final total = widget.duration.inMicroseconds;
    if (total <= 0) return v;
    final begin = (widget.detailsDelay.inMicroseconds / total).clamp(0.0, 1.0);
    final end =
        ((widget.detailsDelay + widget.detailsDuration).inMicroseconds / total)
            .clamp(begin, 1.0);
    if (end <= begin) return v >= begin ? 1 : 0;
    return Interval(begin, end, curve: widget.curve).transform(v);
  }

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final card = FxFocusableControl(
      enabled: widget.onExpandedChanged != null,
      onActivate: () => _request(!widget.expanded),
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      actions: <Type, Action<Intent>>{
        DismissIntent: CallbackAction<DismissIntent>(
          onInvoke: (_) {
            if (widget.expanded) _request(false);
            return null;
          },
        ),
      },
      builder: (context, showFocus) => AnimatedBuilder(
        animation: Listenable.merge([_controller, _fade]),
        builder: (context, _) => _buildFrame(context, direction, showFocus),
      ),
    );
    return PopScope(
      canPop: !widget.expanded,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && widget.expanded) _request(false);
      },
      child: card,
    );
  }

  Widget _buildFrame(
    BuildContext context,
    TextDirection direction,
    bool showFocus,
  ) {
    final v = _controller.value;
    final t = widget.curve.transform(v);
    final dt = _detailsProgress(v);
    final open = widget.expanded && v >= 1;
    final radius = BorderRadius.circular(
      Tween<double>(
        begin: widget.collapsedRadius,
        end: widget.expandedRadius,
      ).transform(t).clamp(0.0, double.infinity),
    );
    final details = widget.details;
    final content = Padding(
      padding: widget.padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.builder(context, t),
          if (details != null)
            ExcludeFocus(
              excluding: !widget.expanded,
              child: ExcludeSemantics(
                excluding: dt <= 0 || !widget.expanded,
                child: Opacity(
                  opacity: dt.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, 15 * (1 - dt)),
                    child: details,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    final shadow = widget.shadowColor;
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = Offset.zero & constraints.biggest;
        final closed = widget.collapsedAlignment
            .resolve(direction)
            .inscribe(
              Size(
                area.width * widget.collapsedWidthFactor,
                area.height * widget.collapsedHeightFactor,
              ),
              area,
            );
        final rect = Rect.lerp(closed, area, t)!;
        return Stack(
          children: [
            Positioned.fromRect(
              rect: rect,
              child: Semantics(
                container: true,
                button: true,
                expanded: widget.expanded,
                label: widget.semanticLabel,
                onTap: widget.onExpandedChanged == null
                    ? null
                    : () => _request(!widget.expanded),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: widget.onExpandedChanged == null
                      ? null
                      : () => _request(!widget.expanded),
                  child: FxFocusRing(
                    visible: showFocus,
                    color: shadow ?? const Color(0xFF6A5AE0),
                    borderRadius: radius,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.color,
                        borderRadius: radius,
                        boxShadow: shadow == null
                            ? null
                            : [
                                BoxShadow(
                                  color: shadow,
                                  blurRadius: 10 + 14 * t,
                                  offset: Offset(0, 3 + 7 * t),
                                ),
                              ],
                      ),
                      child: ClipRRect(
                        borderRadius: radius,
                        child: Opacity(
                          opacity: _fade.value,
                          child: SingleChildScrollView(
                            controller: _scroll,
                            physics: open
                                ? const ClampingScrollPhysics()
                                : const NeverScrollableScrollPhysics(),
                            child: content,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
