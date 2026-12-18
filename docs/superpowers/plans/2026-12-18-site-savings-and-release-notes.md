# Site Birikim Card and Automatic Release Notes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The landing site gets its release notes and version label from the changelog's Highlights at every release, plus a Birikim feature card and Birikim in the demo window's menu and the phone's tabs.

**Architecture:**
- A dependency-free Node script parses `CHANGELOG.md` and writes `site/public/releases.js`.
- The page loads that file with a dynamic import, so a missing file only empties the list.
- The site workflow runs the script before deploying, and also runs after a successful Release workflow.
- `tool/release.sh` refuses a release without Highlights.

**Tech Stack:** Preact + htm (vendored, no build), `node --test`, bash, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-18-site-savings-and-release-notes-design.md`

## Global Constraints

- **No npm dependencies** in `site/`. The script uses only `node:fs` and `node:path`.
- **Content-Security-Policy stays unchanged** (`script-src 'self'`): no requests to GitHub from the page.
- **Highlights:** at most three lines per version. English lines are list items under `### Highlights`; Turkish lines are list items inside `<!-- tr` … `-->`.
- **Dates:** Turkish "18 Aralık 2026", English "December 18, 2026".
- **Docs and changelog** are in English. Site copy is exactly as in the spec.

## Review Focus

1. **A version whose Highlights has no Turkish block:** the Turkish page shows the English lines instead of nothing. Test in Task 1.
2. **`releases.js` missing or empty** (local serving): the page renders, the list section shows nothing, and the label reads "Erken sürüm" / "Early release" without a version. Test in Task 2 (logic), manual check in Task 4.
3. **Markdown inside a highlight** (backticks, `**bold**`): it shows as plain text with the marks stripped, never raw markup. Test in Task 1.
4. **Unreleased with Highlights:** never listed. Test in Task 1.
5. **The workflow_run trigger firing for a failed Release:** no deploy. The job condition checks `conclusion == 'success'`; check by reading in Task 3.

---

### Task 1: Changelog parser and generator

**Files:**
- Create: `site/build-releases.mjs`
- Create: `site/test/releases.test.mjs`
- Modify: `CHANGELOG.md` (Highlights for 0.3.0, 0.2.0, 0.1.0)
- Modify: `.gitignore` (`site/public/releases.js`)

**Interfaces:**
- Produces: `export function parseChangelog(text: string): Array<{ v: string, date: string, en: string[], tr: string[] }>`.
  - Newest first, released versions only.
  - `tr` falls back to `en` when the Turkish block is absent.
  - Versions without Highlights are dropped.
  - Running `node site/build-releases.mjs` writes `site/public/releases.js` as `export const RELEASES = [...]` (JSON inside) and prints any version it left out.

- [ ] **Step 1: Write the failing tests** in `site/test/releases.test.mjs`:
  - `reads highlights in both languages`: a two-version sample gives `[{v:'v0.3.0', date:'2026-12-18', en:[3 lines], tr:[3 lines]}, …]`.
  - `skips Unreleased`.
  - `drops a version without highlights`.
  - `falls back to English when the Turkish block is missing`.
  - `strips markdown marks`: `` `N` `` and `**x**` become `N` and `x`.
  - `the real changelog has highlights for 0.1.0 to 0.3.0`: parse `../../CHANGELOG.md` and check the versions are `['v0.3.0','v0.2.0','v0.1.0']`, each with 1–3 `en` and 1–3 `tr` lines.
- [ ] **Step 2: Run** `node --test site/test/releases.test.mjs`. Expected: FAIL (module missing).
- [ ] **Step 3: Implement.** The parser splits on `^## \[` headings, reads the `### Highlights` list up to the next `###`, and reads the `<!-- tr` block inside it. The script's `main` runs only when invoked directly (`import.meta.url === pathToFileURL(process.argv[1]).href`).
- [ ] **Step 4: Add Highlights to `CHANGELOG.md`.**
  - 0.3.0 gets the spec's lines.
  - 0.2.0 and 0.1.0 take today's `text.js` lines, translated for `en` where `text.js` already has English.
- [ ] **Step 5: Run** `node --test site/test/` and `node site/build-releases.mjs`. Expected: the tests pass, and the script writes three versions with no warnings.
- [ ] **Step 6: Commit** `feat(site): release notes from the changelog`.

### Task 2: The page reads the generated list

**Files:**
- Modify: `site/public/app.js` (load `releases.js` with `import('./releases.js').then(m => m.RELEASES).catch(() => [])` into `state.releases`)
- Modify: `site/public/logic.js` (`releaseDate`, `earlyLabel`)
- Modify: `site/public/view.js` (release list and label from `V.releases`, `V.early`; drop `r.extra`)
- Modify: `site/public/text.js` (remove `releases`; `early` becomes `(v) => v ? v + ', erken sürüm' : 'Erken sürüm'`, and in English `(v) => v ? v + ', early release' : 'Early release'`)
- Test: `site/test/logic.test.mjs`

**Interfaces:**
- Consumes: the `RELEASES` shape from Task 1.
- Produces in `logic.js`:
  - `export function releaseDate(iso: string, lang: 'tr'|'en'): string`;
  - `export function releaseItems(r, lang): string[]` (returns `r[lang]`).
