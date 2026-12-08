# Bento Temel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the base of the bento work: the tray and inner surfaces, the `Tile` widgets, the staggered spring intro with its "Canlı açılış" setting, digits rolling from zero, and the web sidebar as a tray. Özet and the other pages move onto them in two later plans.

**Architecture:** The design layer stays free of Riverpod. `lib/design/entrance.dart` owns the intro: `EntranceHost` counts plays and gives the mode; `Enter` animates one tile and tells its descendants when it starts. `ScreenFrame`, in the feature layer, reads the preference and decides when a page plays. `Tile` and `InnerCard` are plain surfaces with no hover state.

**Tech Stack:** Flutter 3.50.1, `material_ui`, Riverpod. No new package. No schema change; the setting is one more settings key.

**Spec:** `docs/superpowers/specs/2026-12-04-bento-canlilik-design.md` (sections 4, 5 and 8 for this plan). Values: `docs/design/hareket.md`.

## Global Constraints

- Everything binding in earlier stages holds: `material_ui` only, 44 px targets, hidden amounts show no digit, no overflow at 320×640 with text scale 1.6.
- Every duration and curve is a `Motion` constant; no literal in a widget. A new value goes into `hareket.md` and `Motion` in the same task (Task 1).
- No hover reaction on a tile itself: no lift, no shadow change, no colour change. No looping or decorative motion anywhere (no pulse, wave or shimmer).
- When the system asks for less motion, the intro does not play at all, whatever the setting.
- "Hareket bittiğinde hiçbir şey yerinden oynamaz": after the intro, every tile is at its place with no `Transform` or `Opacity` left in the tree.
- Run `dart format` only on files you changed. Test with `flutter test -r failures-only 2>&1 | tail -30`. Existing tests pass unchanged unless this plan names them.

## Review Focus

1. A tab is left while its intro is half way: when it comes back, it plays again from the start; while hidden nothing is left half faded or offset (Task 4, test `leaving mid-intro finishes it at once`).
2. A tap lands on a tile while it is still entering: the tap reaches the tile (Task 3, test `a tile takes taps while it enters`).
3. A sheet opens and closes over the page, or the page rebuilds with new data: the intro does not play again (Task 4, tests `closing a sheet does not replay`, `a rebuild does not replay`).
4. Amounts are hidden (`•••`) or the setting is off: no digit rolls from zero (Task 3, tests `hidden amounts do not roll in`, `fade mode does not roll`).
5. The setting is switched while a page is open: the next play uses the new mode; nothing already on screen jumps (Task 5, test `switching the setting does not replay the open page`).

---

### Task 1: Intro values and the spring

**Files:** Modify `lib/design/tokens.dart` (`Motion`), `docs/design/hareket.md`. Test `test/design/tokens_test.dart`.

**Interfaces — Produces:** in `Motion`:
- `static const Curve spring = SpringCurve();` with `class SpringCurve extends Curve` (in `tokens.dart`): `transformInternal(t) = f(t) / f(1)` with `f(t) = 1 − e^(−6.5t)·(cos 9.86t + 0.659·sin 9.86t)`. It starts at rest and overshoots about 12 %.
- `intro = Duration(milliseconds: 950)` (a tile), `introStagger = Duration(milliseconds: 70)` (between tiles), `introOffset = 16.0` (px, downward start), `introScale = 0.965`, `introFigureDelay = Duration(milliseconds: 160)` (digits after their tile), `barGrow = Duration(milliseconds: 800)`, `barStagger = Duration(milliseconds: 22)`, `lineDraw = Duration(milliseconds: 1100)`, `fillStagger = Duration(milliseconds: 60)` (rings and ratio bars, between items).

- [ ] **Step 1: Write the failing tests** in `tokens_test.dart`: `intro values match the motion document` (each constant above); `the spring starts at rest and overshoots about 12 %` (`Motion.spring.transform(0) == 0`, `transform(1) == 1`, `transform(0.319)` within 0.003 of 1.124, `transform(0.2)` within 0.003 of 0.939, `transform(0.01) < 0.01`).
- [ ] **Step 2:** Run `flutter test test/design/tokens_test.dart` — FAIL (`spring` undefined).
- [ ] **Step 3:** Add the constants. In `hareket.md` add a section `## Canlılık (2026-12-04)` with: the table of these values and what each is for, the spring formula, when the intro plays and does not (spec section 5, "Ne zaman oynar"), the 22 ms bar exception to the 40–80 ms rule, "karonun kendisi hover'da hareket etmez", "sürekli dönen süs hareketi yok", and that the "Canlı açılış" setting changes only the intro.
- [ ] **Step 4:** Run — PASS. **Step 5:** Commit `feat(motion): intro values and spring curve` (with this plan).

