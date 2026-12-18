# Landing site: Birikim and release notes that update themselves

Date: 2026-12-18. Short design (a small change).

## Why

The app gained Birikim in v0.3.0. The landing site (`melfi.melik.dev`, `site/`) still shows the four-tab app, has no word about Birikim, and its release notes and "v0.2.0, erken sürüm" label are typed by hand, so every release left them behind. The owner wants Birikim on the site like the other features and the release notes and version to follow each release without hand edits.

## Goals

- **Release notes, automatic:**
  - The "Sürüm notları" list shows every released version with a date and up to three short lines, in the page's language.
  - The version label next to the download buttons shows the latest release.
  - Both come from the changelog, the same source as the GitHub release notes, and are updated whenever a release is published.
- **Birikim feature card:**
  - A sixth card in "Ayın geri kalanı da hesapta", like the others: a title, one sentence and a small static picture.
- **Demo window and phone:**
  - The demo window's side menu and the phone mockup's bottom tabs include Birikim, in the app's order: after Cüzdan, before Bütçe.

## Non-goals

- A Birikim demo or toy of its own (the owner: "diğerleri gibi olsa yeterli").
- Reading GitHub from the visitor's browser.
- Changing how the GitHub release notes themselves look, beyond the new short list at the top.

## Approaches

- **A. At release, as a static file (chosen by the owner).** The site deploy reads the short notes and writes them into a file the page loads. No request to GitHub from the browser, so it is fast, it does not depend on GitHub's rate limits, and the Turkish page gets Turkish notes. The cost is three short lines to write per release.
- **B. The visitor's browser fetches GitHub releases.** The notes would be English only, the request is refused after 60 per hour per address, the section fills in after the page shows, and the site's Content-Security-Policy would have to allow GitHub. Rejected.

## Design

### Short notes in the changelog

Each released version in `CHANGELOG.md` starts with a `### Highlights` list of at most three short English lines, followed by their Turkish versions in an HTML comment. GitHub does not show the comment.

```markdown
## [0.3.0] - 2026-12-18

### Highlights

- Savings: goals and a wish list, each item a need or a want.
- Money stays in its account and is only set aside; take it back any time.
- Buy a wish in one tap: it becomes an ordinary expense.

<!-- tr
- Birikim: hedefler ve istek listesi, ihtiyaç ve istek ayrımıyla.
- Para hesabında kalır, sadece ayrılır; istediğinde geri alırsın.
- İstek listesindeki ürün tek dokunuşla gidere dönüşür.
-->

### Added
…
```

- Highlights for 0.1.0, 0.2.0 and 0.3.0 are written now. The lines for 0.1.0 and 0.2.0 come from today's `text.js`.
- From now on `tool/release.sh` refuses to cut a version whose Unreleased section has no Highlights.
- My call: the existing GitHub releases (v0.1.0, v0.2.0, v0.3.0) get their notes refreshed with `gh release edit`, so the list shows there too.

### Generating the site's list

- A small Node script, `site/build-releases.mjs` (no dependencies), reads `CHANGELOG.md` and writes `site/public/releases.js`.
  - The output is an ES module: `export const RELEASES = [{ v: 'v0.3.0', date: '2026-12-18', en: [...], tr: [...] }, …]`, newest first, released versions only. Unreleased is skipped.
  - A version without Highlights is left out of the list and the build says so.
- `text.js` loses its hand-written `releases` lists and the version in `early`.
  - The page formats the date per language ("18 Aralık 2026", "December 18, 2026").
  - The label reads "v0.3.0, erken sürüm" from the newest entry.
- `releases.js` is generated, not committed (`.gitignore`). `site/README.md` says to run the script before serving locally.
  - My call: the page still works without the file, showing no list and the label without a version, so a missing file never breaks the page.
- Tests: `site/test/` gains tests for the parser:
  - highlights in both languages;
  - a version without highlights;
  - Unreleased skipped;
  - the order.

### When the site updates

- `.github/workflows/site.yml` runs the script before `wrangler deploy`.
- It runs on pushes to `main` that touch `site/**` (as today), and also when the Release workflow completes successfully (`workflow_run`).
- It does not deploy on the release commit itself. The release commit is pushed before the GitHub release and its APK exist, so the site would announce v0.3.0 while "Android için indir" still pointed to v0.2.0 for about ten minutes.

### Birikim card

- The feature grid today is f1 (two columns) and f2 on the first row, then f3, f4 and f5. Birikim becomes a full-width card on a third row, with the text on the left and the picture on the right. On a phone the picture stacks under the text, like the others.
- **Words (tr):**
  - Title: "Birikim".
  - Text: "Hedef koy, istediklerini listele. Para hesabında kalır, sadece ayrılır; hazır olunca tek dokunuşla gidere dönüşür."
- **Words (en):**
  - Title: "Savings".
  - Text: "Set goals and list what you want. The money stays in its account and is only set aside; when you are ready, one tap turns it into an expense."
- **Picture:** two progress rows in the style of the Bütçe card's meters, using the prototype's figures. The rows are "Tatil ₺12.000 / ₺30.000" and "Çamaşır makinesi ₺6.000 / ₺18.999", each with a cobalt need dot. The bars fill when the card scrolls in, like the other cards (the site's existing reveal), and stay still otherwise.

### Demo window and phone

- **Demo window:** `window.js`'s `NAV_ICONS` and `text.js`'s `nav` lists gain `piggy-bank` / "Birikim" ("Savings") after Cüzdan.
- **Phone mockup:** `phone.js`'s `NAVP` lists five tabs, the app's bottom bar. That is Birikim after Cüzdan, then Bütçe, the same order as the app. Today the mockup shows four.
- **Icons:** `icons.js` gains `piggy-bank`.
- **Behaviour:** tapping Birikim in the demo does what the other non-Özet items do today.

## Left to the builder

- The exact Markdown parsing: headings `## [X.Y.Z] - YYYY-MM-DD`, list items `- `, and the `<!-- tr … -->` block.
- How the phone's five tabs fit its width. Shrink the padding as the app does; check at 390 px.
