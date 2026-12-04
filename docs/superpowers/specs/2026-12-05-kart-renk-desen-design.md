# Card colours and patterns — design

Date: 2026-12-05. Short design (small change), approved in chat.

## Intent

The user wants many more colour and pattern choices for card faces. They
especially want the colours Turkish banks are known for, so a card can look
like the card it stands for.

## Decisions (user)

- More colours, including the iconic colours of Turkish banks.
- More patterns, and the pattern can be picked.
- No names on screen, and no names for the bank colours anywhere. The form
  shows round swatches only, as it does today ("önceki gibi sadece rengi
  görsek yeter").

## Decisions (mine, proposed in chat, not contested)

- **Colours.** The six existing colours keep their indexes 0–5, so stored
  cards do not change. Fifteen are added, 21 in all:
  - Four general colours: Bordo, Gül, Grafit, Altın.
  - Eleven colours inspired by banks, with colours only (no logos, no
    names):
    - Kırmızı: Ziraat and Akbank share one red.
    - Mavi: İş Bankası.
    - Lacivert: Yapı Kredi.
    - Açık mavi: Halkbank.
    - Yeşil: Garanti BBVA.
    - Açık yeşil: TEB.
    - Sarı, with dark text: VakıfBank.
    - Turuncu: ING.
    - Mor-bordo: QNB.
    - Mor: Enpara.
    - Turkuaz: Kuveyt Türk.
  - A colour that would sit next to an almost identical one is merged into
    it. Light colours use dark text.
  - The labels exist only for screen readers, and they are colour words.
- **Patterns.** Ten patterns. The three existing ones keep their indexes:
  - 0 yaylar
  - 1 çaprazlar
  - 2 dalgalar
  - 3 noktalar
  - 4 çizgiler
  - 5 kareler
  - 6 kıvrımlar
  - 7 halkalar
  - 8 zikzak
  - 9 düz (no pattern)
- **Form.** Under the preview, one wrap of colour swatches: the general
  colours first, then the bank colours. Under that, a wrap of small card
  thumbnails in the chosen colour, one per pattern. A new card starts on
  yaylar.
- **Existing cards keep their look.** A card with no stored pattern still
  gets the pattern its id gives it today.

## Storage

The cards table has `CHECK (theme BETWEEN 0 AND 5)`, so more colours need a
schema change. This is the first migration (schema 1 → 2):

- Add `pattern` as a nullable int. Null means "from the id", which is
  today's behaviour.
- Constraints: `theme BETWEEN 0 AND 63` and
  `pattern IS NULL OR pattern BETWEEN 0 AND 63`. That leaves room to add
  more without another migration.
- The migration rebuilds the cards table (Drift `alterTable`) with foreign
  keys off. It runs in one transaction and saves the version in that
  transaction, like `onCreate`.
- Backups from schema 1 restore as they are: the missing `pattern` column
  is left out. A schema-2 backup is "newer" to an old build, which is
  expected.
- An unknown index is drawn as the first colour or pattern, never a crash.

## Approaches considered

- **Chosen: a real migration with a `pattern` column.** It is honest
  storage and lifts the colour cap.
- **Store pattern and colour in settings rows keyed by card id.** This
  avoids a migration, but the colour cap stays at 6. The rows would also
  have to follow cards through backups, wipe and deletion.
- **Pack the pattern into `theme`.** This still hits the CHECK, so it needs
  the same migration and leaves an opaque value.

## Non-goals

- Bank logos or bank names.
- A custom colour picker.
- Changing the mini card colour dots elsewhere. They follow the colour
  automatically.
