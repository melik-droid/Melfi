# Savings and wish list (Birikim)

Date: 2026-12-18. Status: approved by the owner (prototype and decisions).

Prototype (approved): https://claude.ai/artifact/Uj9ZRkMj2Uin14eYDt5LPy. Phone boards A–H and E2, dark A/B/D, and the web row W1–W4. Where this document and the prototype disagree, this document wins.

## Why

The owner wants to save toward things and keep a list of things to buy, then buy one when ready, without the money leaving the bank account it sits in. Buying must become an ordinary expense, so the rest of the app (Hareketler, Bütçe, Cüzdan) keeps working unchanged.

## Goals

- A new **Birikim** section: goals (a name and a target amount) and a wish list (products).
- Setting money aside ("Ayır") for a goal or a product, and taking it back ("Geri al").
- Buying a product through the existing expense flow, prefilled.
- Showing reserved money on Cüzdan account rows.
- Phone and web layouts, light and dark.

## Non-goals

- Investments, assets, live prices: the postponed design in `docs/design/prototype/` (Birikim.dc.html and others) stays postponed. Never delete it.
- The 30-day purchase queue and the old Plan tab.
- Fetching prices or pictures from a product link.
- Notifications about goals.

## Anti-goals

- Set-aside money must never change an account's balance. The balance stays the bank's number.
- No red for negative results. A shortfall is shown as a number ("₺1.500 eksik").
- No decorative motion, no icon badge on every row (see [[feedback-no-ai-look]]).

## Concepts

- **Goal** (`hedef`): name, target amount. Progress is "₺12.000 / ₺30.000" with a thin bar.
- **Wish item** (`istek`): name, price, need or want (required), optional link and note, and a "Hedef yap" switch. When the switch is on, the item collects set-asides and shows a progress bar like a goal. Need is a cobalt dot (accent); want is a neutral grey dot (`disabled`). A small legend explains the dots.
- **Set-aside** (`ayırma`): a dated amount held for one goal or one item in one account. A positive amount sets money aside. A negative amount takes it back.
- **Reserved in an account**: the sum of the set-asides in that account whose goal or item is still active.

## Decisions

1. **Ayır.** The money stays in the chosen account. The optional "Başka hesaba aktar" switch first writes a real `transfer` movement from the chosen account to a target account. The set-aside is then held in the target account.
2. **Geri al (take back).** This is available on the goal card and in the detail sheet. Pick an amount and one of the accounts that holds money for this goal or item. The most you can take back is what that account holds for it. It writes a negative set-aside and no movement. It is disabled when nothing is set aside.
3. **Remove a record.** Each history row in the detail sheet has a remove button ("Bu kaydı kaldır"). It deletes that set-aside or take-back record. It never deletes the transfer movement; the toast says "Aktarım Hareketler'de duruyor" when there was one. A toast after Ayır or Geri al offers "Geri al" (undo) for 4.5 s.
4. **Satın al (buy).** This opens the expense sheet prefilled with the item's name as the note, its price, and a category guessed from the name. The guess uses the categories' keywords; with no match the category is Diğer. The price can be edited.
   - The payment has two choices, "Hesaptan" and "Kartla".
   - With "Hesaptan", the preselected account is the one that holds the most set-aside money for the item. The info line says "₺6.000 ayrılmış para bu gidere sayılacak".
   - With "Kartla", the existing card and installment choices apply. The info line says the reserved money is released and stays in the accounts.
   - On save, the item moves to "Alındı" with the expense amount and date, and its set-asides stop counting. They are released and kept for history.
5. **Vazgeç (drop).** The item moves to "Vazgeçtiklerim" and its set-asides are released. The section header shows the total of dropped prices, and the open section says "Bu para harcanmadı."
6. **Kullandım (use a goal).** Goals have no buy flow, because their money is spent in many small expenses. "Kullandım" archives the goal and releases its set-asides.
7. **Account rows (Cüzdan).** The big number stays the real balance. Under the account name a secondary line says "₺12.400 ayrıldı · ₺29.900 serbest". When reserved exceeds the balance it says "₺21.500 ayrıldı · ₺1.500 eksik" instead. Nothing changes on its own.
8. **The Hedefler tab lists only goals.** Wish items that are goals stay in the wish list. "Toplam ayrılan" at the top counts both. The sub line reads "3 hedef · 4 istek" (active counts).
9. **Özet does not change** (my call): reserved money is not subtracted anywhere on Özet. A purchase counts toward the month's budget like any expense.
10. **Several accounts per goal** are allowed. The detail history shows each account's monogram.

## Screens

