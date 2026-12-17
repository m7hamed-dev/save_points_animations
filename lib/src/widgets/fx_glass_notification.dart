import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/core/fx_curves.dart';
import 'package:save_points_animations/src/core/fx_motion.dart';
import 'package:save_points_animations/src/widgets/fx_focusable.dart';
import 'package:save_points_animations/src/widgets/fx_glass_card.dart';

/// A floating frosted-glass notification over [child], at the top, that
/// drops in with a small bounce and is dismissed by its close button, by
/// swiping it up, by Escape, or after [autoDismiss].
///
/// The app owns which notification shows: pass it as [notification] (give
/// each one a distinct [Key]) and set it to `null` from [onDismissed].
///
/// - **Entrance (685 ms).** It starts 115 % of its own height above its
///   place at 0.90 scale, overshoots 10 px below its place (reaching full
///   scale) at 55 %, bounces back to 3 px above at 80 %, and settles.
/// - **Swipe.** Upward drags follow the finger 1:1; downward drags resist
///   (×0.3). Released more than [dismissDistance] up, it leaves upward by
///   115 % of its height in 350 ms ([FxCurves.glide]); otherwise it springs
///   back in 350 ms ([FxCurves.springBack]).
/// - **Only the newest.** A notification with a new key replaces the
///   current one: the old one leaves upward (350 ms) while the new one
///   enters. Notifications never stack.
///
/// It reads its text once through a live region and never takes focus.
/// [autoDismiss] waits while a finger or the keyboard focus is on it. Under
/// reduced motion it fades in and out over 150 ms, with no overshoot.
///
/// ```dart
/// FxGlassNotification(
///   notification: _notice == null
///       ? null
///       : Text(_notice!, key: ValueKey(_noticeId)),
///   onDismissed: () => setState(() => _notice = null),
///   child: walletScreen,
/// );
/// ```
class FxGlassNotification extends StatefulWidget {
  /// Creates a host for one floating glass notification over [child].
  ///
  /// ```dart
  /// FxGlassNotification(notification: note, onDismissed: clear, child: page);
  /// ```
  const FxGlassNotification({
    super.key,
    required this.child,
    this.notification,
    this.onDismissed,
    this.dismissDistance = 25,
    this.autoDismiss = const Duration(milliseconds: 4000),
    this.closeLabel = 'Dismiss',
    this.tint = const Color(0xCCFFFFFF),
    this.borderColor = const Color(0x55FFFFFF),
    this.closeColor = const Color(0xFF3A3A3A),
    this.blur = 14,
    this.borderRadius = 20,
    this.margin = const EdgeInsets.fromLTRB(12, 12, 12, 0),
  });

  /// The content under the notification.
  final Widget child;

  /// The current notification's content, or `null` for none. A widget with a
  /// different key (or type) is a new notification and replaces the current
  /// one; the same key updates it in place.
  final Widget? notification;

  /// Called once the user (or [autoDismiss]) dismissed the current
  /// notification; it is already leaving. Clear [notification] here.
  final VoidCallback? onDismissed;

  /// How far up (logical pixels) a swipe must go to dismiss on release.
  final double dismissDistance;

  /// Dismisses the notification after this long. `null` keeps it until the
  /// user dismisses it.
  final Duration? autoDismiss;

  /// The screen-reader label of the close button.
  final String closeLabel;

  /// The glass color (about 80 % opaque so text stays legible over anything).
  final Color tint;

  /// The glass edge color.
  final Color borderColor;

  /// The close button's color.
  final Color closeColor;

  /// The blur of what is behind the notification, inside its bounds only.
  final double blur;

  /// The corner radius.
  final double borderRadius;

  /// Space around the notification.
  final EdgeInsetsGeometry margin;

  /// How long the entrance takes.
  static const Duration enterDuration = Duration(milliseconds: 685);

  /// How long leaving or springing back takes.
  static const Duration exitDuration = Duration(milliseconds: 350);

  @override
  State<FxGlassNotification> createState() => _FxGlassNotificationState();
}

enum _Phase { entering, resting, dragging, returning, exiting }

class _Entry {
  _Entry(this.content, this.controller);

  Widget content;
  final AnimationController controller;
  final ValueNotifier<double> drag = ValueNotifier<double>(0);
  final GlobalKey boxKey = GlobalKey();
  _Phase phase = _Phase.entering;

  // Where the current return / exit started.
  double startFrac = 0;
  double startPx = 0;
  double startScale = 1;
  double dragRaw = 0;
}

class _Visual {
  const _Visual(this.frac, this.px, this.scale, this.opacity);

  final double frac;
  final double px;
  final double scale;
  final double opacity;
}

