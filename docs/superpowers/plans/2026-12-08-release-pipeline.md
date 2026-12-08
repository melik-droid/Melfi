# Release Pipeline Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tidy the repository and release Melfi `v0.1.0` from CI: signed APK, web bundle, hosted web app, English documentation.

**Architecture:** Shell scripts in `tool/` hold the release logic so it can be tested locally; two GitHub workflows call them. Playwright in `e2e/` checks the built web app. No change to app behaviour.

**Tech Stack:** Flutter 3.50.1 (Dart 3.14.0), GitHub Actions, bash, Node 22 with Playwright, Cloudflare Workers static assets (wrangler 4), `keytool` and `apksigner`.

**Spec:** `docs/superpowers/specs/2026-12-08-release-pipeline-design.md`

## Global Constraints

- First release is `v0.1.0`, `pubspec.yaml` version `0.1.0+1`. Flutter `3.50.1`.
- Repository text is English. App UI text stays Turkish, including `web/manifest.json` and `web/index.html`.
- Never commit a keystore, `android/key.properties`, a password, or `backups/`. Never print a password to the terminal.
- Do not uninstall or reinstall the phone app. Never run `flutter install`.
- Do not touch `docs/design/logo/melfi/` or the `berrak-temel` branch.
- Scripts run on macOS and Linux: no `sed -i`, no GNU-only flags.
- Push with `git -c credential.helper= -c 'credential.helper=!gh auth git-credential' push`.
- Commit messages are conventional (`feat:`, `ci:`, `docs:`, `chore:`) and end with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
- Baseline that must hold after every task: `flutter analyze` clean, `flutter test` passes (1592 tests).

## Review Focus

- A web build without `sqlite3.wasm` or `drift_worker.js` still renders but cannot save. Expected: the smoke test fails (Task 5).
- A release run with missing or wrong signing secrets. Expected: fails, publishes nothing (Tasks 4, 7).
- `release.sh` with the untracked logo folder present should work; with an edited tracked file it should refuse (Task 3).
- A failed release run that is run again after a fix. Expected: it completes without deleting the release by hand (Task 7).
- A browser that cached the previous version. Expected: it gets the new one on reload (Task 8).

---

### Task 1: Branches and cleanup

**Files:** Modify `.gitignore`. Add `docs/design/mockups/2026-12-04-bento-web.html`, `docs/design/prototype/etkilesim/`. Delete `.github/modernize/`.

**Produces:** local `main` holding the current app; working branch `release-setup`.

- [ ] Commit the spec and this plan on `yeniden-tasarim`: `docs: release pipeline design and plan`.
- [ ] `git switch main && git merge --no-ff yeniden-tasarim`, then `git switch -c release-setup`. Do not push yet.
- [ ] List `docs/design/prototype/etkilesim/` and read its text files. If any holds real personal or financial data or a credential, leave it untracked and report it.
- [ ] Add `.taste/`, `e2e/node_modules/`, `e2e/test-results/`, `e2e/playwright-report/`, `.wrangler/` to `.gitignore`.
- [ ] List `.github/modernize/`, confirm it is untracked (`git ls-files .github` prints nothing), delete it.
- [ ] Commit `chore: tidy untracked files`. Verify: `git status --short` shows only `?? docs/design/logo/melfi/`.

### Task 2: Archive and translate documents

**Files:** Move to `docs/archive/specs/` and `docs/archive/plans/` every file in `docs/superpowers/{specs,plans}/` except the two `2026-12-08-release-pipeline*` ones. Rename `docs/design/hareket.md` to `docs/design/motion.md`. Modify `docs/design/logo/README.md`, `lib/design/tokens.dart:189`, `lib/features/screen_frame.dart:13`, `tool/setup_web.sh`, `pubspec.yaml`.

