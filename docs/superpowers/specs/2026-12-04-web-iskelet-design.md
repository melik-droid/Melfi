# Web iskeleti: ana alan ve yan sütun

Date: 2026-12-04. Status: drafted from the conversation (mockup `.superpowers/brainstorm/86996-1796415866/content/iskelet.html`, option A for Özet, the other pages as drawn).

## Intent

The user finds the web pages messy. Some pages leave big holes between tiles. Some use only half the width, and Cüzdan changes width when its tab changes. Each page builds its own grid today, so every page makes its own mistakes. The fix is one page skeleton for every web page, so the pages look alike and the layout stops depending on what the data happens to be.

The phone is not part of this work. Nothing on the phone changes.

## Goals

- Every web page uses the same two panes: a flexible **main area** on the left and a **side column** about 360 px wide on the right.
- Each pane stacks its own tiles from the top. The two panes never wait for each other, so no row leaves a hole under its shorter tile.
- A page keeps the same width whatever its tab, filter or data.
- When the content is too narrow for two panes, the page becomes one column (see Narrow web).

## Non-goals

- No change to the phone layout, the phone order or any phone test.
- No new data, figures or features beyond what is listed under the pages.
- No change to the sidebar, the top bar, the intro motion values or the colours.

## Anti-goals

These would make the work a failure even if every tile is in place:

- A hole that shows up again under some data, for example a past month, an empty month or a page with no limits.
- A page that changes width when its tab changes.
- Tiles that move on hover, or any pulsing or looping decoration (the user's standing rules).

## Constraints

- Flutter web, the same widgets as today: `Tile`, `InnerCard`, `TilePair`, `Enter`, `Gaps.tile`, `ScreenFrame` (content up to 1200 px, centred).
- No `LayoutBuilder` inside a `TilePair`, because `IntrinsicHeight` forbids it.
- Hidden amounts must still show no digit anywhere.
- Every change goes in with tests, TDD. The full suite must stay green.

## Approaches

- **A. Repair each page.** Fix the holes one page at a time and let the columns flow. It is quick, but the next unusual dataset opens new holes.
- **B. One skeleton for every page (chosen).** A shared two-pane page with a fixed side column. It is more work and changes some pages, but it removes the cause.

The user chose B.

## The skeleton

- **Two panes** when the content width is at least **840 px**, which is a window of about 1110 px:
  - The side column is `(0.3 × content).clamp(300, 360)` px wide: 360 at 1200 px of content, 300 at 840. The user chose a side column that narrows rather than an early switch to one column.
  - The gap is `Gaps.tile`. The main area takes the rest: about 828 px at 1200, about 528 px at 840.
- **The side column stays in view** (the user's choice). Only the main area scrolls; the side column scrolls on its own only when it is taller than the window. In practice the panes are two scroll views side by side under the top bar. That also keeps the main area lazy: an all-time search still builds one tile per month.
- Each pane is a column of tiles, top-aligned, spaced by `Gaps.tile`.
- **Intro order** reads top to bottom, alternating between the panes: main 1st, side 1st, main 2nd, side 2nd, and so on. When one pane has more tiles than the other, its extra tiles follow in order. No order is skipped or repeated. Tiles side by side inside one pane (Bütçe and Bugün, the Bütçe category grid, Ayarlar's two columns) each take their own step, left to right, row by row. *(My call, from the builder check.)*
- **Narrow web.** When the content is wide but under 840 px, the page is one column in the order each page lists below, which is today's stacked order. Today's in-between two-column layouts go away below 840: the Özet and Bütçe grids from 760 px, and Cüzdan's deck beside the panel. *(From the builder check; the narrowing side column keeps two panes down to about 1110 px windows.)*

## The pages

### Özet (option A)

- **Main area:**
  - The month tile.
  - Bütçe and Bugün side by side, each half the main width, as a `TilePair`. They share one height, so no hole opens under the shorter one; on a busy day Bütçe gets space inside it. *(My call, from the builder check.)*
  - Nereye gitti at full main width.
- **Side column:** Hesaplarda, Kartlar, Onay bekleyenler, Sıradaki.
- **In a past month:**
  - Bütçe, Onay bekleyenler and Sıradaki are left out, as today.
  - Bugün becomes "Son hareketler" and takes the full main width.
- **Fixes the user saw on this page:**
  - Sıradaki's amounts end at the tile's right edge. Today they hang in the middle.
  - Nereye gitti's bars use the full width of their row. Today they stop halfway.
- **Narrow web:** the stacked order Özet already uses today.

### Hareketler

- **Main area:** the search and filter tray, then the days tray, or in an all-time search the month trays.
- **Side column:**
  - A **Bu ay** tile with Net, Gelen and Giden stacked. It replaces today's totals strip.
  - The **Yaklaşan** tray, when it has rows.
- The Bu ay tile's title is "Bu ay" for the current month and the month's name otherwise (for example "Kasım 2026"). During an all-time search it keeps the viewed month's totals, as today's strip does. *(My call, from the builder check.)*
- **Narrow web:** Bu ay, controls, Yaklaşan, then the days.

### Cüzdan

- **Main area:**
  - The Kartlar · Hesaplar · Borçlar segment.
  - Under it, the open part's main content:
    - **Kartlar:** the selected card's panel. That is the limit, the dates, Ödeme gir and Harcama ekle, the instalments, Bu karttan, Kartı düzenle / Borcu düzelt and Kartı arşivle.
    - **Hesaplar:** the account list.
    - **Borçlar:** the debt list.
- **Side column:**
  - The part's figures:
    - Kartlar: Toplam borç and Kalan limit.
    - Hesaplar: Toplam bakiye with Aktar.
    - Borçlar: the debt figures the part shows today.
  - **Kartlar only:** the card deck. Choosing a card changes the panel on the left.
  - The part's actions (Sırala, + new). They move here from today's lonely row above the segment.
- **The width never changes between parts.**
- **Selection keeps today's rule:** with nothing selected the first card is shown, so the panel is never empty while there are cards. With no cards at all, the main area holds the "Henüz kart eklemedin." empty state in a tray and the side column holds only the part's actions. *(My call, from the builder check; it replaces the "Bir kart seç" tile of the first draft.)*
- **Narrow web:** today's stacked order. The segment comes first, then the figures, the deck and the panel.

### Bütçe

- **Main area:**
  - The total tile.
  - The category tiles in as many columns as fit at 240 px or wider. That is 3 at 828 px and 2 at 588 px. Rows are top-aligned.
- **Side column:** the Bütçesiz tray, without the 520 px cap added earlier.
- **With no limits:**
  - The main area shows a tile that says what the page is for: *"Sınır koyduğun kategoriler burada görünür. Yandaki listeden bir kategoriye bütçe koy."*
  - The Bütçesiz tray stays in the side column, with its sentence.
- **Error:** the "Bütçe açılamadı." tray sits in the main area.
- **Narrow web:** the total, the categories, then Bütçesiz, as today.

### Tekrarlayanlar

- **Main area:** the rules tray (the filter, the table, Yeni tekrarlayan).
- **Side column:** the Aylık sabit gider tile and the Aylık düzenli gelir tile, stacked, then Onay bekleyenler.
- **Narrow web:** today's order. That is pending, the two figures side by side, then the rules.

### Ayarlar

- **Main area:**
  - The four groups in **two flowing columns**: Uygulama and Cüzdan on the left, Kayıtlar and Veri on the right.
  - Each column stacks on its own, so no group waits for the one beside it.
- **Side column:** a **Görünüm** tile with the theme (Açık / Koyu / Sistem), Tutarları gizle and Kuruşları göster. It changes the same settings as Ayarlar > Görünüm, which stays in the Uygulama group.
- **Narrow web:** the Görünüm tile first, then the groups in one column.

## Left to the builder

- The name and API of the shared two-pane widget, and the file it lives in.
- How the intro orders are computed, as long as they follow the rule above.
- How the tests measure "no hole":
  - Within a pane, each tile's top equals the previous tile's bottom plus the gap.
  - Both panes start at the same top.
- Exact paddings and type inside new tiles (Bu ay, Bir kart seç, the Bütçe intro tile, the Görünüm tile), following the existing tile parts (`TileHead`, `Figure`, `InnerCard`).
- Which existing web tests change because tiles moved panes. Each change gets a ledger ruling.
