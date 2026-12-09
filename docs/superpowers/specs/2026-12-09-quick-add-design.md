# Quick add on N, commands on ⌘K

Date: 2026-12-09. Status: the owner asked for the behaviour in chat ("N should work like Todoist's or Cortex's task add, not both N and ⌘K", "add income to the ⌘K menu, and change the app too") and saw it drawn on the landing page canvas. This document records what was built.

## Intent

Today the web app has two doors to the same thing: **N** opens the full entry sheet, and **⌘K** opens a palette that also saves a typed line such as `450 migros maximum 3 taksit`. The owner finds the palette that adds records confusing. After this change each key has one job.

- **N** (and the top bar's "Gider ekle" button) opens a **quick-add dialog**: one line, the way you would say it. The words it understands are highlighted inside the field and listed as chips underneath. Enter saves, Esc closes.
- **⌘K** opens a **command palette** that only runs commands: go to a page, **Gider ekle**, **Gelir ekle** (new), switch theme, hide or show amounts. It no longer saves a typed line.

## Goals

- N opens the quick-add dialog on the web layout, whenever the user is not typing.
- The dialog reads amount, note, card or account, instalments and, new, the day (`dün`, `bugün`), using the existing parser.
- The parts it recognises are coloured in the field itself (amount, card or account, instalments, day) and shown as chips (amount, category, payment, day, instalments).
- Saving, the undo toast, the default payment, the "instalments only on a card" rule and the single-save guard behave exactly as the palette's quick entry did.
- "Gelir ekle" in the palette opens the full entry sheet on its income side. It is the same sheet the phone's "Gelir" button opens.
- The dialog has an "Ayrıntılı" button that opens the full entry sheet for what the line cannot say.

## Non-goals

- No income quick-add. Income goes through the full sheet.
- No other date words (`evvelsi gün`, `geçen cuma`) and no `#category` syntax.
- No colouring of the word that picked the category; the chip shows the category.
- The phone is unchanged: it has no palette, and its buttons still open the sheet.
- The sheet buttons inside pages (Hareketler, Cüzdan) still open the full sheet.

## Approaches considered

1. **Keep one palette, hide the quick line behind a prefix.** Rejected: still two ways to add in one place, which is what the owner objected to.
2. **A separate dialog for N, a commands-only palette for ⌘K (chosen).** Matches Todoist and Cortex, and reuses the palette's route, save path and tests.
3. **Make N open the full sheet with a "quick" mode.** Rejected: the sheet is a form; the point is a line you type once.

## Parts

- `lib/domain/quick_entry.dart`: `QuickEntry` gains `daysAgo` (0 or 1) and `tokens` (kind, start, end in the typed text). Day words are cut from the note.
- `lib/features/quick_add/quick_add.dart`: `openQuickAdd(context)`, the dialog, the highlighting controller and the chips. The save logic moves here from the palette.
- `lib/features/palette/command_palette.dart`: commands only, a "Gelir ekle" row, placeholder "Komut ara".
- `lib/app/shortcuts.dart`, `lib/app/web_shell.dart`, `lib/app/app.dart`: N and the top bar button call `openQuickAdd`; the shortcut list says "Komutlar" for ⌘K.

## Left to the builder

Visual details of the dialog (spacing, chip look) follow the palette and the landing page canvas.
