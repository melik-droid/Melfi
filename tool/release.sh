#!/usr/bin/env bash
# Prepares a release: moves the unreleased changelog entries under the new
# version, sets it in pubspec.yaml, commits and tags. Pushing is left to you.
# Usage: tool/release.sh X.Y.Z
set -euo pipefail

tool="$(cd "$(dirname "$0")" && pwd)"

die() {
  echo "release: $1" >&2
  exit 1
}

[ $# -eq 1 ] || die "usage: tool/release.sh X.Y.Z"
version="$1"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "'$version' is not X.Y.Z"

cd "$(git rev-parse --show-toplevel)"

[ "$(git branch --show-current)" = main ] || die "releases are made from main"
[ -z "$(git status --porcelain --untracked-files=no)" ] || die "commit or stash your changes first"
! git rev-parse -q --verify "refs/tags/v$version" >/dev/null || die "tag v$version already exists"

latest="$(git tag -l 'v[0-9]*' | sed 's/^v//' | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)"
if [ -n "$latest" ]; then
  highest="$(printf '%s\n%s\n' "$latest" "$version" | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)"
  [ "$highest" = "$version" ] || die "$version is not higher than the latest release, $latest"
fi

bash "$tool/changelog_section.sh" Unreleased >/dev/null ||
  die "CHANGELOG.md has nothing under [Unreleased]"

# The site and the release page show these short lines (site/build-releases.mjs).
bash "$tool/changelog_section.sh" Unreleased |
  awk '/^### Highlights/ { inside = 1; tr = 0; next } /^###/ { inside = 0 }
       inside && /^<!--/ { tr = 1 } inside && /-->/ { tr = 0; next }
       inside && !tr && /^- / { n++ } END { exit !(n >= 1 && n <= 3) }' ||
  die "CHANGELOG.md's [Unreleased] needs a '### Highlights' list of one to three English lines (Turkish in <!-- tr ... -->)"

build="$(sed -n 's/^version: .*+\([0-9][0-9]*\)$/\1/p' pubspec.yaml)"
[ -n "$build" ] || die "pubspec.yaml has no 'version: X.Y.Z+N' line"
# The first release ships the build number pubspec.yaml already names.
[ -z "$latest" ] || build=$((build + 1))

awk -v heading="## [$version] - $(date +%F)" '
  { print }
  /^## \[Unreleased\]/ { print ""; print heading }
' CHANGELOG.md >CHANGELOG.md.tmp
mv CHANGELOG.md.tmp CHANGELOG.md

awk -v line="version: $version+$build" '
  /^version: / { print line; next }
  { print }
' pubspec.yaml >pubspec.yaml.tmp
mv pubspec.yaml.tmp pubspec.yaml

git add CHANGELOG.md pubspec.yaml
# Nothing is staged when the first release already matches both files.
git commit -q --allow-empty -m "chore(release): v$version"
git tag -a "v$version" -m "v$version"

echo "Tagged v$version (build $build). Publish it with:"
echo "  git push origin main v$version"