### Task 2: Surfaces and tiles

**Files:** Modify `lib/design/tokens.dart` (`MelfiColors`, `Radii`), `lib/design/design.dart` (export). Create `lib/design/components/tile.dart`. Test `test/design/tile_test.dart`; extend `tokens_test.dart`.

**Interfaces — Produces:**
- `MelfiColors.tray` (light #F3F4F6, dark #141519), `MelfiColors.inner` (light #FFFFFF, dark #1E2025), `MelfiColors.tileLine` (light #00000000, dark #24262C). Add to the constructor, both palettes and `lerp`. `tileLine` is the one value the spec's colour table leaves out: the spec asks for a #24262C line on dark white tiles.
- `Radii.tile = 22`, `Radii.tileHalf = 20`, `Radii.inner = 14`; `abstract final class Gaps { static double tile(BuildContext c) => c.isWide ? 12 : 10; }` in `tokens.dart` (`isWide` from `layout.dart`).
- `enum TileKind { plain, tray }`.
- `Tile({Key? key, required Widget child, TileKind kind = TileKind.plain, EdgeInsetsGeometry padding = const EdgeInsets.all(18), bool half = false, int? order})`. Plain: `card` colour; light theme shadows `0 1px 2px rgba(22,23,27,.05)` and `0 8px 24px rgba(22,23,27,.05)`, no border; dark: no shadow, 1 px `tileLine` border. Tray: `tray` colour, no shadow, no border. Radius `Radii.tile`, or `Radii.tileHalf` when `half`. The child is clipped to the radius. With `order != null` the tile wraps itself in `Enter(order: order)` (Task 3); until Task 3 lands, `order` is accepted and ignored.
- `InnerCard({Key? key, required Widget child, EdgeInsetsGeometry padding = const EdgeInsets.all(14)})`: `inner` colour, `Radii.inner`; light shadow `0 1px 2px rgba(22,23,27,.06)`, dark 1 px `tileLine` border.

- [ ] **Step 1: Write the failing tests** in `tile_test.dart` (use `host` from `test/support/host.dart`): `a plain tile is the card colour with a soft shadow in light` (the `DecoratedBox` decoration: `color == light.card`, two `boxShadow`s, `border == null`); `a plain tile has a line and no shadow in dark`; `a tray tile is the tray colour with no shadow`; `an inner card is the inner colour`; `a half tile has the smaller radius`; `a tile does not react to hover` (put a mouse over the tile with `t.createGesture(kind: PointerDeviceKind.mouse)`, `pump`; the decoration and the tile's `RenderBox` paint bounds equal those before hovering; no `MouseRegion` with a non-null `onEnter` inside `Tile`); `content with its own background stays inside the rounded corner` (as `test/design/card_test.dart`, for `Tile`). In `tokens_test.dart`: the three colours' values in both palettes.
- [ ] **Step 2:** Run `flutter test test/design/tile_test.dart test/design/tokens_test.dart` — FAIL.
- [ ] **Step 3:** Implement. **Step 4:** Run — PASS. **Step 5:** Commit `feat(design): tray and inner surfaces, Tile and InnerCard`.

### Task 3: The intro

**Files:** Create `lib/design/entrance.dart`; modify `lib/design/design.dart` (export), `lib/design/components/tile.dart` (use `Enter`), `lib/design/components/rolling_figure.dart`. Test `test/design/entrance_test.dart`, extend `test/design/rolling_figure_test.dart`.

**Interfaces — Produces:**
- `enum EntranceMode { lively, fade, off }` and `EntranceMode entranceModeOf({required bool lively, required bool reduceMotion})`: `off` when `reduceMotion`, else `lively` or `fade`.
- `class EntranceHost extends StatefulWidget { EntranceHost({required EntranceMode mode, required Widget child}); }` with `EntranceHostState.play()` (public, reached through a `GlobalKey<EntranceHostState>`) and `EntranceHostState.finish()`. It provides an `InheritedWidget` holding `int plays` and `EntranceMode mode`. `play()` adds one to `plays`; `finish()` tells every `Enter` below to jump to its end at once. Changing `mode` never plays by itself.
- `class Enter extends StatefulWidget { Enter({required int order, required Widget child}); }`. On each new `plays` value (and on its first build under a host with `plays > 0`) it runs one controller:
  - `lively`: waits `Motion.introStagger * order`, then over `Motion.intro` with `Motion.spring`: opacity 0→1 (clamped, opacity uses the curve clamped to 1), offset `Motion.introOffset`→0 downward, scale `Motion.introScale`→1.
  - `fade`: no wait, opacity 0→1 over `Motion.fadeIn` with `Motion.ui`, no offset or scale.
  - `off`, or no `EntranceHost` above, or `plays == 0`: the child as it is.
  - At rest the subtree holds no `Opacity`, `FadeTransition` or `Transform` from `Enter`. It never blocks hit testing (`IgnorePointer` is not used).
- `class EnterTiming { final int plays; final EntranceMode mode; final Duration start; }` and `static EnterTiming? Enter.timingOf(BuildContext)`: what the nearest `Enter` provides, `start` being its wait (`introStagger * order`). Later plans use it for bars, the line and rings.
- `RollingFigure`: when `Enter.timingOf(context)` gives a new `plays` in `lively` mode, and the text holds no `•`, it rolls every digit from 0 to its value, starting `start + Motion.introFigureDelay` after the play, using its existing `Motion.roll` / `Motion.rollStagger` roll. In `fade`/`off` mode, or with hidden amounts, it shows the value at once. A text change during the roll behaves as today.

- [ ] **Step 1: Write the failing tests** in `entrance_test.dart` (a test harness: `EntranceHost` with a `GlobalKey`, three `Enter(order: 0/1/2)` boxes of 100×50 in a `Column`):
  - `mode follows the setting and reduced motion` (all four combinations of `entranceModeOf`).
  - `lively tiles enter one after another`: `play()`, `pump()`; at `pump(Duration(ms: 100))` tile 0's opacity > 0 and tile 2's is 0; at 140 + 300 ms tile 2's offset is between 0 and 16 px.
  - `a lively tile overshoots then rests`: tile 0's scale at 303 ms (0.319 of 950) is within 0.005 of `0.965 + 0.035 * 1.124`; after `pumpAndSettle` no `Transform` or `Opacity` from `Enter` is in the tree.
  - `fade mode fades all at once without moving`: at 100 ms all three have the same opacity, none offset or scaled; done by 350 ms.
  - `off mode shows tiles as they are` (no animation widgets at any time).
  - `a tile takes taps while it enters`: an `onTap` on tile 2, tap at 50 ms — it fires.
  - `a rebuild does not replay`: after the intro, `pumpWidget` the same tree with other children text; no `Transform` appears.
  - `finish ends a half-way intro at once`: `play()`, `pump(100 ms)`, `finish()`, `pump()` — all at rest.
  In `rolling_figure_test.dart`: `an amount rolls in from zero` (inside a lively `Enter(order: 0)`, text `₺28.400`; at `160 + 100` ms after `play()` the figure is not a single `Text`; after settling it is); `hidden amounts do not roll in` (`₺•••`); `fade mode does not roll`.
- [ ] **Step 2:** Run `flutter test test/design/entrance_test.dart test/design/rolling_figure_test.dart` — FAIL.
- [ ] **Step 3:** Implement; `Tile(order:)` now wraps in `Enter`. **Step 4:** Run, plus `flutter test test/design` — PASS. **Step 5:** Commit `feat(design): staggered tile intro`.

### Task 4: Pages play the intro

**Files:** Modify `lib/features/screen_frame.dart`. Test `test/features/screen_frame_test.dart` (new).

**Interfaces — Consumes:** `EntranceHost`, `entranceModeOf` (Task 3), `prefsProvider`, `tabReselectProvider`. Reads `AppPrefs.livelyIntro` (Task 5); until Task 5 lands, use `true`. **Produces:** `ScreenFrame` wraps its `ListView` in an `EntranceHost`; pages need only give their tiles an `order`.

When a page plays (spec section 5): `ScreenFrame` plays on its first build, and each time its `TickerMode` turns from off to on (the tab or web page becomes the shown one; `StatefulShellRoute.indexedStack` turns off the tickers of hidden branches). On a tab reselect event it scrolls to the top as today and plays. When `TickerMode` turns off it calls `finish()`. Nothing else plays: not a rebuild, not data, not a `PopupRoute` sheet closing (it leaves `TickerMode` on).

- [ ] **Step 1: Write the failing tests** (a `ScreenFrame` with two `Tile(order:)` inside `host`, wrapped in a `TickerMode` the test toggles; `tabReselectProvider` from `lib/features/tab_reselect.dart`):
  - `the first build plays the intro` (tile 1 not at rest at 100 ms).
  - `showing the page again plays it again` (`TickerMode` off, settle, on: not at rest at 100 ms).
  - `leaving mid-intro finishes it at once` (on, 100 ms, off, `pump()`: at rest).
  - `a reselect plays it again` (`container.read(tabReselectProvider.notifier).tap(0)` with `TickerMode` on).
  - `a rebuild does not replay`; `closing a sheet does not replay` (open and close a `showMelfiSheet` page over the frame, then `pump(100 ms)`: at rest).
  - `reduced motion never plays` (`host(reduceMotion: true)`).
- [ ] **Step 2:** Run `flutter test test/features/screen_frame_test.dart` — FAIL. **Step 3:** Implement. **Step 4:** Run, plus `flutter test test/features test/app` — PASS (pages use no `order` yet, so nothing else moves). **Step 5:** Commit `feat(motion): pages play the tile intro`.

### Task 5: "Canlı açılış" setting

**Files:** Modify `lib/app/prefs.dart`, `lib/features/settings/appearance_page.dart`, `lib/features/screen_frame.dart` (read the pref). Test `test/app/prefs_test.dart`, `test/features/settings/settings_test.dart`, `test/features/screen_frame_test.dart`.

**Interfaces — Produces:** `AppPrefs.livelyIntro` (`bool`, default `true`), stored under key `lively_intro` as `'1'`/`'0'`, in `fromSettings`, `copyWith`; `PrefsNotifier.setLivelyIntro(bool)`. In Görünüm, an `MSwitchRow` after "Tutarları gizle", before "Dokunsal geri bildirim": label `Canlı açılış`, sub `Sayfalar açılırken karolar sırayla gelir.`

- [ ] **Step 1: Write the failing tests:** in `prefs_test.dart`, `the lively intro is on unless switched off` and add `livelyIntro` to `stored values are read` and `preferences persist`; in `settings_test.dart`, `Görünüm switches the lively intro` (the row's label and sub as above, tapping it stores `lively_intro = 0`); in `screen_frame_test.dart`, `with the setting off the page only fades` (no offset at 100 ms, opacity between 0 and 1) and `switching the setting does not replay the open page`.
- [ ] **Step 2:** Run those files — FAIL. **Step 3:** Implement. **Step 4:** Run — PASS. **Step 5:** Commit `feat(settings): Canlı açılış`.

### Task 6: The web sidebar as a tray

**Files:** Modify `lib/app/web_shell.dart` (`MelfiWebShell`, `WebSidebar`, `_SideItem`). Test `test/app/web_shell_test.dart`.

**Interfaces — Consumes:** `MelfiColors.tray`, `MelfiColors.inner`, `Radii.tile`, `Motion.segment`, `Motion.curve`.

- The sidebar sits 12 px in from the window's top, left and bottom, in `tray` colour with radius `Radii.tile`, no right border; the scaffold background stays `bg`.
- The selected page is shown by one pill behind the items (`Key('sidePill')`, `inner` colour, light shadow as `InnerCard`, dark `tileLine` border, radius 10) that slides to the selected item over `Motion.segment` with `Motion.curve`; with reduced motion it jumps. The selected item's text and icon keep `accent`. `_SideItem` loses its own `accentSoft` background. Shortcut letters, the payment dot and the Açık/Koyu switch stay.
- Hovering an item may tint its row (as today); the pill and the sidebar do not move on hover.

- [ ] **Step 1: Write the failing tests:** `the sidebar is a tray` (decoration colour `tray`, radius 22, its rect inset 12 px from the window); `the selected pill slides to the chosen page` (tap `Hareketler`; at 100 ms the pill's top is strictly between the Özet and Hareketler item tops; settled, equal to the Hareketler item's top); `the pill jumps with reduced motion`. Update `sidebar lists the six pages and navigates` only if it checks the old background.
- [ ] **Step 2:** Run `flutter test test/app/web_shell_test.dart` — FAIL. **Step 3:** Implement. **Step 4:** Run — PASS.
- [ ] **Step 5:** Run `dart format` on changed files, `flutter analyze` (no issues), and the whole suite `flutter test -r failures-only 2>&1 | tail -30` — all pass. Commit `feat(web): sidebar as a tray with a sliding pill`.

## After this plan

Two more plans follow, written once this base exists so they use its real names:
- **Bento Özet:** the phone and web Özet layouts (spec section 6), the Günlük/Birikimli chart with intro bars and line, the same-day comparison in the ledger model, the budget line in the save toast.
- **Bento sayfalar:** Hareketler, Cüzdan, Bütçe, Tekrarlayanlar and Ayarlar on tiles (spec section 7), including the phone sheet pages.
