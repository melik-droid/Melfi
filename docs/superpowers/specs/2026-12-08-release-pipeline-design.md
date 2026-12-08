# Repository cleanup, versioning and CI/CD

Date: 2026-12-08. Status: approved 2026-12-08.

## Intent

Tidy the Melfi repository and make releasing it routine: clear versions, a signed Android build and a hosted web app produced by CI, and documentation in English.

## Goals

- Pushing a version tag produces a GitHub Release with a signed APK and web bundle, and deploys the web app.
- Every push is checked automatically.
- The repository reads cleanly in English.

## Non-goals

- iOS and macOS builds, Play Store publishing.
- Supabase sync (stage 9 of the rewrite).
- English in the app UI. It will be added later as a language option.
- Making the repository public, or adding a license.

## Anti-goals

- Shipping an APK signed with a debug key.
- Committing the signing key, its password, or personal data (`backups/`).
- Changing how the app looks or behaves.

## Current state

`flutter analyze` and format are clean, 1592 tests pass, the web release build works (46 MB, no file over 10 MB). No workflows, tags or releases. Version `1.0.0+1`. Release builds are signed with the debug key. `yeniden-tasarim` holds the current app and is ahead of both its remote copy and `main`.

## Approaches to releasing

| Approach | Trade-off |
|---|---|
| **A. Tag-driven (chosen)** | One script prepares the release; the owner decides when. Changelog is written by hand. |
| B. `release-please` | Automates version and notes, but needs a pull request flow. Work is currently merged locally. |
| C. Release on every merge to `main` | Many releases nobody asked for. |

The user chose A, Cloudflare Workers for web hosting, and English for the repository.

## Design

Everything below not named above as the user's choice is the builder's proposal and open to correction.

### Versioning

- Semantic versioning in `pubspec.yaml` as `X.Y.Z+N`. `N` rises by one on every release.
- First release is `v0.1.0` (user's choice: the app is not complete yet). `pubspec.yaml` moves to `0.1.0+1`. `1.0.0` waits until the owner calls the app complete.
- `CHANGELOG.md` in Keep a Changelog format with an `Unreleased` section.
- `tool/release.sh X.Y.Z`: requires a clean `main`, updates `pubspec.yaml` and the changelog, commits, creates tag `vX.Y.Z`, and prints the push command. It does not push.

### Android signing

- New keystore outside the repository (`~/.melfi/melfi-release.jks`) with a random password.
- `android/key.properties` (already ignored) points to it. Without that file, local release builds fall back to the debug key.
- Copies go into GitHub secrets. The owner also backs up the keystore and password; losing them means no further in-place updates.
- The release workflow fails if the secrets are missing or the APK certificate does not match the expected fingerprint.
- The phone needs one uninstall before the first signed install. Its data is deleted and the owner re-enters it by hand. This happens only when the owner says so.

### CI (`.github/workflows/ci.yml`)

- On every push and pull request: format check, analyze, tests, generated code is up to date, web build, Playwright smoke test.
- On `main` and pull requests also a debug APK build.
- Superseded runs are cancelled. The Flutter version (3.50.1) is pinned in one place.

### Release (`.github/workflows/release.yml`)

- Triggered by `v*` tags. Fails if the tag and `pubspec.yaml` disagree or the tagged commit is not on `main`.
- Runs the checks, builds the APK and web app, publishes a GitHub Release (notes taken from the changelog; APK, web zip, checksums), then deploys the web app.

### Web hosting

- Cloudflare Workers static assets, configured in `wrangler.jsonc`, with single-page-application fallback.
- Secrets `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`, added by the owner.
- The URL is public. Data stays in each visitor's browser.
- Browser data is tied to the address, so choose a custom domain, if any, before entering real data.
- The builder checks which storage Drift picks on the deployed site and adds response headers only if needed.

### Playwright (`e2e/`)

- Smoke test in CI: the built app loads without console errors and shows its navigation.
- Screenshot script, run by hand: restores a made-up demo backup through the app's own restore screen and saves images to `docs/screenshots/`.

### Documentation

- New: `README.md`, `docs/architecture.md`, `docs/development.md`, `docs/releasing.md`, `CHANGELOG.md`.
- Translated: `docs/design/hareket.md` (as `motion.md`), `docs/design/logo/README.md`, the messages and comments in `tool/setup_web.sh`, and the `pubspec.yaml` description. Code comments are already English and only quote Turkish screen names.
- Older Turkish specs and plans move to `docs/archive/`, untranslated.
- App-facing Turkish text, including the web manifest description, stays.

### Cleanup

- Commit the untracked mockup and interaction prototype under `docs/design/`.
- Ignore `.taste/`. Leave `docs/design/logo/melfi/` alone; the logo work is still open.
- Delete `.github/modernize/`, an untracked leftover from an editor extension.
- Set the GitHub repository description and turn the wiki off.

### Branches

- Merge `yeniden-tasarim` into `main`. Later work uses short branches merged into `main`.
- `berrak-temel` is not touched.

## Left to the builder

Script details, workflow layout, action versions, document structure and the demo data.

## Done when

- CI is green on `main`.
- `v0.1.0` exists as a GitHub Release with a signed APK, and the web app answers at its Workers URL.