- [ ] `git mv` the old specs and plans. Add `docs/archive/README.md`: these are historical, in Turkish, and not maintained.
- [ ] Translate `motion.md` and the logo README. Keep every number, curve, token name and path exact; keep Turkish screen names as they appear in the app. Point links at `docs/archive/`.
- [ ] Update the two code comments to `docs/design/motion.md`.
- [ ] Translate the comments and messages in `setup_web.sh`. Set `pubspec.yaml` description to `"Melfi — income and expense tracking."`.
- [ ] Verify: `git grep -n "hareket\.md" -- . ':!docs/archive' ':!docs/superpowers'` finds only `README.md` (rewritten in Task 6); `flutter analyze` clean.
- [ ] Commit `docs: archive old plans, translate living documents`.

### Task 3: Versioning scripts

**Files:** Create `CHANGELOG.md`, `tool/release.sh`, `tool/changelog_section.sh`, `tool/release_test.sh`. Modify `pubspec.yaml`.

**Produces:**
- `tool/changelog_section.sh X.Y.Z [file]` prints the body of `## [X.Y.Z] - YYYY-MM-DD` (default `CHANGELOG.md`); exit 1 if absent or empty.
- `tool/release.sh X.Y.Z` run from the repository root. Refuses (exit 1, nothing changed) unless: version matches `^[0-9]+\.[0-9]+\.[0-9]+$`; branch is `main`; `git status --porcelain --untracked-files=no` is empty; tag `vX.Y.Z` is absent; version is higher than the latest `v*` tag; `## [Unreleased]` has content. Then moves that content under `## [X.Y.Z] - <today>`, leaves an empty `Unreleased`, sets `version: X.Y.Z+B` where `B` is the current build number if no `v*` tag exists and current + 1 otherwise, commits `chore(release): vX.Y.Z`, creates an annotated tag, prints the push command. Never pushes.

- [ ] Write `tool/release_test.sh`: each case builds a throwaway git repo in `mktemp -d` with a minimal `pubspec.yaml` and `CHANGELOG.md`. Cases and assertions:
  - first release `0.1.0` from `0.1.0+1`: pubspec stays `0.1.0+1`, tag `v0.1.0` exists, section `0.1.0` has the entry
  - next release `0.2.0`: pubspec `0.2.0+2`
  - untracked file present: succeeds
  - modified tracked file, wrong branch, `1.0`, existing tag, `0.0.9` after `0.1.0`, empty `Unreleased`: each exits 1 and `HEAD` is unchanged
  - `changelog_section.sh 9.9.9` exits 1
- [ ] Run `bash tool/release_test.sh`; expect failure (scripts missing).
- [ ] Write the two scripts.
- [ ] Run again; expect `all passed`, exit 0.
- [ ] Write `CHANGELOG.md` (Keep a Changelog) with everything the app does today under `Unreleased`, translated from the feature list in `README.md`. Set `pubspec.yaml` to `0.1.0+1`.
- [ ] Commit `feat(tool): release script and changelog`.

### Task 4: Android signing

**Files:** Modify `android/app/build.gradle.kts`. Create `tool/verify_apk.sh`, `android/release-cert.sha256`. Outside the repo: `~/.melfi/melfi-release.jks`; untracked `android/key.properties`.

