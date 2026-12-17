import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// Opens and closes an [FxCircularMenu] from code, via
/// [FxCircularMenu.controller].
///
/// ```dart
/// final menu = FxCircularMenuController();
/// FxCircularMenu(controller: menu, icon: plus, children: actions);
/// menu.close(); // e.g. after an action ran
/// ```
class FxCircularMenuController {
  _FxCircularMenuState? _state;

  /// Whether the menu is open (or opening).
  bool get isOpen => _state?._open ?? false;

  /// Fans the items out.
  void open() => _state?._setOpen(true);

  /// Folds the items back into the button.
  void close() => _state?._setOpen(false);

  /// Opens a closed menu or closes an open one.
  void toggle() => _state?._setOpen(!isOpen);
}

/// A main button that fans its [children] out along an arc when tapped — a
/// radial action menu.
///
/// The menu lays out at the size of its button; the open items are painted
/// and hit-tested outside it. Give it room so the fan stays inside its
/// ancestors' bounds (e.g. place it in a `Stack` or a padded area), since a
/// parent only passes taps to positions within its own size.
///
/// The button is focusable: Enter / Space toggles the menu, opening it from
/// the keyboard moves focus to the first item, and Escape closes it and
/// returns focus to the button. Closed items take no taps, focus or
/// screen-reader attention. With [stagger] and [closeStagger] the items
/// open one after another and close in reverse order.
///
/// ```dart
/// FxCircularMenu(icon: const Icon(Icons.add), children: [a, b, c]);
/// ```
class FxCircularMenu extends StatefulWidget {
  const FxCircularMenu({
    super.key,
    required this.icon,
    required this.children,
    this.radius = 90,
    this.startAngle = math.pi,
    this.sweepAngle = math.pi / 2,
    this.backgroundColor = const Color(0xFF448AFF),
    this.size = 56,
    this.duration = const Duration(milliseconds: 340),
    this.itemDuration,
    this.closeDuration,
    this.stagger = Duration.zero,
    this.closeStagger = Duration.zero,
    this.itemStartScale = 0,
    this.itemCurve = Curves.easeOutBack,
    this.iconCurve = Curves.linear,
    this.closeOnTapOutside = false,
    this.controller,
    this.semanticsLabel = 'Menu',
  });

  final Widget icon;
  final List<Widget> children;
  final double radius;

  /// Where the arc begins, in radians (default points left).
  final double startAngle;

  /// How far the arc spans, in radians (default a quarter turn).
  final double sweepAngle;
  final Color backgroundColor;
  final double size;

  /// How long the button's icon takes to turn (135°) — and, unless
  /// [itemDuration] / [closeDuration] say otherwise, each item's move.
  final Duration duration;

  /// How long each item takes to fan out. Null (the default) uses
  /// [duration].
  ///
  /// ```dart
  /// FxCircularMenu(
  ///   itemDuration: const Duration(milliseconds: 490),
  ///   icon: plus,
  ///   children: actions,
  /// );
  /// ```
  final Duration? itemDuration;

  /// How long each item takes to fold back in. Null (the default) uses
  /// [duration].
  ///
  /// ```dart
  /// FxCircularMenu(
  ///   closeDuration: const Duration(milliseconds: 235),
  ///   icon: plus,
  ///   children: actions,
  /// );
  /// ```
  final Duration? closeDuration;

  /// The delay between one item starting to fan out and the next (default
  /// none: all at once).
  ///
  /// ```dart
  /// FxCircularMenu(
  ///   stagger: const Duration(milliseconds: 55),
  ///   icon: plus,
  ///   children: actions,
  /// );
  /// ```
  final Duration stagger;

  /// The delay between items folding back in, last item first (default
  /// none: all at once).
  ///
  /// ```dart
  /// FxCircularMenu(
  ///   closeStagger: const Duration(milliseconds: 25),
  ///   icon: plus,
  ///   children: actions,
  /// );
  /// ```
  final Duration closeStagger;