class _FxGlassNotificationState extends State<FxGlassNotification>
    with TickerProviderStateMixin {
  static const _lightFade = Duration(milliseconds: 150);
  static const _rise = 1.15;

  final List<_Entry> _entries = <_Entry>[];
  _Entry? _current;
  Widget? _lastDismissed;
  Timer? _autoTimer;
  bool _held = false;
  bool _focused = false;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    final n = widget.notification;
    if (n != null) _show(n);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = fxReduceMotion(context);
  }

  @override
  void didUpdateWidget(FxGlassNotification oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.notification;
    if (next == null) {
      _lastDismissed = null;
      final current = _current;
      if (current != null) _exit(current);
      return;
    }
    final last = _lastDismissed;
    if (last != null && Widget.canUpdate(last, next)) return;
    _lastDismissed = null;
    final current = _current;
    if (current != null && Widget.canUpdate(current.content, next)) {
      current.content = next;
      return;
    }
    if (current != null) _exit(current);
    _show(next);
  }

  void _show(Widget content) {
    final controller = AnimationController(
      vsync: this,
      duration: _reduced ? _lightFade : FxGlassNotification.enterDuration,
    );
    final entry = _Entry(content, controller);
    controller.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      _onPhaseDone(entry);
    });
    _entries.add(entry);
    _current = entry;
    controller.forward();
    _restartAutoDismiss();
  }

  void _onPhaseDone(_Entry entry) {
    switch (entry.phase) {
      case _Phase.entering:
      case _Phase.returning:
        entry
          ..phase = _Phase.resting
          ..drag.value = 0;
      case _Phase.exiting:
        if (!mounted) return;
        setState(() => _entries.remove(entry));
        // Disposed after this frame, not from inside the controller's own
        // status callback.
        _pendingRetire.add(entry);
        SchedulerBinding.instance.addPostFrameCallback((_) => _retireAll());
      case _Phase.resting:
      case _Phase.dragging:
        break;
    }
  }

  final List<_Entry> _pendingRetire = <_Entry>[];

  void _retireAll() {
    for (final e in _pendingRetire) {
      e.controller.dispose();
      e.drag.dispose();
    }
    _pendingRetire.clear();
  }

  _Visual _visual(_Entry e) {
    final t = e.controller.value;
    final reduced = _reduced;
    switch (e.phase) {
      case _Phase.entering:
        if (reduced) {
          return _Visual(0, 0, 1, FxCurves.smoothStep.transform(t));
        }
        final a = FxCurves.glide.transform((t / 0.55).clamp(0.0, 1.0));
        double px;
        if (t <= 0.55) {
          px = 10 * a;
        } else if (t <= 0.8) {
          px = 10 - 13 * FxCurves.smoothStep.transform((t - 0.55) / 0.25);
        } else {
          px = -3 + 3 * FxCurves.smoothStep.transform((t - 0.8) / 0.2);
        }
        return _Visual(-_rise * (1 - a), px, 0.9 + 0.1 * a, 1);
      case _Phase.resting:
        return const _Visual(0, 0, 1, 1);
      case _Phase.dragging:
        return _Visual(0, e.drag.value, 1, 1);
      case _Phase.returning:
        final curve = reduced ? FxCurves.smoothStep : FxCurves.springBack;
        return _Visual(0, e.startPx * (1 - curve.transform(t)), 1, 1);
      case _Phase.exiting:
        if (reduced) {
          return _Visual(
            e.startFrac,
            e.startPx,
            e.startScale,
            1 - FxCurves.smoothStep.transform(t),
          );
        }
        final g = FxCurves.glide.transform(t);
        return _Visual(e.startFrac - _rise * g, e.startPx, e.startScale, 1);
    }
  }

  double _heightOf(_Entry e) {
    final box = e.boxKey.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.height : 0;
  }

  void _exit(_Entry e) {
    if (e.phase == _Phase.exiting) return;
    final v = _visual(e);
    e
      ..startFrac = v.frac
      ..startPx = v.px
      ..startScale = v.scale
      ..phase = _Phase.exiting;
    if (identical(_current, e)) {
      _current = null;
      _autoTimer?.cancel();
    }
    e.controller
      ..duration = _reduced ? _lightFade : FxGlassNotification.exitDuration
      ..forward(from: 0);
    if (mounted) setState(() {});
  }

  /// The user (or the timer) dismissed [e].
  void _dismiss(_Entry e) {
    if (!identical(_current, e)) return;
    _lastDismissed = e.content;
    _exit(e);
    widget.onDismissed?.call();
  }

  void _restartAutoDismiss() {
    _autoTimer?.cancel();
    final delay = widget.autoDismiss;
    final current = _current;
    if (delay == null || current == null || _held || _focused) return;
    _autoTimer = Timer(delay, () {
      if (mounted && identical(_current, current)) _dismiss(current);
    });
  }

  void _hold(bool held) {
    _held = held;
    if (held) {
      _autoTimer?.cancel();
    } else {
      _restartAutoDismiss();
    }
  }

  void _onFocus(bool focused) {
    _focused = focused;
    if (focused) {
      _autoTimer?.cancel();
    } else {
      _restartAutoDismiss();
    }
  }

  void _dragStart(_Entry e) {
    if (!identical(_current, e)) return;
    final v = _visual(e);
    final start = v.frac * _heightOf(e) + v.px;
    e.controller.stop();
    e
      ..phase = _Phase.dragging
      ..dragRaw = start
      ..drag.value = start;
    setState(() {});
  }

  void _dragUpdate(_Entry e, double dy) {
    if (e.phase != _Phase.dragging) return;
    e.dragRaw += dy;
    final raw = e.dragRaw;
    // Up follows the finger; down resists.
    e.drag.value = raw < 0 ? raw : raw * 0.3;
  }

  void _dragEnd(_Entry e) {
    if (e.phase != _Phase.dragging) return;
    if (-e.drag.value > widget.dismissDistance) {
      _dismiss(e);
      return;
    }
    e
      ..startPx = e.drag.value
      ..phase = _Phase.returning;
    e.controller
      ..duration = _reduced ? _lightFade : FxGlassNotification.exitDuration
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _pendingRetire.addAll(_entries);
    _entries.clear();
    _retireAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        for (final e in _entries)
          Positioned(
            key: ObjectKey(e),
            top: 0,
            left: 0,
            right: 0,
            child: Padding(padding: widget.margin, child: _entry(e)),
          ),
      ],
    );
  }

  Widget _entry(_Entry e) {
    final current = identical(_current, e);
    final card = KeyedSubtree(
      key: e.boxKey,
      child: FxGlassCard(
        blur: widget.blur,
        tint: widget.tint,
        borderColor: widget.borderColor,
        borderRadius: widget.borderRadius,
        sheen: false,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                liveRegion: current,
                child: e.content,
              ),
            ),
            const SizedBox(width: 8),
            _closeButton(e),
          ],
        ),
      ),
    );
    Widget interactive = Listener(
      onPointerDown: (_) => current ? _hold(true) : null,
      onPointerUp: (_) => current ? _hold(false) : null,
      onPointerCancel: (_) => current ? _hold(false) : null,
      child: GestureDetector(
        onVerticalDragStart: (_) => _dragStart(e),
        onVerticalDragUpdate: (d) => _dragUpdate(e, d.delta.dy),
        onVerticalDragEnd: (_) => _dragEnd(e),
        onVerticalDragCancel: () => _dragEnd(e),
        child: CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.escape): () => _dismiss(e),
          },
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: current ? _onFocus : null,
            child: card,
          ),
        ),
      ),
    );
    if (!current) {
      interactive = IgnorePointer(child: ExcludeSemantics(child: interactive));
    }
    return AnimatedBuilder(
      animation: Listenable.merge([e.controller, e.drag]),
      child: interactive,
      builder: (context, child) {
        final v = _visual(e);
        Widget result = Transform.translate(
          offset: Offset(0, v.px),
          child: Transform.scale(scale: v.scale, child: child),
        );
        if (v.frac != 0) {
          result = FractionalTranslation(
            translation: Offset(0, v.frac),
            child: result,
          );
        }
        if (v.opacity < 1) {
          result = Opacity(opacity: v.opacity.clamp(0.0, 1.0), child: result);
        }
        return result;
      },
    );
  }

  Widget _closeButton(_Entry e) {
    return Semantics(
      container: true,
      button: true,
      label: widget.closeLabel,
      child: FxFocusableControl(
        enabled: true,
        onActivate: () => _dismiss(e),
        builder: (context, showFocus) => FxFocusRing(
          visible: showFocus,
          color: widget.closeColor,
          borderRadius: BorderRadius.circular(16),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _dismiss(e),
            child: SizedBox.square(
              dimension: 40,
              child: Center(
                child: CustomPaint(
                  size: const Size.square(12),
                  painter: _ClosePainter(widget.closeColor),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClosePainter extends CustomPainter {
  _ClosePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset.zero, Offset(size.width, size.height), paint)
      ..drawLine(Offset(size.width, 0), Offset(0, size.height), paint);
  }

  @override
  bool shouldRepaint(_ClosePainter oldDelegate) => oldDelegate.color != color;
}
