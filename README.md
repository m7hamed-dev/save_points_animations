<div align="center">

# Save Points Animations

### A fluent, extensible animation framework for Flutter — animate **any** widget with chainable extension methods, backed by a single-controller engine.

[![Pub Version](https://img.shields.io/pub/v/save_points_animations?style=flat-square&logo=dart&color=0175C2)](https://pub.dev/packages/save_points_animations)
[![Flutter](https://img.shields.io/badge/Flutter-3.44.2+-02569B?style=flat-square&logo=flutter)](https://flutter.dev)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue?style=flat-square)](LICENSE)
[![CI](https://img.shields.io/github/actions/workflow/status/m7hamed-dev/save_points_animations/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/m7hamed-dev/save_points_animations/actions/workflows/ci.yml)
[![Reduced motion](https://img.shields.io/badge/a11y-reduced--motion-brightgreen?style=flat-square)](#-accessibility)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg?style=flat-square)](https://github.com/m7hamed-dev/save_points_animations/pulls)

[**📚 Documentation**](https://github.com/m7hamed-dev/save_points_animations#readme) · [**🚀 Run the demo**](example/lib/main.dart) · [**🐛 Report Bug**](https://github.com/m7hamed-dev/save_points_animations/issues) · [**✨ Request Feature**](https://github.com/m7hamed-dev/save_points_animations/issues)

</div>

---

```dart
Text('Hello')
    .animate(duration: 600.ms, delay: 200.ms, curve: FxCurves.snappy)
    .fade()
    .moveY(50)
    .scale(begin: 0.8)
    .rotate(15);
```

One controller per chain. Moves, scales and fades are applied as compositing layers — no widget rebuilds or repaints per frame, no stack of nested animated widgets.

## Table of Contents

- [Why](#-why)
- [Features](#-features)
- [Installation](#-installation)
- [Quick Start](#-quick-start)
- [Usage](#-usage)
  - [The fluent engine](#the-fluent-engine)
  - [Timing](#timing)
  - [State-driven animation](#state-driven-animation)
  - [Right-to-left layouts](#right-to-left-layouts)
  - [Timelines, triggers & scroll](#timelines-triggers--scroll)
  - [Physics, page transitions & Hero](#physics-page-transitions--hero)
  - [Text animations](#text-animations)
  - [Global theme](#global-theme)
  - [Custom effects](#custom-effects)
  - [Choosing an import](#choosing-an-import)
  - [Coming from flutter_animate](#coming-from-flutter_animate)
- [Widget Catalog](#-widget-catalog)
- [Built-in Effects](#-built-in-effects)
- [Accessibility](#-accessibility)
- [Tips & Best Practices](#-tips--best-practices)
- [Troubleshooting](#-troubleshooting)
- [Debug Tools](#-debug-tools)
- [Roadmap](#-roadmap)
- [Development](#-development)
- [Contributing](#-contributing)
- [License](#-license)

## 💡 Why

- **One controller, no per-frame rebuilds.** Every transform effect (move / scale / rotate / skew / flip / slide) folds into a single `Matrix4` and every fade into a single opacity multiplier. When a chain only moves and fades, they are applied as an opacity layer and a transform layer inside its own repaint boundary — each frame only updates those two layers, the way `FadeTransition` does: nothing rebuilds or repaints. No per-effect widget nesting.
- **Immutable & chainable.** The chain builds a value; nothing animates until the widget builds.
- **Accessible by default.** Honors `MediaQuery.disableAnimations` and settles to a static frame under reduced motion — across the fluent engine *and* every looping widget.
- **RTL-aware.** `slideFromStart()` / `slideFromEnd()` and `directional:` moves mirror automatically in Arabic, Hebrew and other right-to-left locales.
- **Modern motion by default.** Effects and transitions ease with Material 3 **emphasized** curves out of the box (`FxCurves.emphasized` / `emphasizedDecelerate` / `emphasizedAccelerate`) — override any time.
- **Batteries included.** 140+ ready-made animated widgets — nav bars, buttons, charts, loaders, decorative backdrops — on top of the engine.
- **Extensible.** Create your own effect by extending `FxEffect` — no fork needed.
- **Design-system agnostic.** The package builds only on Flutter's widgets layer (`package:flutter/widgets.dart` and the libraries below it) — nothing from Material or Cupertino — so it works the same alongside `package:material_ui`, `package:cupertino_ui` or your own components.

## ✨ Features

| Feature | Description |
|---------|-------------|
| 🔗 **Fluent effects** | `widget.animate().fade().moveY(50).scale()` — parallel by default, sequence with `.then()` |
| 🧩 **Widgets as extensions** | Every wrapping widget is also a `.fx…()` method: `card.fxShine()`, `content.fxAurora()` |
| ⏱️ **Timelines & staggers** | `.then()` barriers and `.animateList().interval(80.ms)` for lists |
| 🕰️ **Chain-wide timing** | `.animate(duration: 600.ms, delay: 200.ms, curve: …)`, inherited `.duration()`, Material 3 `FxDurations` tokens |
| 🎯 **State-driven** | `.animate(target: selected ? 1 : 0)` animates whenever your state changes |
| 🌍 **RTL-aware** | `slideFromStart()` / `slideFromEnd()` mirror in right-to-left locales |
| 👆 **Triggers & gestures** | `.onTap()` · `.onVisible(once: false)` · `.pressScale()` · `.hoverScale()` |
| 🌀 **Real physics** | `.spring()` / `.gravity()` / `.friction()` backed by `SpringSimulation` |
| 🚪 **Page transitions & Hero** | 20+ `FxPageTransition` styles + `context.fxPush(...)` + arc Hero flights |
| 🎟️ **Interaction motions** | 50 product-ready patterns: swipe-to-reveal, sticker peel, snapping sheet, pendulum, loupe, gift envelope, particle morph… ([catalog](#-widget-catalog)) |
| 🔤 **Text animations** | `'Typing…'.typewriter()`, `(1240).countUp()`, `'wavy ~'.wavyText()` |
| ♿ **Accessible** | Reduced-motion aware, semantic roles, haptics on controls |
| 🎨 **Themed** | `FxTheme` sets defaults for effects and transitions independently |
| 🛠️ **Debug HUD** | `page.showFPS()` / `.showPerformance()` — zero cost in release |

## 📦 Installation

```bash
flutter pub add save_points_animations
```

Or add it to your `pubspec.yaml`:

```yaml
dependencies:
  save_points_animations: ^0.44.0
```

Then import it:

```dart
import 'package:save_points_animations/save_points_animations.dart';
```

## 🚀 Quick Start

```dart
// 1. Animate any widget by chaining effects — they run in parallel:
Container()
    .animate()
    .fadeIn()
    .slideY(0.2)
    .scale(begin: 0.9);

// 2. One-liner sugar for common entrances:
Text('Welcome').fadeIn();

// 3. Decorate inline with a widget-as-extension:
Text('Sale').fxShine();

// 4. Drive a ready-made widget:
FxRating(value: stars, onChanged: (v) => setState(() => stars = v));
```

> [!NOTE]
> The snippets here use `Colors`, `Icons`, `MaterialApp` and other Material names from `package:material_ui`, as most apps do. The package itself needs only `package:flutter/widgets.dart`, so any design system works. [`example/README.md`](example/README.md) has a complete, runnable app.

## 📖 Usage

### The fluent engine

**Simple — one line:**

```dart
Text('Welcome').fadeIn();
Container().fadeIn().slideFromBottom().scaleIn();
```

**Composed — parallel by default.** Effects without a `.then()` run together:

```dart
Image.asset('logo.png')
    .animate(duration: 800.ms, curve: FxCurves.elastic)
    .fade()
    .moveX(-100)
    .rotate(15)
    .scale(begin: 0.5);
```

**Widgets as extensions.** Every child-wrapping widget is also a `.fx…()` method on `Widget`, so you can decorate inline instead of nesting constructors:

```dart
Text('Sale').fxShine();                          // glossy sweep
card.fxGradientBorder(borderRadius: 20);         // rotating gradient border
Text('Hold').fxHoldButton(onConfirmed: submit);  // press-and-hold ring
photo.fxKenBurns();                              // slow cinematic pan/zoom
```

Backdrop effects layer your widget *on top* of a full-bleed animation:

```dart
content.fxAurora();                 // drifting aurora clouds behind content
page.fxSnow(count: 60);             // snow falling over the page
banner.fxAnimatedGradient(colors: [Colors.purple, Colors.blue]);
```

**Imperative control:**

```dart
final fx = FxController();

card.animate(controller: fx, autoPlay: false).fadeIn().scaleIn();

// elsewhere:
fx.play();
fx.restart();
fx.repeat(reverse: true);
```

> [!NOTE]
> The underlying `AnimationController` is owned and disposed by the widget — calling `fx.dispose()` is a safe no-op, so you can never leak or double-dispose it.

**Callbacks and finite loops:**

```dart
badge.animate(onComplete: () => setState(() => celebrated = true)).tada();

dot.animate(onPlay: () => debugPrint('again!')).pulse().looping(count: 3);
```

`onPlay` fires whenever playback starts forward, `onComplete` whenever it finishes — including after the last of `looping(count: n)`'s cycles (an endless `looping()` never completes).

### Timing

Every effect's duration and curve resolve in this order:

1. timing set on the effect itself — `.duration()` / `.curve()` right after it, or its constructor;
2. otherwise the timing last set with `.duration()` / `.curve()` earlier in the chain;
3. otherwise the chain defaults from `.animate(duration:, curve:)`;
4. otherwise the nearest `FxTheme`, then the package defaults.

```dart
// Both effects run for 600ms: scale inherits fade's duration.
logo.animate().fade().duration(600.ms).scale();

// One call that adds several effects is one group: fadeIn() is a fade and a
// slide, and .duration() right after it times both.
card.animate().fadeIn().duration(400.ms).then().shake();

// Chain-wide defaults, plus a wait before the first play.
title.animate(duration: FxDurations.medium4, delay: 200.ms).fade().moveY(30);
```

Delays are not inherited: `animate(delay:)` waits before the chain first plays, and `.delay()` offsets only the effect(s) it follows. `FxDurations` holds the Material 3 duration tokens (`short1` … `extraLong4`), to pair with the `FxCurves.emphasized*` easing tokens.

For interaction motion there are three more curves: `FxCurves.glide` (a calm settle for moves), `FxCurves.springBack` (a small overshoot for returns) and `FxCurves.smoothStep` (soft at both ends). `FxMotionSpecs` holds two shared motions: a pulse (`pulseScale` over `pulseDuration`, 0.72 → 1.13 → 1) and a rising entrance (`FxMotionSpecs.rise(progress, child: …)`).

### State-driven animation

Pass `target` (`0..1`) instead of playing once on mount. The chain renders at that point of its timeline and animates whenever you rebuild it with a new value — no controller, no `StatefulWidget` boilerplate:

```dart
card
    .animate(target: isSelected ? 1 : 0, duration: 200.ms)
    .scale(begin: 1, end: 1.05)
    .tint(Colors.indigo, begin: 0, end: 0.15);
```

### Right-to-left layouts

`slideFromStart()` / `slideFromEnd()` slide in from the leading / trailing edge — from the left in English, from the right in Arabic or Hebrew. For your own effects, `moveX(…, directional: true)` and `slideX(…, directional: true)` measure X toward the trailing edge, so they mirror the same way:

```dart
Directionality(
  textDirection: TextDirection.rtl,
  child: tile.animate().slideFromStart(),   // enters from the right
);
```

`slideFromLeft()` / `slideFromRight()` keep their physical direction in every locale.

### Timelines, triggers & scroll

**Timelines — sequence with `.then()`:**

```dart
chip.animate()
    .fade().scale(begin: 0.6)   // run together
    .then(120.ms)               // wait for the above + 120ms
    .rotate(-20)
    .then()
    .shake();
```

> [!IMPORTANT]
> `.duration()`, `.delay()`, and `.curve()` apply to the **most recently added effect** — or to every effect the last call added (`fadeIn()` is a fade *and* a slide). Later effects inherit `.duration()` / `.curve()`; see [Timing](#timing).

**Staggered lists:**

```dart
Column(
  children: tiles
      .animateList()
      .fade()
      .slideY(0.2)
      .duration(400.ms)   // every item's effects
      .interval(80.ms)    // item i starts 80ms × i after the first
      .build(),
);
```

Keyed children keep their animation (and state) when the list is reordered. To play the entrance again, for example after a refresh, pass a new value to `.replay(key)`:

```dart
Column(children: offers.animateList().fade().slideY(0.2).interval(80.ms).replay(_loads).build());
```

**Triggers — play on an event:**

```dart
badge.animate().tada().onTap();                   // replay on tap
menu.animate().fadeIn().onHover();                // replay on hover
card.animate().fadeIn().slideX(0.1).onVisible();  // play when scrolled into view

// Replay every time it scrolls back in, and know when it leaves:
tile.animate().fadeIn().onVisible(once: false, onHidden: pauseVideo);
```

Available: `onTap` · `onDoubleTap` · `onLongPress` · `onHover` · `onAppear` · `onVisible` / `animateOnVisible` (with `visibleFraction`, `once`, `onShown`, `onHidden`).

**Scroll-driven animations & gestures:**

```dart
// Effects driven by scroll position (not time):
card.animateOnScroll(const [FadeEffect(), SlideEffect(beginY: 0.2)]);

banner.parallax(amount: 40);   // moves as the user scrolls

button.pressScale();   // dips while pressed, springs back
button.pressBounce();  // dips then elastic overshoot on release
card.hoverScale();     // grows while hovered (desktop/web)
```

### Physics, page transitions & Hero

`.spring()` drives the previous effect with a `SpringSimulation` and sets the physically-correct settle duration for you:

```dart
icon.animate().scale(begin: 0.5).spring(stiffness: 300, damping: 15, mass: 1);
box.animate().moveY(-120).gravity();          // constant-acceleration fall
chip.animate().moveX(200).friction();         // flick that decelerates

// …or use the curves directly anywhere a Curve is accepted:
widget.animate().scale(begin: 0).curve(FxPhysics.spring(stiffness: 260));
```

Push routes with a built-in transition:

```dart
context.fxPush(DetailPage(), transition: FxPageTransition.sharedAxisHorizontal);

// Reveal from a tap point, expand from a card's bounds, or spring in:
context.fxPushReveal(DetailPage(), alignment: Alignment.topRight);

final box = key.currentContext!.findRenderObject() as RenderBox;
context.fxPushFrom(DetailPage(), box.localToGlobal(Offset.zero) & box.size);

context.fxPushSpring(DetailPage(), stiffness: 220, damping: 18);

// Hero flights (with an optional curved-arc path):
Image.asset('a.png').heroAnimate('photo');   // same tag on both screens
```

<details>
<summary><b>All page transitions</b></summary>

`fade` · `scale` · `zoom` · `slide` (any `AxisDirection`) · `rotation` · `sharedAxisHorizontal` · `sharedAxisVertical` — plus the modern set: `fadeThrough` (Material 3) · `cupertino` (iOS parallax) · `depth` · `sheet` (modal) · `circularReveal` · `cube3D` · `blur` · `containerTransform` · `glass` · `fadeUpwards` · `flip` · `flipVertical` · `shrink` · `fluid` (the new page slides in from the reading start with rounded corners while the page below recedes; use `FxPageRoute.fluid(builder: …)` so the page below moves with it).

</details>

### Text animations

```dart
'Typing…'.typewriter(cursor: '|');       // character-by-character reveal
'Staggered'.animateChars();              // per-character stagger in
(12840).countUp(duration: 1.seconds);    // animated number ticker
'Gradient'.gradientText();               // animated gradient headline
'wavy ~'.wavyText();                     // rippling wave
'DECODING'.scrambleText();               // scramble-in reveal
'word by word'.wordsFadeIn();            // staggered word fade
FxShinyText('PREMIUM');                  // sweeping metallic sheen
```

`FxWordsText` reveals a sentence word by word. Its layout is reserved up front, so nothing shifts as the words appear, and each word animates whole, which keeps Arabic letters joined. `wordOffset` sets where each word comes from (x points toward the reading start), `wordBlur` how blurred it starts, and `semanticsAsSentence: true` makes screen readers read the sentence once:

```dart
const FxWordsText(
  'Save more on every order',
  interval: Duration(milliseconds: 155),
  wordOffset: Offset(12, 10),
  wordBlur: 7,
  semanticsAsSentence: true,
);
```

### Global theme

Effects and page transitions are themed **independently**:

```dart
FxTheme(
  // Effects (.animate()):
  duration: 300.ms,
  curve: FxCurves.snappy,
  // Page transitions (FxPageRoute / context.fxPush):
  transitionCurve: FxCurves.emphasized,
  transitionDuration: 400.ms,
  respectReducedMotion: true,
  child: MaterialApp(...),
);
```

Resolution order for any parameter: **explicit argument → nearest `FxTheme` → package default.** Omit `curve`/`duration` on `context.fxPush` and they inherit `transitionCurve` / `transitionDuration` from the theme.

### Custom effects

Extend `FxEffect` — no fork needed:

```dart
class SwingEffect extends FxEffect {
  const SwingEffect({super.delay, super.duration, super.curve});

  @override
  void apply(FxAccumulator acc, double t) {
    final angle = math.sin(t * math.pi * 2) * 0.2 * (1 - t);
    acc.transform.multiply(Matrix4.rotationZ(angle));
  }

  @override
  FxEffect copyWithTiming({Duration? delay, Duration? duration, Curve? curve}) =>
      SwingEffect(
        delay: delay ?? this.delay,
        duration: duration ?? this.duration,
        curve: curve ?? this.curve,
      );
}

widget.animate().addEffect(const SwingEffect());
```

If your effect only ever writes `acc.transform`, `acc.fractionalTranslation` and `acc.opacity` (never `acc.addWrap`), also override `bool get paintOnly => true;` — chains made only of such effects animate at paint time without rebuilding. Use `acc.isRtl` to mirror horizontal motion in right-to-left layouts.

### Choosing an import

| Import | What you get |
|--------|--------------|
| `package:save_points_animations/save_points_animations.dart` | Everything below, plus one-call shortcuts on every `Widget` (`Text('Hi').fadeIn()`, `.shake()`, …) |
| `package:save_points_animations/core.dart` | The engine only: `.animate()` chains, effects, triggers, scroll, physics, transitions, theme — `Widget` gains just `animate()` |
| `package:save_points_animations/widgets.dart` | The ready-made widget catalog and text animations only |

Prefer `core.dart` in large apps, or alongside another animation package, to keep autocomplete on `Widget` focused.

### Coming from flutter_animate

The chain reads almost the same — `.animate().fade().scale()`, `.then()`, `.animate(target:)`, `onPlay` / `onComplete` and inherited timing all behave the way you know them. See the [migration guide](doc/migrating_from_flutter_animate.md) for the differences and a method-by-method table.

## 🧩 Widget Catalog

140+ ready-made widgets. Every continuously-animating one is wrapped in a `RepaintBoundary` and honors reduced motion. Grouped below — expand a section for usage.

<details>
<summary><b>🧭 Navigation & bars</b></summary>

```dart
// Sliding circle indicator + icon lift:
FxAnimatedNavBar(items: icons, currentIndex: i, onTap: setIndex);

// Selected item expands into a labelled pill (Salomon style):
FxPillNavBar(items: navItems, currentIndex: i, onTap: setIndex);

// Floating icon over a sliding curved notch:
FxCurvedNavBar(items: navItems, currentIndex: i, onTap: setIndex);

// Icon scale-up + sliding dot:
FxDotNavBar(items: navItems, currentIndex: i, onTap: setIndex);

// Frosted-glass floating bar (blur + sliding highlight):
FxFrostedNavBar(items: navItems, currentIndex: i, onTap: setIndex);

// Gooey blob that stretches as it moves:
FxGooeyNavBar(items: navItems, currentIndex: i, onTap: setIndex);
// navItems are FxNavItem(icon: ..., label: ...)

FxAnimatedTabBar(tabs: labels, selectedIndex: i, onChanged: setTab); // sliding underline
FxElasticNavBar(items: navItems, currentIndex: i, onTap: setIndex);  // indicator stretches to each tab's real width
FxCircularMenu(icon: const Icon(Icons.add), children: actions);      // radial fan menu
FxSpeedDial(icon: const Icon(Icons.add), children: [...]);           // expanding FAB menu
FxPageIndicator(controller: pageController, count: 4);               // animated worm dots
FxScrollProgress(controller: _scroll);                              // reading-progress bar
Stack(children: [listView, FxScrollToTop(controller: _scroll)]);    // floating "to top" button
```

</details>

<details>
<summary><b>🔘 Buttons & CTAs</b></summary>

```dart
FxGradientButton(onPressed: submit, child: const Text('Continue')); // rotating aurora gradient
FxGlowButton(onPressed: buy, child: const Text('Get Pro'));         // breathing glow halo
FxJellyButton(onPressed: send, child: const Text('Send'));          // jelly wobble on tap
FxShimmerButton(onPressed: go, child: const Text('Go'));            // sweeping-sheen CTA
FxHeartButton(isLiked: liked, onChanged: (v) => …);                 // like pop + burst
FxHoldButton(onConfirmed: delete, child: const Icon(Icons.delete)); // press-and-hold ring
FxMagneticButton(onTap: go, child: myButton);                       // leans toward the pointer
FxSlideToConfirm(label: const Text('Slide to pay'), onConfirmed: pay);
FxProgressButton(state: _state, onPressed: submit, child: const Text('Submit'));
```

</details>

<details>
<summary><b>🎚️ Inputs & controls</b></summary>

```dart
FxAnimatedSlider(value: v, onChanged: (x) => setState(() => v = x));  // glow + value bubble
FxRangeSlider(values: r, onChanged: (v) => …);                        // dual-thumb, r = FxRange
FxStepper(value: qty, onChanged: (n) => …, max: 10);                  // rolling value
FxRating(value: stars, onChanged: (v) => …);                         // popping stars
FxAnimatedCheckbox(value: on, onChanged: (v) => …);                  // fill + draw-in check
FxAnimatedRadio<int>(value: 1, groupValue: sel, onChanged: (v) => …);
FxAnimatedToggle(value: on, onChanged: (v) => …);                    // custom switch
FxThemeToggle(isDark: dark, onChanged: (v) => …);                    // sun ↔ moon switch
FxSegmentedControl(segments: const ['Day', 'Week'], selectedIndex: i, onChanged: (v) => …);
FxTagChips(tags: labels, selected: _sel, onToggle: toggle);          // animated filters
FxWheelPicker(items: const ['Low', 'High'], selectedIndex: i, onChanged: (v) => …);
FxNumberPad(onDigit: (d) => append(d), onBackspace: removeLast);     // keypad
FxPinDots(length: 4, filled: entered, error: wrong);                 // OTP dots, shake on error
FxFloatingField(label: 'Email', onChanged: (v) => email = v);        // floating-label field
FxColorWheel(color: c, onChanged: (v) => …);                        // HSV color picker
FxDateStrip(days: days, selected: picked, onChanged: (d) => …);      // day strip
FxReactionBar(reactions: const ['👍','❤️'], labels: const ['Like','Love'], selected: r, onChanged: (i) => …);
```

</details>

<details>
<summary><b>🃏 Cards, sheets & layout</b></summary>

```dart
FxFlipCard(front: cardFront, back: cardBack);        // 3D flip on tap
FxTiltGlareCard(child: card);                        // pointer-driven 3D tilt + glare
FxGlassCard(child: content);                         // frosted glass + sheen (place over content)
FxSwipeCards(cards: cards, onSwiped: (i, right) => …); // Tinder-style deck
FxSwipeToDismiss(onDismissed: remove, child: card);  // swipe away, spring back
FxCarousel(children: cards, onPageChanged: (i) => …); // cover-flow carousel
FxCarouselDots(count: cards.length, page: page);
FxExpandable(header: Text('Details'), body: bodyWidget); // animated accordion
FxDraggableSheet(snapSizes: const [0.3, 0.6, 0.9], child: content);
FxSnapSheet(body: page, child: details);             // pixel snaps, scrim, page behind recedes
FxSwipeReveal(actions: rowActions, child: row);      // swipe to show actions, never auto-deletes
FxTimeline(items: const [Text('Ordered'), Text('Shipped'), Text('Delivered')]);
FxWizardSteps(steps: const ['Cart', 'Address', 'Pay'], currentStep: step);
FxStepProgress(count: 4, currentStep: step);
FxImageCompare(before: Image.asset('a.jpg'), after: Image.asset('b.jpg')); // before/after wipe
FxScratchCard(child: const Text('You won!'));        // drag to reveal
FxScratchCard(revealThreshold: 0.46, onRevealed: claim, child: prize); // auto-reveals at 46% scratched
```

</details>

<details>
<summary><b>📊 Charts & data-viz</b></summary>

```dart
FxPieChart(values: const [5, 3, 2], colors: palette);   // donut sweeps in
FxBarChart(values: const [4, 7, 3, 9, 6]);              // bars grow to value
FxSparkline(values: const [3, 5, 4, 8, 6, 9]);          // self-drawing trend line
FxGauge(value: 0.72, child: const Text('72%'));         // speedometer arc
FxRadar(size: 160, color: Colors.green);                // sweeping scan
FxWaveform(playing: isPlaying, color: Colors.pink);     // audio bar visualizer
FxWaveProgress(value: 0.65, child: Text('65%'));        // liquid water-fill
FxProgressBar(value: 0.6);                              // omit value for indeterminate
FxOdometer(value: score);                               // rolling-digit counter
FxHeartbeatLine(color: Colors.redAccent);               // ECG pulse line
```

</details>

<details>
<summary><b>⏳ Loaders & progress</b></summary>

```dart
const FxDotsLoader();          const FxBarsLoader();      const FxProgressRing();
const FxOrbitLoader();         // dots orbiting a center
const FxWaveDots();            // dots in a traveling wave
const FxBouncingBall();        // squash-and-stretch bounce
const FxDnaLoader();           // rotating double helix
const FxTypingIndicator();     // chat "typing…" bubble
FxSkeleton.circle(size: 48);   const FxSkeleton(width: 200);   FxSkeletonText(lines: 3);
FxCircularCountdown(duration: 10.seconds);   // depleting ring timer
FxCountdown(duration: 30.seconds, onComplete: launch);
Stack(children: [page, FxLoadingOverlay(visible: busy, message: 'Saving…')]);
```

</details>

<details>
<summary><b>🔄 Pull to refresh</b></summary>

`FxRefreshIndicator` works like Material's `RefreshIndicator`, with the same trigger point and `onRefresh` future, so it can replace one without touching your refresh logic. Letting go anywhere past the trigger point refreshes, on every platform. It comes in eighteen styles and needs no Material ancestor. Pulling past the trigger point stretches with a soft rubber-band resistance:

| Style | While pulling | While refreshing | When done |
|---|---|---|---|
| `ring` | a gradient refresh arrow winds up on a frosted disc, then closes into a glowing ring with a pop | a comet orbits the ring | the disc floods with the accent behind a check |
| `capsule` | a frosted pill grows out of a round badge: arrow + "Pull to refresh", then "Release to refresh" | spinner + "Refreshing…" with a sheen | the pill floods with the accent: check + "Updated" |
| `liquid` | a glossy drop stretches out of the top edge, then pinches off with a jiggle | it wobbles around a spinner | bursts into droplets with a ripple |
| `dots` | three gradient dots rise in, then ripple | they bounce with squash and stretch | they merge into a check badge |
| `line` | a gradient string bows down, glows, and twangs back when let go | a comet runs along it | it flashes out from the middle |
| `morph` | a glossy circle grows soft lobes and spins a quarter turn with a pop | it morphs through 4-, 7-, 5- and 8-lobed shapes as it turns | it smooths into a disc behind a check |
| `spokes` | gradient petals appear one by one around a frosted dial, then flash round | a bright head chases round the petals | the petals fly outward around a check |
| `bars` | five gradient bars rise like a signal meter, then hop | they dance like an equalizer | they drop to dots and a check draws over them |
| `infinity` | an infinity loop draws itself on a frosted pill, then glows | a comet runs round the loop | the loop unties into a check |
| `flip` | a gradient tile tips up in 3D, then flips over to point up | it keeps flipping, showing a refresh glyph | it lands on a check |
| `textFill` | your word fills with a gradient liquid as you pull, and brims at the trigger point | the liquid sloshes up and down inside the letters | it fills to the top and a shine sweeps across |
| `textWave` | the letters rise into place one by one, then hop in a ripple | a wave runs through the letters | each letter hops once in turn |
| `textShimmer` | the word draws itself in from the start as you pull, then turns to the accent | a bright shimmer sweeps across it | the accent washes across it with a shine |
| `textNeon` | a neon sign warms up as you pull, then flickers on | a surge of light runs through the glowing letters | it flashes bright |
| `textFlip` | the letters flip up into place in 3D like a split-flap board, then roll over in turn | they keep rolling over one after another | they roll once more and land in the accent |
| `textScramble` | the word decodes from scrambled symbols as you pull, then turns to the accent | its letters scramble and decode one after another | it scrambles and decodes all at once |
| `textOutline` | an outline of the word draws itself as you pull, and flashes full at the trigger point | a light runs along the outline | the accent pours into it |
| `textTypewriter` | the word is typed letter by letter as you pull, with a caret | it is deleted and typed again, the caret blinking between | it finishes typing and the caret fades |

The eight text styles draw `text`, such as your app's name, in `textStyle` (for your brand font), set on the indicator or app-wide in `FxRefreshTheme`. The word stays on one line, ends with an ellipsis if it does not fit, and keeps Arabic and other joined scripts shaped as they should be.

```dart
FxRefreshIndicator(
  style: FxRefreshStyle.liquid,
  onRefresh: () => repository.reload(), // stays refreshing until this completes
  child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: tiles),
);

listView.fxRefreshIndicator(onRefresh: reload, style: FxRefreshStyle.capsule);

// Your brand name as the loader:
FxRefreshIndicator(
  style: FxRefreshStyle.textFill,
  text: 'savyo',
  textStyle: const TextStyle(fontFamily: 'Poppins'),
  onRefresh: reload,
  child: listView,
);

// An elastic pull: the list follows the finger with growing resistance,
// triggers at 58px, holds at 54px while refreshing, and returns on failure too:
FxRefreshIndicator(elasticPull: const FxRefreshPull(), onRefresh: reload, child: listView);

// Refresh from code, e.g. from a toolbar button:
final refresher = GlobalKey<FxRefreshIndicatorState>();
refresher.currentState?.show();

// App-wide defaults; an argument on the indicator still wins:
MaterialApp(
  builder: (context, child) => FxRefreshTheme(
    style: FxRefreshStyle.ring,
    color: Theme.of(context).colorScheme.primary,
    labels: const FxRefreshLabels(pull: 'اسحب للتحديث', release: 'أفلت للتحديث'),
    child: child!,
  ),
);
```

By default it draws in the surrounding text color on a frosted surface that matches it, so it follows your theme in light and dark mode. Pass `color` (and `secondaryColor`, the gradient partner it otherwise derives from `color`) and `backgroundColor`, or set them in `FxRefreshTheme`, for your brand colors. It mirrors under right-to-left text, holds a still frame under reduced motion, and reports each `FxRefreshStatus` to `onStatusChange`. The example app has a screen for trying every style.

</details>

<details>
<summary><b>🌟 Glow</b></summary>

`FxGlow` wraps any widget in an animated glow that follows its rounded corners (`borderRadius`) or a circle (`shape: BoxShape.circle`). It comes in six styles:

| Style | Looks like | Good for |
|---|---|---|
| `pulse` | a soft two-tone halo that breathes in and out | call-to-action buttons |
| `aurora` | a spectrum of colors turning round the child, with a thin light on its border | "AI" cards and inputs |
| `beacon` | glowing rings that radiate outward and fade | live avatars, map pins |
| `neon` | a bright tube on the border in a wide halo that hums and flickers now and then | signs, promos, featured tiles |
| `orbit` | two lights chasing each other round the border | syncing or in-progress cards |
| `hover` | a faint halo that lights up under the mouse and flares on press | desktop and web cards |

```dart
FxGlow(
  style: FxGlowStyle.aurora,
  borderRadius: 20,
  child: askAiCard,
);

avatar.fxGlow(style: FxGlowStyle.beacon, shape: BoxShape.circle, color: Colors.green);
```

Tune it with `color` and `secondaryColor` (derived from `color` when left out), `spread` (how far it reaches, 18 by default), `intensity` (opacity) and `duration` (one cycle). The glow paints around the child without changing its size, so leave about `spread` of room around it and keep clipping ancestors away. It paints on its own layer, so the child never repaints while it glows, and it holds a still frame under reduced motion. The example app has a screen for trying every style.

</details>

<details>
<summary><b>🌌 Decorative & ambient backdrops</b></summary>

```dart
FxAurora(child: hero);                 // drifting blurred-blob backdrop
FxMeshGradient(child: hero);           // living mesh-gradient wash
FxPlasma(child: hero);                 // turbulent plasma field
FxStarField(child: launchScreen);      // warp-speed stars
FxSnow(child: hero);                   // falling particles
FxRain(child: scene);                  // slanted rain streaks
FxBubbles(child: panel);               // rising bubbles
FxParticles(child: hero);              // ambient drifting dots
FxFireworks(child: congratsScreen);    // celebratory bursts
FxBlob(color: Colors.purple, child: icon); // organic morphing shape
FxDotGrid(child: dashboard);           // rippling dot backdrop
FxSpotlight(child: darkPanel);         // drifting light (or followPointer)
FxKenBurns(child: Image.asset('hero.jpg', fit: BoxFit.cover)); // cinematic zoom/pan

final confetti = FxConfettiController();
FxConfetti(controller: confetti, child: myButton);   // confetti.play() to fire
```

</details>

<details>
<summary><b>✨ Visual FX, text & misc</b></summary>

```dart
FxNeonText('OPEN', color: Colors.pink);        // glowing flicker sign
FxCircularText('• NOW OPEN ');                 // rotating text ring
FxRotatingWords(words: const ['Build', 'Ship', 'Scale']);
FxTypeLoop(phrases: const ['fast.', 'fluid.', 'fun.']);
FxFlipClock(value: '12:45');                   // split-flap digits
FxColorCycle(colors: palette, builder: (ctx, c) => Text('Hi', style: TextStyle(color: c)));
FxGlitch(child: Text('SYSTEM'));               // RGB-split glitch
FxShine(child: myButton);                      // gloss sweep
FxBorderBeam(child: card);                     // comet beam around the border
FxGradientBorder(child: card);                 // rotating gradient outline ("AI glow")
FxMorphIcon(isOpen: open, onTap: toggle);      // hamburger ↔ close morph
FxRipple(color: Colors.blue, child: card);     // colorable tap ripples
FxRippleGrid(color: Colors.indigo);            // tap sends a wavefront across a dot grid
FxWaveDivider(color: Colors.blue);             // animated wavy separator
FxSpinWheel(items: prizes, colors: palette, controller: wheel, onResult: award);
FxAvatarStack(avatars: photos);                // spread on hover
FxParallaxLayers(layers: [FxParallaxLayer(child: bg, depth: 0.3)]); // pointer-tilt depth
FxAnimatedCheck(color: Colors.green);          // draw-on success tick
FxPulse(color: Colors.red, child: liveDot);    // sonar attention halo
icon.badge(unreadCount);                       // pops when count changes
FxMarquee(child: Text('Breaking news • ' * 4));
FxToast(visible: show, child: Text('Saved'));  // declarative slide-and-fade toast
FxAnimatedGradient(colors: const [Color(0xFF6A11CB), Color(0xFF2575FC)], child: hero);
card.tilt();                                   // pointer-driven 3D tilt
```

</details>

**Exit / dismiss animations.** Effects normally play on mount. To animate a widget **out** before it leaves the tree, use `FxAnimatedVisibility` — it plays your entrance chain in reverse on dismiss and only removes the child once the exit finishes:

```dart
FxAnimatedVisibility(
  visible: _show,
  effects: (a) => a.fade().scale(begin: 0.9).slideY(-0.2),
  onDismissed: () => print('gone'),
  child: const Card(child: Text('I animate out before I leave')),
);

// or the extension form:
card.animatedVisibility(visible: _show, effects: (a) => a.fadeIn());
```

**Content swap.** Animate between children when the (keyed) child changes:

```dart
FxSwitcher(
  effect: FxSwitcherEffect.scaleFade,
  child: loading
      ? const CircularProgressIndicator(key: ValueKey('load'))
      : Text(data, key: ValueKey(data)),
);
```

<details>
<summary><b>🎟️ Interaction motions (feedback, gestures, physics)</b></summary>

Fifty interaction patterns built for a coupon / wallet app, each a widget or an option on an existing one. App state (saved, points, balances, the open/closed state) stays in your hands: pass the value and react to `onChanged`. The "operation committed" callback is separate from "animation finished". Every one works right-to-left and honors reduced motion. The example app's **Motion gallery** runs all of them.

```dart
// Feedback
FxErrorShake(trigger: _errors, child: codeField);        // 0,7,-6,5,-4,3,-2,0 px
FxRippleBurst(trigger: _alerts, child: bellButton);      // three rings, one shot
FxBellSwing(trigger: _notifications, child: bellIcon);   // swings about its hook
FxSlideToConfirm(label: const Text('Slide to pay'), threshold: 0.84, onConfirmed: _pay); // fires once

// Gestures
FxSwipeReveal(actions: rowActions, child: couponRow);    // stops at 90, rests at 80
FxStickerPeel(cover: sticker, child: reward);             // peel a corner to reveal
FxSnapSheet(body: page, child: details);                  // three snaps, scrim, depth
FxPendulum(child: hangingTag);                            // grab, throw, real damping

// Values the app owns
FxConnectedVessels(
  value: _purchases,
  labels: const ['Purchases', 'Gifts'],
  onChanged: (v) => setState(() => _purchases = v),       // the sum never changes
);
FxStampCard(stamped: _stamps, onStamp: (i) => setState(() => _stamps.add(i)));
FxCircularThemeReveal(
  isDark: _dark,
  onChanged: (v) => setState(() => _dark = v),            // reveal from the tap point
  builder: (context, dark) => WalletScreen(dark: dark),
);

// Showpieces
FxGiftEnvelope(isOpen: _open, card: giftCard, onChanged: (v) => setState(() => _open = v));
FxParticleMorph(from: '20%', to: 'SAVE20', morphed: _code, onChanged: (v) => setState(() => _code = v));
FxPathFollower(station: _stage, onStationSelected: (i) => setState(() => _stage = i));
```

Also new: `FxSmartList`, `FxSharedMorph`, `FxSpringPress`, `FxLayoutMorph`, `FxDragDismissHero`, `FxFlyToTarget`, `FxScrollParallaxHeader`, `FxLiquidMorph`, `FxSkeletonSwitcher`, `FxRotatingBackdrop`, `FxScrollProgressBuilder`, `FxGlassNotification`, `FxElasticNavBar`, `FxReceiptPrinter`, `FxLoupe`, and the motion tokens `FxCurves.glide` / `springBack` / `smoothStep` and `FxMotionSpecs`. Several existing widgets also gained optional parameters, for example `FxPageRoute.fluid`, `FxSwitcherEffect.riseBlur`, `FxRefreshIndicator(elasticPull:)`, `FxScratchCard(revealThreshold:)` and `FxWheelPicker(maxGlideItems:)`. Their defaults are unchanged.

</details>

## 🎬 Built-in Effects

**Transform / visual:** `fade` · `fadeOut` · `moveX/Y/move` · `slideX/Y` · `scale` · `rotate` · `skew` · `flipX/Y` · `blur` · `tint`

**Attention seekers:** `shake` · `bounce` · `pulse` · `flash` · `blink` · `wobble` · `swing` · `heartbeat` · `jelly` · `rubberBand` · `tada` · `float` · `glow`

**Reveal & clip:** `circularReveal` · `wipe` (any `AxisDirection`) · `curtain`

**Loading:** `shimmer` (gradient sweep) · `sheen` (diagonal specular streak) · `breathe`

**Color & filter:** `saturate` / `grayscale` · `brightness` · `hueShift`

**Entrances (one-shots):** `fadeIn` · `scaleIn/Out` · `zoom` · `pop` (overshoot) · `elastic` · `rollIn` · `hinge` · `jackInTheBox` · `lightSpeedIn/Out` · `rotateIn` · `slideFrom{Top,Bottom,Left,Right}` · `slideFrom{Start,End}` (RTL-aware)

**Presets:** `success` · `error` · `warning` · `loading` · `attention` · `heroEntry/Exit` · `dialog` · `tooltip` · `toast` · `snackbar` · `cardEntry` · `listItem` · `pageTransition` · `modal` · `popup` · `emptyState` · `onboarding` · `fab` · `notification`

```dart
title.tada();                       // celebrate
field.error();                      // shake on invalid input
spinner.loading();                  // continuous spinner
badge.animate().glow().looping();   // pulsing glow
avatar.animate().float().looping(); // gentle bob
liveDot.animate().blink().looping();// on/off blink (e.g. a LIVE indicator)
```

## ♿ Accessibility

Motion is opt-out-able and controls are operable without a pointer.

- **Reduced motion.** The engine and *every* looping widget check `MediaQuery.disableAnimations`. Under the OS "reduce motion" setting, one-shot effects jump to their end frame and continuous animations settle to a static frame — reacting to runtime toggles, not just at mount. Set `FxTheme(respectReducedMotion: true)` (the default) to opt in globally, or `FxReducedMotionBehavior` to choose *jump-to-end* vs *disable*.
- **Keyboard.** `FxAnimatedSlider` and `FxRangeSlider` step with the arrow keys (each range thumb is its own focus stop). Enter / Space activate the toggles, checkboxes, radios, animated buttons (hold the key on `FxHoldButton`), `FxExpandable`'s header, `FxThemeToggle` and `FxScrollToTop`. Escape closes `FxSwipeReveal`, `FxSharedMorph`, `FxDragDismissHero`, `FxGlassNotification` and collapses `FxSnapSheet`. The arrow keys move `FxPathFollower` between stations, push `FxPendulum`, and step `FxWheelPicker(focusable: true)` (with Home / End). A focus ring appears only under keyboard focus, and disabled controls are skipped.
- **Semantics.** Interactive widgets expose the right roles and state — buttons, `selected` tabs/nav items, `checked` checkboxes/radios, `slider` values with increase/decrease actions, and live-region announcements for countdowns and progress.
- **Haptics.** Toggles, sliders, ratings, steppers and confirm actions fire `HapticFeedback` on interaction, and `FxRefreshIndicator` ticks once at its trigger point.

> [!TIP]
> Building your own looping widget? Mix in `FxMotionAware` and override `onReduceMotionChanged(bool)` to start/stop your controller — the same helper the built-ins use.

## 💡 Tips & Best Practices

1. **Chain, don't nest.** Prefer `widget.animate().fade().scale()` over stacking `FadeTransition`/`ScaleTransition` — one controller, one repaint boundary.
2. **`.then()` sequences; bare effects run in parallel.** Reach for `.then(delay)` only when you actually need a barrier.
3. **Set timing once.** Put chain-wide timing in `.animate(duration:, curve:)`; `.duration()` / `.curve()` bind to the effect(s) just added and carry forward to later ones.
4. **Set app-wide defaults with `FxTheme`**, and name durations with `FxDurations` tokens instead of magic numbers.
5. **Loop with `.looping()`** for ambient motion (`glow`, `float`, `shimmer`, `sheen`) — and trust reduced-motion to pause it.
6. **Pass a `seed`** to particle backdrops (`FxRain`, `FxSnow`, `FxParticles`, …) for reproducible layouts in golden tests.
7. **Hold an `FxController`** for imperative replay; disposing it is a safe no-op. For state (selected, expanded, hovered), prefer `.animate(target: …)`.

## 🩹 Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| `.duration()` seems to affect the wrong effect | Timing binds to the effect(s) **just added**, and later effects inherit it | Call `.duration()` right after the intended effect, or set chain-wide timing with `.animate(duration:)` |
| An entrance replays when the screen rebuilds | A rebuild keeps the animation's state, so it replays only when Flutter creates the widget anew: a key that changes every build (`UniqueKey()`, `ValueKey(DateTime.now())`), or a different widget type wrapping it in that spot (two `if` branches that nest it differently) | Keep keys stable, and give list items a `ValueKey(id)`. To animate on a state change use `.animate(target: …)`; to replay on demand, hold an `FxController` |
| Nothing animates | OS "reduce motion" is on | Expected — effects jump to end. Override via `FxTheme(respectReducedMotion: false)` if truly needed |
| Blur/glass looks heavy while scrolling | `BackdropFilter` re-rasterizes | It's isolated in a `RepaintBoundary`; keep the blurred region small |
| Backdrop widget shows nothing | It fills its parent's box | Give it a bounded parent (`SizedBox`/`ClipRRect` with a height) |

## 🐞 Debug Tools

Development-only overlays — in release builds they return the child untouched (**zero** overhead):

```dart
myPage.showFPS();            // live FPS + frame ms
myWidget.showBounds();       // draw bounds + size
list.showTimeline();         // rolling frame-duration bars
scaffold.showControllers();  // count of active .animate() controllers
scaffold.showPerformance();  // all of the above
```

## 🗺️ Roadmap

Triggers, gesture animations, presets, physics/springs, page transitions, Hero, and the debug HUD have all shipped. Planned next:

- [x] Fluent effect engine, timelines & staggered lists
- [x] Triggers, gestures & presets
- [x] Physics/springs, page transitions & Hero
- [x] 140+ ready-made widgets
- [x] Reduced-motion & semantics across the library
- [x] RTL-aware directional effects
- [x] State-driven (`target`) animation and paint-time rendering
- [x] Keyboard support for interactive widgets
- [ ] More shader-based effects

See [`ROADMAP.md`](ROADMAP.md) for detail.

## 🛠️ Development

```bash
flutter test                       # everything (incl. golden images)
flutter test --exclude-tags golden # fast, portable suite (what CI runs)
flutter test --update-goldens --tags golden  # regenerate goldens
dart format . && flutter analyze
```

Golden tests pump the controller to **deterministic `t` values** (never a live mid-flight frame) and are tagged `golden`. Because golden rendering varies by platform, CI runs the portable suite and goldens are verified locally. CI (format, analyze and test on the minimum supported Flutter and the latest stable, plus `pub publish --dry-run`, pana and an example web build) is defined in [`.github/workflows/ci.yml`](.github/workflows/ci.yml). Deploying the web demo is a separate, manually-run workflow.

A full demo lives in [`example/`](example/lib/main.dart):

```bash
cd example && flutter run
```

Its **Motion gallery** (the animation icon in the home screen's app bar) runs all fifty interaction motions. Each scene has its own play and reset buttons, and you can switch between right-to-left and left-to-right, light and dark, reduced motion and large text.

To measure frame times, run the example's scrolling benchmark in profile mode on a device or desktop (never in debug mode or on a simulator). It prints the UI- and raster-thread times per frame:

```bash
cd example && flutter drive --profile -d macos --driver=test_driver/integration_test.dart --target=integration_test/perf_test.dart
```

## 🤝 Contributing

Contributions are welcome! Open an [issue](https://github.com/m7hamed-dev/save_points_animations/issues) to discuss a change, or send a [pull request](https://github.com/m7hamed-dev/save_points_animations/pulls). Run `dart format . && flutter analyze && flutter test --exclude-tags golden` before submitting.

## 📄 License

Released under the [MIT License](LICENSE).

<div align="center">

Made with ❤️ for the Flutter community.

**⭐ Star this repo if it helped you.**

</div>
