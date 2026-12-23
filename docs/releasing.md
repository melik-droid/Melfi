# Releasing

Versions follow semantic versioning, written in `pubspec.yaml` as `X.Y.Z+N`. `N` is Android's build number and rises by one with every release.

## Making a release

1. While working, add a line under `## [Unreleased]` in `CHANGELOG.md` for each change a user would notice.
   Before releasing, start the section with a `### Highlights` list: up to three short lines in English, then the same lines in Turkish inside `<!-- tr` … `-->`. They head the GitHub release and become the landing site's release notes; `tool/release.sh` refuses a release without them.

   ```markdown
   ### Highlights

   - Savings: goals and a wish list.

   <!-- tr
   - Birikim: hedefler ve istek listesi.
   -->
   ```
2. On `main`, with everything committed and CI green:

   ```bash
   tool/release.sh 0.2.0
   ```

   It moves the unreleased entries under the new version, updates `pubspec.yaml`, commits and tags. It pushes nothing.
3. Push the commit and the tag:

   ```bash
   git push origin main v0.2.0
   ```

## What the release workflow does

`.github/workflows/release.yml` runs on every `v*` tag:

1. Checks that the secrets exist, the sync server is ready and its key is the publishable one, the tag matches `pubspec.yaml` and the commit is on `main`.
2. Runs the same checks as CI.
3. Builds the APK, checks that it is signed with the release key, builds the web app.
4. Publishes a GitHub Release with the APK, the web app as a zip and their checksums. The notes are the changelog entries.
5. Deploys the web app to Cloudflare Workers, in a separate job that cannot reach the signing key.

If a run fails, fix the cause and re-run it from the Actions page; an existing release has its files replaced. If the fix needs a commit, release a new patch version instead of moving the tag.

## Secrets

| Secret | What |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | The release keystore, base64 encoded |
| `ANDROID_KEYSTORE_PASSWORD` | Its password |
| `ANDROID_KEY_ALIAS` | `melfi` |
| `CLOUDFLARE_API_TOKEN` | A token made from the "Edit Cloudflare Workers" template |
| `CLOUDFLARE_ACCOUNT_ID` | The account the Worker is deployed to |
| `SUPABASE_URL` | The sync server's address, `https://<project>.supabase.co` ([sync-server.md](sync-server.md)) |
| `SUPABASE_PUBLISHABLE_KEY` | Its publishable key, never the secret one: it is readable in every build |

## The landing page

`melfi.melik.dev` is a separate Worker (`melfi-site`) built from `site/`. `.github/workflows/site.yml` deploys it on every push to `main` that touches `site/` and after every successful release, with the same two Cloudflare secrets. Its release notes and version label come from the changelog's Highlights (`site/build-releases.mjs`), so they follow each release without edits. A later fix to a released version's Highlights reaches the site on the next deploy; to refresh it at once, run the Site workflow by hand. It is not part of a release and has no version. See `site/README.md`.

## The signing key

The key is at `~/.melfi/melfi-release.jks`, and `android/key.properties` (not in git) holds its location and password:

```properties
storeFile=/path/to/melfi-release.jks
storePassword=…
keyAlias=melfi
keyPassword=…
```

**Keep a copy of the keystore and its password somewhere safe, away from this computer.** Android only updates an app with an APK signed by the same key. Without it, the next version can only be installed after uninstalling the app, which deletes its data. GitHub secrets cannot be read back, so they are not a backup.

Without `key.properties`, local release builds are signed with the debug key. Such a build cannot be installed over a released one, and `tool/verify_apk.sh` rejects it.

## Installing on the phone

Download the APK from the release and open it, or:

```bash
adb install -r melfi-X.Y.Z.apk
```

An installed copy signed with another key has to be uninstalled first. Take a backup from Ayarlar > Verilerim before that.

## The web app

It is served at `app.melfi.melik.dev`, set in `wrangler.jsonc`. The `melik.dev` zone must be in the same Cloudflare account as the Worker.

Browser data is tied to the site's address. If the app moves to another address, such as a custom domain, take a backup at the old one and restore it at the new one.
