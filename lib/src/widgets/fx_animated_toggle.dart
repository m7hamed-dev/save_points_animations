import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:save_points_animations/src/widgets/fx_focusable.dart';

/// A custom animated switch — the thumb slides and the track colour morphs.
/// It is keyboard-focusable; Enter / Space flip it.
///
/// ```dart
/// FxAnimatedToggle(value: on, onChanged: (v) => setState(() => on = v));
/// ```
class FxAnimatedToggle extends StatelessWidget {
  const FxAnimatedToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 52,
    this.height = 30,
    this.activeColor = const Color(0xFF448AFF),
    this.inactiveColor = const Color(0xFFBDBDBD),
    this.thumbColor = const Color(0xFFFFFFFF),
    this.duration = const Duration(milliseconds: 220),
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final double width;
  final double height;
  final Color activeColor;
  final Color inactiveColor;
  final Color thumbColor;
  final Duration duration;

  void _toggle() {
    HapticFeedback.lightImpact();
    onChanged(!value);
  }

  @override
  Widget build(BuildContext context) {
    final inset = height * 0.12;
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      enabled: true,
      toggled: value,
      // Enter / Space flip the switch when it has keyboard focus.
      child: FxFocusableControl(
        enabled: true,
        onActivate: _toggle,
        builder: (context, showFocus) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggle,
          child: FxFocusRing(
            visible: showFocus,
            color: activeColor,
            borderRadius: .circular(height / 2),
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOut,
              width: width,
              height: height,
              padding: EdgeInsets.all(inset),
              decoration: BoxDecoration(
                color: value ? activeColor : inactiveColor,
                borderRadius: .circular(height / 2),
              ),
              child: AnimatedAlign(
                duration: duration,
                curve: Curves.easeOut,
                // "On" sits at the end side, mirrored under RTL like Switch.
                alignment: value == rtl
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Container(
                  width: height - inset * 2,
                  height: height - inset * 2,
                  decoration: BoxDecoration(
                    color: thumbColor,
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(color: Color(0x33000000), blurRadius: 3),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
