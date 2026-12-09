# Landing page: melfi.melik.dev

Date: 2026-12-09. Status: the owner approved the design canvas ("bu haliyle onay, bunu uygula"). The canvas is a Claude Design artifact (`Melfi tanıtım sayfası`); this document records what the code builds from it.

## Intent

A one-page introduction to Melfi for people who have not seen it: what it does, a live taste of the real screens, and where to get it (web app, Android APK, source). Modelled on how Cortex presents itself, but with two things of its own: the month strip and the instalment/statement toy.

## What the page does

- **Header:** logo, TR/EN switch, GitHub link, "Open the app". Language follows the browser on first visit (Turkish, else English), then the choice is remembered. The page text is the only thing translated; the app UI stays Turkish for now.
- **Hero and demo window:** an interactive copy of the app's Özet screen with invented figures. N opens a quick-add dialog that highlights what it reads and shows chips; ⌘K or Ctrl K opens a command palette (it never saves a typed line); the eye and moon buttons hide amounts and switch theme.
- **Month strip:** after the hero, a strip sticks under the header. It shows the 30 days of November and the money left on the day the reader has scrolled to, rolling like the app's figures. Days after the 24th are marked as an estimate. Each section is pinned to a day (`data-day`); the strip interpolates between them.
- **Sections:** why I built it, three steps, the instalment and statement toy, the rest of the month (instalments, recurring records, budgets, debts, summary), the phone, release notes, closing call to action.
- **Instalment toy:** purchase day, statement day (1–31, short months clamp the cut to the month's last day) and 1, 3 or 6 instalments decide which of seven months carry a part. It follows `installmentCuts` in `lib/domain/installments.dart`.
- Motion follows `docs/design/motion.md`; with reduced motion nothing slides or rolls.

## Constraints

- Static files only, no build step, served by Cloudflare Workers assets on `melfi.melik.dev` (a second Worker, `melfi-site`; the app keeps `app.melfi.melik.dev`).
- No tracking, no third-party requests at runtime: fonts and the two small libraries are vendored.
- Money on the page is an illustration. The demo states what it assumes: card purchases do not reduce "Hesaplarda"; an instalment purchase counts its first part in the month of its first statement.

## Approaches considered

1. **Vanilla JS with hand-written DOM updates.** Rejected: the demo has dozens of derived values; hand-wiring them invites drift from the canvas.
2. **A framework with a build step (Astro, Vite).** Rejected: a build and a lockfile for one page that changes rarely.
3. **Preact and htm, vendored, no build (chosen).** The canvas logic is a class component with `state` and `renderVals()`; it ports almost unchanged and the page runs straight from `site/public/`.

## Parts

- `site/public/index.html`, `style.css`, `app.js` (state and logic), `view.js` (the markup as an htm template), `logic.js` (pure functions, unit tested), `vendor/` (preact 10, htm 3), `fonts/`, icons.
- `site/wrangler.jsonc`, `.github/workflows/site.yml` (deploys when `site/**` changes on `main`).
- `site/test/logic.test.mjs` (`node --test`) and a browser smoke check.

## Left open

- "Why I built it" is a placeholder until the owner writes two or three sentences.
- The Android Auto Backup decision is unrelated and stays open.
