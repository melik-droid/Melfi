#!/usr/bin/env bash
# Tests for release.sh and changelog_section.sh, each case in a throwaway repository.
set -uo pipefail

tool="$(cd "$(dirname "$0")" && pwd)"
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
failures=0
count=0

fail() {
  echo "FAIL: $current: $1"
  failures=$((failures + 1))
}

# A repository on main with version 0.1.0+1 and one unreleased entry.
new_repo() {
  current="$1"
  count=$((count + 1))
  cd "$root" || exit 1
  git init -q -b main "case$count"
  cd "case$count" || exit 1
  git config user.name test
  git config user.email test@example.invalid
  git config commit.gpgsign false
  git config tag.gpgsign false
  printf 'name: demo\nversion: 0.1.0+1\n\nenvironment:\n  sdk: ^3.0.0\n' >pubspec.yaml
  printf '# Changelog\n\n## [Unreleased]\n\n### Highlights\n\n- First.\n\n### Added\n\n- First thing.\n' >CHANGELOG.md
  git add pubspec.yaml CHANGELOG.md
  git commit -qm start
}

# Adds a Highlights list with one entry under Unreleased.
add_entry() {
  awk -v entry="- $1" '{ print } /^## \[Unreleased\]/ { print ""; print "### Highlights"; print ""; print entry }' \
    CHANGELOG.md >CHANGELOG.tmp
  mv CHANGELOG.tmp CHANGELOG.md
  git commit -qam "note $1"
}

release() { bash "$tool/release.sh" "$@" >"$root/out" 2>&1; }

expect_version() {
  grep -qx "version: $1" pubspec.yaml ||
    fail "expected version $1, got $(grep '^version:' pubspec.yaml)"
}

# The release is refused and neither commits, tags nor files change.
expect_refused() {
  local head tags state
  head="$(git rev-parse HEAD)"
  tags="$(git tag)"
  state="$(git status --porcelain)"
  if release "$1"; then fail "release $1 succeeded"; fi
  [ "$(git rev-parse HEAD)" = "$head" ] || fail "HEAD moved"
  [ "$(git tag)" = "$tags" ] || fail "tags changed"
  [ "$(git status --porcelain)" = "$state" ] || fail "files changed"
}

new_repo "first release keeps the build number"
release 0.1.0 || fail "refused: $(cat "$root/out")"
expect_version 0.1.0+1
[ "$(git cat-file -t v0.1.0 2>/dev/null)" = tag ] || fail "no annotated tag"
[ "$(git log -1 --format=%s)" = "chore(release): v0.1.0" ] || fail "wrong commit subject"
grep -qE '^## \[0\.1\.0\] - [0-9]{4}-[0-9]{2}-[0-9]{2}$' CHANGELOG.md || fail "no dated heading"
bash "$tool/changelog_section.sh" 0.1.0 | grep -qx -- '- First thing.' || fail "entry missing"
[ -z "$(git status --porcelain)" ] || fail "tree left dirty"

new_repo "next release raises the build number"
release 0.1.0 || fail "refused: $(cat "$root/out")"
add_entry "Second thing."
release 0.2.0 || fail "refused: $(cat "$root/out")"
expect_version 0.2.0+2
section="$(bash "$tool/changelog_section.sh" 0.2.0)"
case "$section" in *"Second thing."*) ;; *) fail "new entry missing" ;; esac
case "$section" in *"First thing."*) fail "old entry leaked into 0.2.0" ;; esac

new_repo "an untracked file does not block"
echo draft >notes.txt
release 0.1.0 || fail "refused: $(cat "$root/out")"

new_repo "a modified tracked file blocks"
echo "# edit" >>pubspec.yaml
expect_refused 0.1.0

new_repo "another branch blocks"
git switch -qc side
expect_refused 0.1.0

new_repo "a version that is not X.Y.Z blocks"
expect_refused 1.0
expect_refused v0.1.0

new_repo "an existing tag blocks"
git tag v0.1.0
expect_refused 0.1.0

new_repo "a lower version blocks"
release 0.1.0 || fail "refused: $(cat "$root/out")"
add_entry "More."
expect_refused 0.0.9

new_repo "an empty Unreleased section blocks"
release 0.1.0 || fail "refused: $(cat "$root/out")"
expect_refused 0.2.0

new_repo "an Unreleased section without Highlights blocks"
release 0.1.0 || fail "refused: $(cat "$root/out")"
awk '{ print } /^## \[Unreleased\]/ { print ""; print "### Added"; print ""; print "- No highlights." }' \
  CHANGELOG.md >CHANGELOG.tmp && mv CHANGELOG.tmp CHANGELOG.md && git commit -qam "no highlights"
expect_refused 0.2.0
grep -q Highlights "$root/out" || fail "refusal does not mention Highlights: $(cat "$root/out")"

new_repo "more than three Highlights block"
release 0.1.0 || fail "refused: $(cat "$root/out")"
add_entry "Four."
add_entry "Three."
add_entry "Two."
awk '{ print } /^### Highlights/ && !done { print ""; print "- One."; done = 1 }' CHANGELOG.md >CHANGELOG.tmp &&
  mv CHANGELOG.tmp CHANGELOG.md && git commit -qam four
expect_refused 0.2.0

new_repo "Turkish-only Highlights block"
release 0.1.0 || fail "refused: $(cat "$root/out")"
awk '{ print } /^## \[Unreleased\]/ { print ""; print "### Highlights"; print ""; print "<!-- tr"; print "- Bir."; print "-->" }' \
  CHANGELOG.md >CHANGELOG.tmp && mv CHANGELOG.tmp CHANGELOG.md && git commit -qam tronly
expect_refused 0.2.0

new_repo "a missing section is an error"
if bash "$tool/changelog_section.sh" 9.9.9 >/dev/null 2>&1; then fail "found 9.9.9"; fi

if [ "$failures" -ne 0 ]; then
  echo "$failures failure(s)"
  exit 1
fi
echo "all passed"
