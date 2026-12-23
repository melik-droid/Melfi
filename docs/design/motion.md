# Melfi motion values

The source for new animations in the app (2026-12-01, requested by the owner). New motion takes its values from here; a duration or curve that is not listed is written here first. In code these are `Motion` in `lib/design/tokens.dart`. Mockup: `docs/design/mockups/2026-12-01-hareket.html`. The curves come from the motion rules of the `stageshow` skill.

## Curves

| Name | `cubic-bezier` | Used for |
|---|---|---|
| `Motion.ui` | 0.3, 0.75, 0.1, 1 | On-screen response to a touch: opening, closing, a row making room, page change |
| `Motion.fling` | 0.25, 1, 0.5, 1 | What leaves the finger: swipe to dismiss, settling back |
| `Motion.travel` | 0.45, 0, 0.1, 1 | What goes from one place to another: a rolling digit, a flying item |
| `Motion.arrive` | 0.25, 0.8, 0.25, 1 | A large item coming from nowhere (0.8–1 s). Not used yet |
| `Motion.curve` | 0.32, 0.72, 0, 1 | Existing: bottom sheet, sliding selector, cards |
| `Motion.toastCurve` | 0.23, 1, 0.32, 1 | Existing: toast, chart bars |

## Durations and sizes

| Name | Value | Used for |
|---|---|---|
| `Motion.fold` | 450 ms | A section or row growing and shrinking in height; sheet page height and slide |
| `Motion.fadeIn` | 350 ms, 80 ms delay (`Motion.fadeDelay`) | Incoming content |
| `Motion.fadeOut` | 250 ms | Outgoing content |
| `Motion.fly` | 500 ms | Swipe to dismiss and settling back |
| `Motion.roll` | 700 ms | A rolling digit; characters swapping with `***` when amounts are hidden or shown (starts from the right, `rollStagger` apart, the width flows too) |
| `Motion.rollStagger` | 35 ms | Delay between digits, starting from the right |
| `Motion.scrub` | 180 ms | A line that follows the finger |
| `Motion.pageShift` | 28 px | How far an incoming page inside a sheet slides |
| `Motion.press` | 120 ms | Existing: press response |
| `Motion.sheet` / `segment` / `toast` | 380 / 300 / 320 ms | Existing |

## Rules

- Nothing appears or vanishes at once; what arrives makes its room, what leaves closes the gap.
- Only the part that changed moves (an unchanged digit stays still).
- What the finger drags follows 1:1 and can be caught mid-way.
- The response starts with the touch.
- Parts of one event move together; items in sequence are 40–80 ms apart.
- On a bulk change such as month, filter or search, rows do not animate one by one.
- When the system asks to reduce motion, there is no sliding or scaling.
- When motion ends, nothing shifts.
- Existing animations are not moved to the new values in the "motion on the phone" work.

## Next stage: one language

Decision (2026-12-01, owner): existing animations will also move to these values in later stages, so the app has a single motion language. In scope: every place using `Motion.curve`, `toastCurve`, `sheet`, `segment`, `toast` or `press`, and durations and curves written by hand inside widgets (above all the card and panel motion in Cüzdan). When moving one, pick its match in this file; if there is none, add it here first.

### Cüzdan cards moved (2026-12-02)

The motion of Cüzdan > Kartlar now uses these values (`docs/archive/specs/2026-12-01-kart-hareketleri-design.md`):

| What | Duration | Curve |
|---|---|---|
| Opening and closing between the stack and side by side; the detail panel, the total and hint row, running installments, hiding the section selector | `fold` | `ui` (closing uses `ui.flipped`, the mirror of opening) |
| The panel's content | on opening `fadeIn` after `fadeDelay`; on closing `fadeOut` | `ui` |
| A neighbouring card making room; sliding when a neighbour is tapped | `fold` | `ui` |
| Settling after release: a flick, landing on one of the two spreading stops (stacked, open), an unfinished return to the stack, dropping while reordering | `fly` | `fling` |
| A held card lifting (grow and shadow, scale 1.03) and coming down | `press` | `ui` (`ui.flipped` on the way down) |

