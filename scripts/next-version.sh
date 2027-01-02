#!/usr/bin/env bash
# Prints the version a release would get, from the highest vX.Y.Z tag on origin.
# usage: next-version.sh patch|minor|major|X.Y.Z
#        next-version.sh --last     the last release, or nothing when there is none
set -euo pipefail
die() { echo "next-version: $*" >&2; exit 1; }
number='(0|[1-9][0-9]*)'
plain="^$number\.$number\.$number\$"

tags=$(git ls-remote --tags --refs origin 'refs/tags/v*') || die "cannot read the tags of origin"
last=$(sed -n 's|.*refs/tags/v||p' <<<"$tags" | { grep -E "$plain" || true; } | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)
IFS=. read -r major minor patch <<<"${last:-0.0.0}"
case "${1:-}" in
  --last) echo "$last"; exit ;;
  patch) next=$major.$minor.$((patch + 1)) ;;
  minor) next=$major.$((minor + 1)).0 ;;
  major) next=$((major + 1)).0.0 ;;
  *)
    # [[ =~ ]] takes the whole text, where grep would take any one matching line.
    [[ "${1:-}" =~ $plain ]] || die "give patch, minor, major or a version such as 1.2.3"
    next=$1
    highest=$(printf '%s\n' "${last:-0.0.0}" "$next" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)
    [ "$next" != "${last:-0.0.0}" ] && [ "$highest" = "$next" ] || die "$next is not newer than ${last:-0.0.0}"
    ;;
esac
echo "$next"