  /// The scale an item grows from as it fans out (default 0).
  ///
  /// ```dart
  /// FxCircularMenu(itemStartScale: 0.3, icon: plus, children: actions);
  /// ```
  final double itemStartScale;

  /// The easing of each item's move out and back (default
  /// [Curves.easeOutBack]).
  ///
  /// ```dart
  /// FxCircularMenu(itemCurve: FxCurves.springBack, icon: plus, children: a);
  /// ```
  final Curve itemCurve;

  /// The easing of the button icon's 135° turn (default [Curves.linear]).
  /// With [closeDuration] set, the icon also turns back in that time.
  ///
  /// ```dart
  /// FxCircularMenu(iconCurve: FxCurves.glide, icon: plus, children: actions);
  /// ```
  final Curve iconCurve;

  /// Whether a tap outside the button and its items closes the menu
  /// (default false).
  ///
  /// ```dart
  /// FxCircularMenu(closeOnTapOutside: true, icon: plus, children: actions);
  /// ```
  final bool closeOnTapOutside;

  /// Opens and closes the menu from code, for example after an item ran.
  ///
  /// ```dart
  /// FxCircularMenu(controller: menu, icon: plus, children: actions);
  /// ```
  final FxCircularMenuController? controller;

  /// What a screen reader calls the button (default 'Menu').
  ///
  /// ```dart
  /// FxCircularMenu(semanticsLabel: 'Quick actions', icon: plus, children: a);
  /// ```
  final String semanticsLabel;

  @override
  State<FxCircularMenu> createState() => _FxCircularMenuState();
}