- [ ] **Step 1: Write the failing tests** in `logic.test.mjs`:
  - `releaseDate('2026-12-18','tr') === '18 Aralık 2026'`;
  - `releaseDate('2026-12-09','en') === 'December 9, 2026'`;
  - `releaseItems({en:['a'],tr:['b']},'tr')` deep-equals `['b']`.
- [ ] **Step 2: Run** `node --test site/test/logic.test.mjs`. Expected: FAIL.
- [ ] **Step 3: Implement** the logic functions, the state and the view changes. `V.releases` holds `[{ v, date: releaseDate(...), items: releaseItems(...) }]`, and `V.early` holds `t.early(state.releases[0]?.v)`.
- [ ] **Step 4: Run** `node --test site/test/`. Expected: PASS.
- [ ] **Step 5: Check by eye.** Serve with `python3 -m http.server 8000 --directory site/public`, once with `releases.js` present and once after deleting it. Expected: the list and "v0.3.0, erken sürüm" with the file; no list and "Erken sürüm" without it; no console errors in either case.
- [ ] **Step 6: Commit** `feat(site): release list and version label follow the changelog`.

### Task 3: Workflows and release script

**Files:**
- Modify: `.github/workflows/site.yml`
  - Add `workflow_run: { workflows: [Release], types: [completed] }`.
  - Make the job's `if:` true for push or dispatch, or for a workflow_run whose `conclusion == 'success'`.
  - Check out `main`.
  - Run `node --test site/test/` instead of the single file.
  - Run `node site/build-releases.mjs` before `wrangler deploy`.
- Modify: `.github/workflows/ci.yml:49` (`node --test site/test/`)
- Modify: `tool/release.sh` (refuse when Unreleased has no `### Highlights` with at least one item)
- Modify: `tool/release_test.sh` (new case)
- Modify: `docs/releasing.md` and `site/README.md` (Highlights and the generated file)

- [ ] **Step 1: Write the failing case** in `release_test.sh`: `refuses a release without highlights`. In a repo whose Unreleased has only `### Added`, `release 0.2.0` fails and the output contains "Highlights". Update `new_repo` so the other cases include a Highlights list.
- [ ] **Step 2: Run** `bash tool/release_test.sh`. Expected: the new case FAILs and the others pass.
- [ ] **Step 3: Implement** the check in `release.sh` with `awk` over the Unreleased section, after the existing "nothing under Unreleased" check.
- [ ] **Step 4: Run** `bash tool/release_test.sh`. Expected: all pass. Lint both workflow files with `npx --yes yaml-lint`, or read them for indentation if that is not available.
- [ ] **Step 5: Commit** `ci(site): build release notes on deploy and after each release`.

### Task 4: Birikim card, demo menu and phone tabs

**Files:**
- Modify: `site/public/icons.js` (`piggy-bank`, the same path as `lib/design` uses)
- Modify: `site/public/window.js` (`NAV_ICONS` gets `piggy-bank` after `wallet`)
- Modify: `site/public/phone.js` (`NAVP` = `['house','arrow-left-right','wallet','piggy-bank','chart-pie']`; less padding so five fit at 390 px)
- Modify: `site/public/text.js`
  - `u.nav` gets "Birikim" / "Savings" after Cüzdan / Wallet.
  - `f6h` and `f6` take the spec's copy.
  - `d.goalTrip`, `d.goalWasher` hold "Tatil" / "Vacation" and "Çamaşır makinesi" / "Washing machine".
- Modify: `site/public/view.js` (the f6 card, full width under the grid, two meter rows with need dots)
- Modify: `site/public/app.js` (the f6 bars fill with the reveal, like `V.meters`)

- [ ] **Step 1: Write the failing test** in `logic.test.mjs`: `savings card figures`. Export `SAVINGS = [{ key: 'goalTrip', saved: 12000, target: 30000 }, { key: 'goalWasher', saved: 6000, target: 18999 }]` from `logic.js` and assert the shares `0.4` and `6000/18999`.
- [ ] **Step 2: Run** `node --test site/test/logic.test.mjs`. Expected: FAIL.
- [ ] **Step 3: Implement** the data, the card and the nav changes. The red payment dot sits on Cüzdan: index 2, which stays index 2.
- [ ] **Step 4: Check by eye** at 1440 and 390 wide, light and dark. The card spans the grid's full width under f3–f5, the bars fill on reveal, the phone shows five tabs without clipping, and the demo menu shows Birikim between Cüzdan and Bütçe.
- [ ] **Step 5: Run** `node --test site/test/`. Expected: PASS.
- [ ] **Step 6: Commit** `feat(site): Birikim card and the five-tab app in the demo`.

### Task 5: Refresh GitHub release notes and ship

- [ ] **Step 1:** For v0.3.0, v0.2.0 and v0.1.0, run `bash tool/changelog_section.sh X.Y.Z > /tmp/notes.md && gh release edit vX.Y.Z --notes-file /tmp/notes.md`. Expected: each release page shows Highlights first.
- [ ] **Step 2:** Push `main`. Expected: the Site workflow passes and `melfi.melik.dev` shows the list, "v0.3.0, erken sürüm" and the Birikim card.