**Produces:**
- `android/key.properties` keys: `storeFile`, `storePassword`, `keyAlias`, `keyPassword`.
- GitHub secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`.
- `tool/verify_apk.sh <apk>`: exit 0 only if the APK's signer SHA-256 (from `apksigner verify --print-certs`) equals the hex string in `android/release-cert.sha256`. Finds `apksigner` under `$ANDROID_HOME/build-tools/`.

- [ ] If `~/.melfi/melfi-release.jks` already exists, stop and ask. Otherwise generate it: PKCS12, RSA 4096, alias `melfi`, validity 10000 days, `CN=Melfi`, password from `openssl rand -base64 32` passed through an environment variable (`-storepass:env`). Write `key.properties`; `chmod 600` both.
- [ ] `build.gradle.kts`: add a `release` signing config read from `key.properties` when it exists; otherwise the release build type keeps the debug config. Remove the two stale TODO comments.
- [ ] Write the certificate SHA-256 (lowercase, no colons) to `android/release-cert.sha256`. Write `verify_apk.sh`.
- [ ] `flutter build apk --release && bash tool/verify_apk.sh build/app/outputs/flutter-apk/app-release.apk` → exit 0.
- [ ] Negative check: `flutter build apk --debug && bash tool/verify_apk.sh build/app/outputs/flutter-apk/app-debug.apk` → exit 1.
- [ ] Set the three secrets with `gh secret set`, values through stdin. Verify with `gh secret list`.
- [ ] Commit `feat(android): sign releases with a permanent key`. Check `git show --stat` lists no keystore or `key.properties`.
- [ ] Tell the owner to back up `~/.melfi/melfi-release.jks` and the password in `android/key.properties`.

### Task 5: Playwright

**Files:** Create `test/fixtures/demo_backup_test.dart`, `e2e/demo-backup.json`, `e2e/package.json`, `e2e/playwright.config.ts`, `e2e/app.ts`, `e2e/smoke.spec.ts`, `e2e/screenshots.spec.ts`, `docs/screenshots/*.png`.

**Consumes:** `AppDatabase(NativeDatabase.memory(), clock)` via `testDb(clock:)` in `test/support/db.dart`; `BackupRepo.export()` and `.parse()`.

**Produces:**
- `e2e/demo-backup.json`: invented data dated in November 2026 (clock `2026-11-25 12:00`): accounts `Nakit` and `Maaş hesabı`, two cards (one named `Demo Kart`), about 20 movements across categories, two budgets, two recurring rules.
- `e2e/app.ts`: `openApp(page, path = '/')` fixes the clock with `page.clock.setFixedTime`, loads `/#<path>`, enables Flutter semantics (click `flt-semantics-placeholder` from script); `restoreDemo(page)` goes to `/ayarlar`, uses `Yedekten geri yükle` with the file chooser, confirms `Geri yükle`, waits for `Yedek geri yüklendi`.
- `npm test` (smoke) and `npm run screenshots` in `e2e/`. `BASE_URL` overrides the local server; without it the config serves `../build/web` with `python3 -m http.server`.

- [ ] Write `demo_backup_test.dart`: seeds the data through the repositories, exports, asserts `parse` succeeds with the expected `movementCount`, and compares table row counts with the committed JSON. With environment variable `WRITE_DEMO_BACKUP=1` it writes the file instead of comparing. Generate the file, then run the test without the variable → passes.
- [ ] Write `smoke.spec.ts`:
  - `loads with no errors`: no `pageerror` and no console message of type `error`; text `Özet` visible
  - `saves data across a reload`: `restoreDemo`, `page.reload()`, open `/cuzdan`, `Demo Kart` is visible
- [ ] `./tool/setup_web.sh && flutter build web --release && cd e2e && npm ci && npx playwright install chromium && npm test` → 2 passed.
- [ ] Negative check: move `build/web/sqlite3.wasm` aside, `npm test` → fails. Restore it.
- [ ] Write `screenshots.spec.ts`: after `restoreDemo`, save `/`, `/hareketler`, `/cuzdan`, `/butce` at 1440×900 light, `/` at 1440×900 dark, and `/` at 390×844, into `docs/screenshots/`. Run it and look at every image: real data shown, no overlay, no half-finished animation.
- [ ] Commit `test(e2e): web smoke test and screenshots`.

### Task 6: README and guides

**Files:** Rewrite `README.md`. Create `docs/architecture.md`, `docs/development.md`, `docs/releasing.md`.

- [ ] `README.md`: what Melfi is, status (pre-1.0, no sync yet, phone and web keep separate data), screenshots, quick start, links to the three guides, `CHANGELOG.md` and `docs/design/`.
- [ ] `architecture.md`: layers of `lib/` (`app`, `core`, `data`, `design`, `domain`, `features`), state, storage, schema version 2, money as integer kuruş. Read the code; state nothing unverified.
- [ ] `development.md`: setup, tests, code generation, schema change steps (dump, generate, `onUpgrade` with foreign keys off before the transaction), e2e, icon generation.
- [ ] `releasing.md`: changelog, `tool/release.sh`, push, what the workflow does, the five secrets, keystore backup and what losing it means, rerunning a failed release.
- [ ] Verify every relative link in these files and in `docs/design/*.md` resolves to an existing file.
- [ ] Commit `docs: English README and guides`.

### Task 7: Workflows and Cloudflare config

**Files:** Create `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `wrangler.jsonc`. Modify `pubspec.yaml` (`environment.flutter: 3.50.1`, the one place the version is pinned).

- [ ] `wrangler.jsonc`: `name` `melfi`, `compatibility_date` `2026-12-08`, `assets.directory` `build/web`, `assets.not_found_handling` `single-page-application`. Verify: `npx wrangler@4 deploy --dry-run` succeeds.
- [ ] `ci.yml`: triggers `push` (branches only, not tags), `pull_request`, `workflow_call`; concurrency cancels superseded runs; Flutter from `flutter-version-file: pubspec.yaml`.
  - job `check`: `flutter pub get`; `dart format --output=none --set-exit-if-changed lib test tool`; `flutter analyze`; `dart run build_runner build` and `dart run tool/gen_icons.dart` followed by `git diff --exit-code`; `flutter test`; `bash tool/release_test.sh`
  - job `web`: `setup_web.sh`, `flutter build web --release`, Node 22, smoke test; upload the Playwright report on failure
  - job `apk` (only `main` and pull requests): Java 17, `flutter build apk --debug`
- [ ] `release.yml`: trigger tags `v*`; `permissions: contents: write`. Order:
  1. `preflight`: all of `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID` are non-empty; tag equals `v` + pubspec version without `+B`; `git merge-base --is-ancestor $GITHUB_SHA origin/main` (full history checkout)
  2. `checks`: `uses: ./.github/workflows/ci.yml`
  3. `publish`: decode the keystore into `$RUNNER_TEMP`, write `key.properties`, build APK, `tool/verify_apk.sh`, build web, produce `melfi-X.Y.Z.apk`, `melfi-web-X.Y.Z.zip`, `SHA256SUMS`; create the release with notes from `changelog_section.sh`, or `gh release upload --clobber` if it already exists
  4. deploy with `npx wrangler@4 deploy`
- [ ] Commit `ci: checks on push, releases on tags`.
- [ ] Check `gh auth status` lists the `workflow` scope; if not, ask the owner to run `gh auth refresh -s workflow`.
- [ ] Push `release-setup` and watch `gh run watch`. All jobs green; fix and push until they are.

### Task 8: Ship `v0.1.0`

- [ ] Whole-branch review; fix what it finds.
- [ ] Merge `release-setup` into `main` (`--no-ff`), push `main` and `yeniden-tasarim`. CI green on `main`.
- [ ] `gh repo edit` with description `Income and expense tracker. Flutter, offline first.` and `--enable-wiki=false`.
- [ ] Ask the owner to add the Cloudflare secrets: a token from the "Edit Cloudflare Workers" template, then `gh secret set CLOUDFLARE_API_TOKEN` and `gh secret set CLOUDFLARE_ACCOUNT_ID`. Wait until `gh secret list` shows five.
- [ ] `bash tool/release.sh 0.1.0`, push `main` and the tag, watch the release run.
- [ ] Verify: download the release APK and run `tool/verify_apk.sh` on it; `shasum -a 256 -c SHA256SUMS`.
- [ ] Verify the site: `BASE_URL=<workers url> npm test` passes; `curl -sI <url>/main.dart.js` has `must-revalidate` or `no-cache` (if not, add `web/_headers`). Check in the browser console which storage Drift picked; if it reports an unsafe or in-memory fallback, add the headers it needs and release `0.1.1`.
- [ ] Record the URL in `README.md`, add a line under `Unreleased` if anything changed, push.
- [ ] Report to the owner, then ask whether to replace the phone app now (uninstall deletes its data).