class _FxCircularMenuState extends State<FxCircularMenu>
    with TickerProviderStateMixin, FxMotionAware {
  /// Turns the button's icon.
  late final AnimationController _controller;

  /// One per item: 0 folded in, 1 fanned out.
  final List<AnimationController> _items = [];
  final List<FocusNode> _itemNodes = [];
  final List<Timer> _timers = [];
  final FocusNode _centerNode = FocusNode(debugLabel: 'FxCircularMenu');
  final Object _tapGroup = Object();
  bool _open = false;
  bool _highlight = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      reverseDuration: widget.closeDuration,
    );
    _syncItems();
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(covariant FxCircularMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    _controller.reverseDuration = widget.closeDuration;
    _syncItems();
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
  }

  /// One controller and focus node per child, with the current durations.
  void _syncItems() {
    while (_items.length > widget.children.length) {
      _items.removeLast().dispose();
      _itemNodes.removeLast().dispose();
    }
    while (_items.length < widget.children.length) {
      _items.add(AnimationController(vsync: this, value: _open ? 1 : 0));
      _itemNodes.add(FocusNode(skipTraversal: true, canRequestFocus: false));
    }
    for (final item in _items) {
      item
        ..duration = widget.itemDuration ?? widget.duration
        ..reverseDuration = widget.closeDuration ?? widget.duration;
    }
  }

  void _toggle() => _setOpen(!_open);

  void _setOpen(bool open) {
    if (!mounted) return;
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    final wasFocused = _centerNode.hasFocus;
    setState(() => _open = open);
    if (reduceMotion) {
      _controller.value = open ? 1 : 0;
      for (final item in _items) {
        item.value = open ? 1 : 0;
      }
    } else {
      open ? _controller.forward() : _controller.reverse();
      final n = _items.length;
      final gap = open ? widget.stagger : widget.closeStagger;
      for (var i = 0; i < n; i++) {
        final item = _items[i];
        void run() => open ? item.forward() : item.reverse();
        // Open in order, close last item first.
        final delay = gap * (open ? i : n - 1 - i);
        if (delay == Duration.zero) {
          run();
        } else {
          _timers.add(Timer(delay, run));
        }
      }
    }
    if (open && wasFocused && _itemNodes.isNotEmpty) {
      // Opened from the keyboard: move focus to the first item.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_open) return;
        for (final node in _itemNodes.first.descendants) {
          if (node.canRequestFocus && !node.skipTraversal) {
            node.requestFocus();
            break;
          }
        }
      });
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_open &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _setOpen(false);
      _centerNode.requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    for (final t in _timers) {
      t.cancel();
    }
    for (final item in _items) {
      item.dispose();
    }
    for (final node in _itemNodes) {
      node.dispose();
    }
    _centerNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  Widget _tapRegion(Widget child) => widget.closeOnTapOutside
      ? TapRegion(
          groupId: _tapGroup,
          onTapOutside: (_) {
            if (_open) _setOpen(false);
          },
          child: child,
        )
      : child;

  @override
  Widget build(BuildContext context) {
    final n = widget.children.length;
    // Its own repaint boundary; also hit-tests the fanned-out items, which sit
    // outside the button-sized bounds.
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: _FanStack(
        children: [
          for (var i = 0; i < n; i++) _item(i, n),
          _tapRegion(
            Semantics(
              button: true,
              expanded: _open,
              label: widget.semanticsLabel,
              child: FocusableActionDetector(
                focusNode: _centerNode,
                shortcuts: fxActivateShortcuts,
                actions: {
                  ActivateIntent: CallbackAction<ActivateIntent>(
                    onInvoke: (_) {
                      _toggle();
                      return null;
                    },
                  ),
                },
                onShowFocusHighlight: (v) {
                  if (v != _highlight) setState(() => _highlight = v);
                },
                child: GestureDetector(
                  onTap: _toggle,
                  child: FxFocusRing(
                    visible: _highlight,
                    color: widget.backgroundColor,
                    circle: true,
                    child: Container(
                      width: widget.size,
                      height: widget.size,
                      decoration: BoxDecoration(
                        color: widget.backgroundColor,
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(color: Color(0x33000000), blurRadius: 8),
                        ],
                      ),
                      child: Center(
                        child: RotationTransition(
                          turns: _controller.drive(
                            Tween<double>(
                              begin: 0,
                              end: 0.375,
                            ).chain(CurveTween(curve: widget.iconCurve)),
                          ),
                          child: widget.icon,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _item(int i, int n) {
    final angle = n == 1
        ? widget.startAngle + widget.sweepAngle / 2
        : widget.startAngle + widget.sweepAngle * (i / (n - 1));
    final item = _items[i];
    final start = widget.itemStartScale;
    return AnimatedBuilder(
      animation: item,
      builder: (context, child) {
        final v = widget.itemCurve.transform(item.value);
        final r = widget.radius * v;
        return Transform.translate(
          offset: Offset(math.cos(angle) * r, math.sin(angle) * r),
          child: Opacity(
            opacity: item.value.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: (start + (1 - start) * v).clamp(0.0, 1.2),
              child: child,
            ),
          ),
        );
      },
      child: _tapRegion(
        IgnorePointer(
          ignoring: !_open,
          child: ExcludeFocus(
            excluding: !_open,
            child: ExcludeSemantics(
              excluding: !_open,
              child: Focus(focusNode: _itemNodes[i], child: widget.children[i]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A centered, unclipped [Stack] that is its own repaint boundary and passes
/// taps to children painted outside its bounds (the open menu items).
class _FanStack extends Stack {
  const _FanStack({required super.children})
    : super(alignment: Alignment.center, clipBehavior: Clip.none);

  @override
  RenderStack createRenderObject(BuildContext context) => _RenderFanStack(
    alignment: alignment,
    textDirection: textDirection ?? Directionality.maybeOf(context),
    fit: fit,
    clipBehavior: clipBehavior,
  );
}

class _RenderFanStack extends RenderStack {
  _RenderFanStack({
    super.alignment,
    super.textDirection,
    super.fit,
    super.clipBehavior,
  });

  @override
  bool get isRepaintBoundary => true;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // Unlike RenderBox.hitTest, don't stop at our own size: the items are
    // translated out of it.
    if (hitTestChildren(result, position: position) || hitTestSelf(position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}
