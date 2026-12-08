#!/usr/bin/env bash
# Prints the changelog entries of one version, or of "Unreleased".
# Usage: changelog_section.sh X.Y.Z|Unreleased [file]
# Fails if the section is absent or holds nothing but subheadings.
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "usage: $0 X.Y.Z|Unreleased [file]" >&2
  exit 2
fi

awk -v name="$1" '
  /^## \[/ {
    inside = (index($0, "## [" name "]") == 1)
    next
  }
  !inside { next }
  # Hold blank lines back until more text follows, to trim both ends.
  /^[[:space:]]*$/ { if (started) blanks = blanks "\n"; next }
  {
    printf "%s%s\n", blanks, $0
    blanks = ""
    started = 1
    if ($0 !~ /^###/) content = 1
  }
  END { exit content ? 0 : 1 }
' "${2:-CHANGELOG.md}"
