# Kart Hareketleri Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** In Cüzdan > Kartlar: pull the stack apart, hold and drag a card to reorder, flick through several cards, pull a card down to go back to the stack, and move every open and close of the cards part onto the shared motion values.

**Architecture:** `CardStack` keeps its public shape and gains `onReorder`. Its pure rules go to `card_stack_math.dart`; the one gesture recogniser that must not steal page scrolling goes to `top_pull.dart`. `CardsSection` saves a reorder and offers undo. All timing comes from `Motion`.

**Tech Stack:** Flutter 3.50.1, `material_ui`, Riverpod. No new package. No schema change.

**Spec:** `docs/superpowers/specs/2026-12-01-kart-hareketleri-design.md`, values in `docs/design/hareket.md`.

## Global Constraints

- Everything binding in earlier stages holds: `material_ui` only, 44 px targets, hidden amounts show no digit, read repositories and the toast before the first `await`, every data change offers undo, haptics only through `Haptics` (`grab`, `select`), no overflow at 320×640 with text scale 1.6.
- Every duration and curve is a `Motion` constant; no literal in a widget. Open and close: `Motion.fold` with `Motion.ui`, closing the mirror of opening. After a release: `Motion.fly` with `Motion.fling`. Lift and drop: `Motion.press` with `Motion.ui`. Content fades: `Motion.fadeIn` (after `Motion.fadeDelay`) and `Motion.fadeOut`. No new value is added.
- `context.reduceMotion`: no scale, no spring, no height or position animation after a release; end states show at once; dragging still follows the finger.
- A short tap still opens or closes a card. Page scrolling is never taken away: a pull only counts when the page is at the top and the drag goes down.
- Run `dart format` only on files you changed. Test with `flutter test -r failures-only 2>&1 | tail -30`. Existing tests pass unchanged, except those that name a value this plan replaces (Task 2 updates them).

## Review Focus

1. The page is scrolled down and a finger drags down on the stack: the page scrolls, nothing spreads or returns (Tasks 4, 5).
2. A tap, or a drag that turns into a scroll, never reorders and never opens a card twice (Task 6).
3. The card list changes under a held card (a card archived, added, the wallet reloading): no crash, no duplicate key, the drag ends cleanly (Task 6).
4. Dropped back on the same slot, or a one-card stack: no save, no toast (Tasks 6, 7).
5. A fling or a tap during a fold or a settle, and reduced motion at every step: right end state, nothing left offset (Tasks 2–6).

---

### Task 1: Gesture rules

**Files:** Create `lib/features/wallet/card_stack_math.dart`. Test `test/features/wallet/card_stack_math_test.dart`.