No new duration was added for the lift: holding is a press response. While dragging, `fold` at 450 ms may feel slow for neighbours making room; if it does, the value changes here.

Still written by hand in Cüzdan: the Kartlar/Hesaplar/Borçlar change, the header buttons swapping, `RollingSwap` (changing text in the detail panel), the scale of colour swatches, the account and debt parts.

## Liveliness (2026-12-04)

The entrance motion from the bento work (`docs/archive/specs/2026-12-04-bento-canlilik-design.md`, owner: "the phone app felt very lifeless"). When a page opens, tiles arrive one after another with a spring, charts and rings fill, amounts roll up from zero.

| Name | Value | Used for |
|---|---|---|
| `Motion.spring` | spring with damping 0.55, overshoots about 12% | A tile settling into place |
| `Motion.intro` | 950 ms | One tile's entrance: opacity, from 16 px below, from 96.5% size |
| `Motion.introStagger` | 70 ms | Delay between tiles; top to bottom, left to right |
| `Motion.introOffset` / `introScale` | 16 px / 0.965 | Where and at what size a tile starts |
| `Motion.introFigureDelay` | 160 ms | Amounts start rolling from zero this long after their tile (`roll`, `rollStagger`) |
| `Motion.barGrow` | 800 ms, `spring` | Bars growing from the bottom |
| `Motion.barStagger` | 22 ms | Delay between bars |
| `Motion.lineDraw` | 1100 ms, `travel` | A line drawn left to right; its end dot then appears with `fadeIn` |
| `Motion.fillStagger` | 60 ms | Between rings, ratios and limit bars; filling takes `roll` with `travel` |
| `Motion.introWindow` | 3000 ms | The shared entrance clock runs this long; a late tile (data loaded afterwards) joins where the clock is |
| `Motion.introMaxOrder` | 20 | The latest slot: later tiles arrive with it, the last tile starts at 1400 ms and settles within the clock |

Spring: `f(t) = 1 − e^(−6.5t)·(cos 9.86t + 0.659·sin 9.86t)`, divided by `f(1)`. Starts at rest, reaches 1.124 at t≈0.32, then settles.

**When it plays:** on the first page when the app opens, on moving to a tab or web page, on tapping the open tab again. **Does not play:** on a month, filter or search change, when a sheet closes, when a page redraws; the existing motion (rolling digits, opening rows) works there. Changing tab mid-way ends the entrance at once.

**The "Canlı açılış" setting** (Ayarlar > Görünüm, on by default) changes only the entrance: when off, the entrance is a single `fadeIn` and amounts and charts show their values directly. Motion in response to touch is not affected. When the system asks to reduce motion, the entrance does not play.

Rules:
- 22 ms for bars is an exception to "items in sequence are 40–80 ms apart": 30 bars at 40 ms would exceed 1.2 s.
- A tile itself does not move on hover (no lift, no shadow change). Only real interactions inside it respond.
- No endlessly looping decoration: no pulse, wave or shimmer ("looks very generic and AI-made").
- Pages that open as pages (Tekrarlayanlar and Ayarlar on the phone) play no entrance: the page sliding open is enough, tiles stay put.

### Web skeleton (2026-12-04)

Web pages have two panes: the main area on the left, a side column on the right (`docs/archive/specs/2026-12-04-web-iskelet-design.md`).
- The entrance order alternates between panes: the first tile of the main area, the first of the side column, the second of the main area, and so on. Tiles side by side within a pane arrive left to right.
- The side column stays put: only the main area scrolls with the page; a side column taller than the window scrolls on its own. Tapping the open tab again returns both panes to the top.

### First launch (2026-12-22)

The steps before the app (`features/onboarding/`) use the values above; none was added.
- The object of a step arrives with `spring` over `intro`, from `introOffset` and `introScale`. The one before it goes with `fadeOut`.
- The panel's height and the colours behind it change with `fold`. Its pages slide by `pageShift` and fade, onwards to the left, back to the right.
- When the keyboard opens, the panel follows it and the object shrinks with the space that is left.
- The bar of a download moves with `fold` to each new count.
- With reduced motion everything is in its place at once.