Phone (390 wide):
- **Bottom bar.** It gets five tabs: Özet, Hareketler, Cüzdan, **Birikim** (Lucide `piggy-bank`), Bütçe.
- **Birikim page.** The header has the title and an add button ("Hedef ekle" or "İstek ekle", depending on the tab). Below it:
  - a total tile: "Toplam ayrılan", a rolling figure, and the counts;
  - a segmented control, Hedefler / İstek listesi;
  - in Hedefler, goal tiles, each with Geri al (only when it holds money), Ayır, the bar, "₺X kaldı" and the percentage;
  - in İstek listesi, a Tümü / İhtiyaç / İstek filter, the item list, then the collapsed "Alındı (n)" and "Vazgeçtiklerim (n) · ₺total" sections.
  A complete item shows "· Tamamlandı" and a primary "Satın al" button in place of its price.
- **Sheets:**
  - **İstek ekle** and **Hedef ekle**: name, amount, need/want, link, note, "Hedef yap". Hedef ekle has only name and target.
  - **Ürün ayrıntısı**: price, kind, link, note, progress, history. The actions differ:
    - an item that is a goal: Satın al, then Ayır and Geri al side by side, then Vazgeç;
    - an item that is not a goal: a "Hedef yap" switch, Satın al, Vazgeç;
    - a goal: Ayır, Geri al, Kullandım.
  - **Para ayır**, **Hedeften geri al**, and the prefilled **Gider ekle**.
- **Empty states:** "Henüz hedef yok." with "Hedef ekle", and "İstek listen boş." with "İstek ekle".

Web (wide):
- **Menu.** The side menu gets **Birikim** between Cüzdan and Bütçe, matching the phone order. The top bar is the same as on the other pages.
- **Top row.** Three tiles: Toplam ayrılan; Hedeflerde (sum / sum of targets, with a bar); İstek listesi (count, need/want counts, dropped total).
- **Below.** Two columns, 5:7. Left: the Hedefler tile with "Hedef ekle". Right: the İstek listesi tile with the filter, "İstek ekle", the rows (the item's bar sits inside the row) and the two closed sections.
- **Sheet placement.** Item and goal detail opens as the side panel (`SheetPlacement.panel`). The other sheets open as the centred dialog.

Command palette (⌘K) gets "İstek ekle" and "Hedef ekle". The N key stays the expense quick add ([[melfi-quick-add-keys]]).

## Data (schema 3)

New synced tables (with `SyncColumns`, soft delete):

- `savings_goals`: `name`, `target_kurus` (> 0), `status` (`active` | `used`), `closed_at`.
- `wish_items`:
  - `name`, `price_kurus` (> 0), `need` (bool), `link` (nullable), `note` (nullable), `is_goal` (bool);
  - `status` (`active` | `bought` | `dropped`), `closed_at`;
  - `bought_kurus` (nullable, the expense amount);
  - `movement_id` or `purchase_id` (nullable, the purchase expense: a single movement, or an installment purchase).
- `set_asides`:
  - exactly one of `goal_id` and `wish_item_id`;
  - `account_id`, `amount_kurus` (non-zero; negative = take back), `date`;
  - `transfer_id` (nullable, the movement written by "Başka hesaba aktar").

Rules kept in the repository: per goal or item and account, the running sum never goes below zero. Released set-asides are not deleted; "reserved" only counts those whose parent is `active`.

Migration 2 → 3 creates the three tables (dump the schema and generate the test helpers, as for schema 2).

Backups: a backup from schema 1 or 2 has no rows for the new tables. Restoring it treats them as empty instead of "broken". Keep a schema 2 backup fixture in the tests.

## Motion

All values come from `docs/design/motion.md`:
- the segment and filter pill: `segment` / `curve`;
- sheets: `sheet` / `curve`;
- a row leaving after buy, drop or use, and the closed sections opening: `fold` / `ui`, and the rows below close the gap;
- the progress bar filling: `fold` / `ui`;
- the total and account figures: the existing `RollingFigure`.
No loops; with reduced motion, nothing slides or scales.

## Left to the builder

- The layout of the repositories and providers, and the routes: `/birikim` is a new shell branch, and the tab and web-page indexes shift.
- The Lucide glyphs that are missing from the generated subset (`piggy-bank`, `undo-2`, `external-link`): add them through `tool/gen_icons.dart`.
- How the entry sheet takes a prefill for a new entry, and how the purchase save and the item update share one transaction.
- What happens to a bought item when its expense is later deleted in Hareketler. My call: nothing; the item stays in Alındı (movements are soft deleted, so the link stays valid).
- Deleting an account that holds set-asides. My call: the confirm text says so, and those set-asides are released.
- Editing and deleting (not in the prototype). My call:
  - An edit button in the detail sheet header opens the add form, prefilled.
  - From that form a goal can be deleted, which releases its set-asides.
  - An item's "Hedef yap" switch can be turned off there only while nothing is set aside.
- Turkish and English strings for everything above.