**Interfaces — Produces:** `abstract final class CardStackMath` with static members:
- `const double resistance = 0.35`, `const int maxFlingCards = 7`, `const double projection = 0.25` (seconds).
- `double spreadStep(double pull, {required double maxStep})`: the gap between stacked cards (68 px at `pull` 0) for a pull of `pull` px; equals `68 + pull` up to `maxStep`, then grows by `resistance` of the rest.
- `int flingTarget({required int selected, required double dragPx, required double velocityPx, required double stepPx, required int count})`: the card a release settles on. Negative `dragPx` or `velocityPx` means forward. It moves only if `|dragPx| > 60` or `|velocityPx| >= 400` (today's rule), by `max(1, round(|velocityPx| * projection / stepPx))` cards, at most `maxFlingCards`, clamped to `0..count - 1`.
- `int slotAt(double top, {required double step, required int count})`: the slot a held card's top edge is over, `(top / step).round()` clamped.
- `bool returns(double progress, double velocity)`: a pull-down returns to the stack when `progress > 0.5` or `velocity >= 800` px/s with `progress > 0.1`.

- [ ] **Step 1: Write the failing tests:** `spread follows the finger then resists` (`spreadStep(0, maxStep: 233) == 68`, `spreadStep(100, ...) == 168`, `spreadStep(300, ...)` is `233 + (368 - 233) * 0.35`); `a slow 100 px drag moves one card`; `a slow 30 px drag stays`; `velocity 2000 at step 322 moves 2 cards`; `velocity 5000 moves 4`; `velocity 50000 is capped at 7`; `clamped at both ends`; `slotAt rounds and clamps`; `returns past half, or fast after a small pull, not a tiny slow pull`.
- [ ] **Step 2:** Run `flutter test test/features/wallet/card_stack_math_test.dart` — FAIL (file missing).
- [ ] **Step 3:** Implement the signatures above. **Step 4:** Run — PASS. **Step 5:** Commit `feat(wallet): rules for the card gestures` (with the spec and this plan).

### Task 2: Open and close on the shared values

**Files:** Modify `card_stack.dart` (mode controller, carousel settle), `cards_section.dart` (panel controller, figures and hint collapse), `wallet_screen.dart:152` (the segment that hides while a card is open). Update tests in `card_stack_test.dart`, `cards_test.dart`, `wallet_screen_test.dart`.

**Interfaces — Consumes:** `Motion`, `Unfold` (`wallet_motion.dart`). **Produces:** `CardStack.duration` is removed; nothing else public changes.

- Deck ↔ row: `_modeController` runs `Motion.fold` both ways and is read through `Motion.ui` (closing through `Motion.ui.flipped`).
- The detail panel, the totals and hint lines and the segment collapse through `Unfold` (`Motion.fold`, `Motion.ui`, mirrored close); the panel's content fades in after `Motion.fadeDelay` over `Motion.fadeIn` and out over `Motion.fadeOut`. The header-action `AnimatedSwitcher` and the part switcher stay as they are.
- Carousel settle after a release (`_springTo`, `_snapBack`): `animateTo` over `Motion.fly` with `Motion.fling`, no `SpringSimulation`; remove `_swipeSpring`, `_snapBackSpring`, `_selectSpring`. Tapping a neighbour moves over `Motion.fold` with `Motion.ui`.

- [ ] **Step 1: Write the failing tests** (in `card_stack_test.dart`): `selecting follows Motion.ui over Motion.fold` (tap `b`, `pump()`, `pump(100 ms)`: `c`'s `dx` is within 3 px of `20 + 322 * Motion.ui.transform(100 / 450)`; a further `pump(Motion.fold)` leaves it at 342); `closing is the mirror` (same with `Motion.ui.flipped` from the row); `a release settles over Motion.fly with Motion.fling` (a 100 px drag left released at rest; at 100 ms `a`'s offset from its final place is within 3 px of `322 * (1 - Motion.fling.transform(100 / 500))`). In `cards_test.dart`: `the panel opens over Motion.fold` (its visible height at 100 ms divided by its settled height is within 0.03 of `Motion.ui.transform(100 / 450)`) and `nothing is left offset after closing`.
- [ ] **Step 2:** Run these — FAIL. **Step 3:** Implement the changes above; update older tests that name 420, 400, 220 or springs. **Step 4:** Run `flutter test test/features/wallet` — PASS. **Step 5:** Commit `feat(wallet): cards open and close on the shared motion values`.

### Task 3: Flick through several cards

**Files:** Modify `card_stack.dart` (`_dragEnd`, `_step`). Test `card_stack_test.dart`.

**Interfaces — Consumes:** `CardStackMath.flingTarget`. **Produces:** `onSelect` is called once with the card the flick settles on.

On release, compute the target with `flingTarget`, call `onSelect(ids[target])`, and settle with `Motion.fly` and `Motion.fling` from the current position. `select` haptic once for every card the position passes while settling. A touch during the settle stops it (existing catch, unchanged). The detail panel switches to the target at release.

- [ ] **Step 1: Write the failing tests** (a five-card stack, `ids` extended in the test file): `a fast fling moves several cards` (fling left at 3000 px/s from `a`: `selected` is `c` or later and equals `CardStackMath.flingTarget` for the same inputs); `a slow drag still moves one`; `a fling at the last card stays`; `a haptic per passed card` (`recordHaptics`; flinging two cards logs two `selectionClick`); `a touch mid-settle stops it`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** Run `card_stack_test.dart` — PASS. **Step 5:** Commit `feat(wallet): a flick runs through several cards`.

### Task 4: Pull a card down to return to the stack

**Files:** Create `lib/features/wallet/top_pull.dart`. Modify `card_stack.dart`. Test `test/features/wallet/top_pull_test.dart`, `card_stack_test.dart`.

**Interfaces — Produces:** `class TopPullRecognizer extends VerticalDragGestureRecognizer { TopPullRecognizer({required this.atTop, super.debugOwner, super.supportedDevices}); final bool Function() atTop; }` It tracks a pointer only while `atTop()` is true and gives up (rejects) at the first move that goes up, so the page's own scrolling wins in every other case. `bool pageAtTop(BuildContext context)`: true when there is no `Scrollable` above or its pixels are at `minScrollExtent`.

In row mode (a card selected) a pull-down on a card drives `_modeController` from 1 toward 0 at the finger's pace (the cards fold back as one), over a pull of the card height. On release, `CardStackMath.returns(progress, velocity)`: true calls `onSelect(null)` and finishes the fold over `Motion.fly`/`Motion.fling`; false reopens the same way. A touch during it catches it.

- [ ] **Step 1: Write the failing tests:** in `top_pull_test.dart`: `claims a downward drag at the top`; `lets the page have an upward drag`; `lets the page have any drag when scrolled down` (the host is a `ListView` scrolled by 200). In `card_stack_test.dart`: `a short pull reopens`; `a long pull returns to the stack` (`selected` is null, cards 68 px apart again); `a fast short pull returns`; `a pull while the page is scrolled down scrolls the page` (`selections` empty, list offset changed); `caught mid-pull`; `reduced motion: pull still follows, release ends at once`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement and wire the recogniser into the stack's `RawGestureDetector` beside the horizontal drag. **Step 4:** Run the two files — PASS. **Step 5:** Commit `feat(wallet): pull a card down to return to the stack`.

### Task 5: Pull the stack apart

**Files:** Modify `card_stack.dart`. Test `card_stack_test.dart`.

**Interfaces — Consumes:** `TopPullRecognizer`, `CardStackMath.spreadStep`.

In deck mode a pull-down on the stack sets a `_spread` pull (px) that spaces the cards by `spreadStep(pull, maxStep: cardHeight + 12)`; the stack's height follows. On release it goes back to 0 over `Motion.fly` with `Motion.fling`; it never stays open. A tap still selects. In the web side-by-side layout (`markedId` set) there is no spread.

- [ ] **Step 1: Write the failing tests:** `pulling down opens the gap with the finger` (after dragging 60 px, `b.dy - a.dy` is `68 + 60` ±1); `the gap stops at a full card and resists` (a 400 px pull gives a gap between `233` and `233 + 0.35 * 167`); `release closes it over Motion.fly` (at 100 ms the gap is within 3 px of `68 + (pulled - 68) * (1 - Motion.fling.transform(100 / 500))`; settled it is 68); `scrolled down: no spread`; `a tap still selects`; `reduced motion: closes at once`; `marked layout: no spread`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** Run `card_stack_test.dart` — PASS. **Step 5:** Commit `feat(wallet): pull the stack apart`.

### Task 6: Hold and drag to reorder

**Files:** Modify `card_stack.dart` (new `onReorder`); create `lib/features/wallet/card_stack_reorder.dart` for the held-card state if `card_stack.dart` grows past 700 lines. Test `test/features/wallet/card_stack_reorder_test.dart`.

**Interfaces — Consumes:** `CardStackMath.slotAt`. **Produces:** `CardStack({..., this.onReorder})` with `final ValueChanged<List<String>>? onReorder;` called once on drop with the new id order, only when the order changed.

Touch: holding a card for the system long-press time lifts it (scale 1.03 and a stronger shadow over `Motion.press`/`Motion.ui`, `Haptics.play(Haptic.grab)`); it then follows the finger vertically 1:1. Mouse: a press followed by about 8 px of movement starts the same drag without waiting. Each time the held card's slot changes (`slotAt`), the others move to their new slots over `Motion.fold`/`Motion.ui` and `Haptics.play(Haptic.select)`. Within 56 px of the viewport's top or bottom the enclosing `Scrollable` scrolls by itself. Drop: the card settles into its slot over `Motion.fly`/`Motion.fling` and lowers over `Motion.press`, then `onReorder` is called. If the ids change during the drag, the drag ends where it is without calling `onReorder`. No `onReorder` (null), a stack of one card, or row mode: no reorder.

- [ ] **Step 1: Write the failing tests:** `holding lifts the card with a grab haptic`; `a tap does not lift`; `dragging past the next card moves the others and clicks once`; `dropping reports the new order once` (`['b', 'a', 'c']`); `dropping on the same slot reports nothing`; `a mouse drag starts after the slop without waiting`; `moving before the hold time scrolls instead` (host in a `ListView`: offset changed, no lift); `the page scrolls at the edge while held`; `the list changing mid-drag ends the drag without a report`; `no reorder without onReorder, with one card, or side by side`; `reduced motion: no scale, the others move at once`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** Run the file and `card_stack_test.dart` — PASS. **Step 5:** Commit `feat(wallet): hold a card to reorder`.

### Task 7: Save, undo and screen readers

**Files:** Modify `lib/data/repos/cards_repo.dart`, `cards_section.dart` (both layouts pass `onReorder`), `card_stack.dart` (semantics). Update `test/support/wallet.dart` (`FakeCards`). Test `test/data/repos_test.dart` (where `reorder` is already tested), `test/features/wallet/cards_test.dart`, `wallet_wide_test.dart`.

**Interfaces — Produces:** `Future<void> CardsRepo.restoreOrder(Map<String, int> sortOrders, CardSort sort)`: in one transaction, writes each card's `sortOrder` and `setCardSort(db, sort)`. `FakeCards` records `restoreOrder ...`.

`CardsSection` handles `onReorder(ids)`: before the first `await` read the repo, the toast, each card's `card.sortOrder` and the current `sort`; call `repo.reorder(ids)`; show an `undoToast` ("Sıra değişti", or "Sıra elle ayarlandı" when the sort was not manual) whose action calls `restoreOrder` with the captured values; a failure shows `failedToast`. Each card also exposes custom semantics actions "Yukarı taşı" and "Aşağı taşı" that call `onReorder` with the neighbour swapped (absent at the ends) and announce the new place ("Maximum 2. sırada").

- [ ] **Step 1: Write the failing tests:** repo: `restoreOrder puts back sort orders and the sort kind`. Screen: `a reorder saves and offers undo` (calls `reorder [b, a]`, toast "Sıra değişti"); `from "Borca göre" it says the order is manual and undo restores the kind`; `undo restores the captured sort orders`; `a failed save says so`; `a slow save still offers undo` (the existing delay helper); `the semantic action moves a card and the ends have none`; `the wide layout reorders by mouse drag`.
- [ ] **Step 2:** FAIL. **Step 3:** Implement. **Step 4:** Run `flutter test test/features/wallet test/data` — PASS. **Step 5:** Commit `feat(wallet): save a reorder and offer undo`.

### Task 8: Document the values and check everything

**Files:** Modify `docs/design/hareket.md`, `docs/superpowers/specs/2026-12-01-kart-hareketleri-design.md` (status line only if changed).

- [ ] **Step 1:** In `hareket.md`, under "Sonraki aşama: birlik", record that the Cüzdan kart ve panel hareketleri moved (list of what maps to what: deck fold `fold`/`ui`, panel `fold`/`ui` with `fadeIn`/`fadeOut`, release `fly`/`fling`, lift `press`/`ui`, neighbours `fold`/`ui`) and what is still hand-written in Cüzdan (part switcher, header actions, `RollingSwap`, swatch scale).
- [ ] **Step 2:** Run `dart format` on changed files, `flutter analyze` (no issues) and the whole suite `flutter test -r failures-only 2>&1 | tail -30` — all pass; name any red test in the report.
- [ ] **Step 3:** Build `flutter build web --release`, serve `build/web` on a free local port, and look in Chrome at 400 px: pull the stack, hold and move a card, flick through the cards, pull a card down, light and dark theme, and at 1280 px the mouse drag. Reload `main.dart.js` with `fetch('main.dart.js', {cache: 'reload'})` after a rebuild.
- [ ] **Step 4:** Update the memory note `melfi-devam.md` (state, uncommitted or committed, not on the phone). Commit `docs: card motion values`.
