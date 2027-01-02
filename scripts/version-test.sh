#!/usr/bin/env bash
# Tests next-version.sh and set-version.sh against a throwaway repository.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail() { echo "version-test: $*" >&2; exit 1; }
git init -q --bare "$T/origin"; git init -q "$T/repo"; cd "$T/repo"
git remote add origin "$T/origin"
git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -q --allow-empty -m one
is() { local got; got=$("$root/scripts/next-version.sh" "$1") || fail "$1 was refused"; [ "$got" = "$2" ] || fail "$1 gave '$got', not '$2'"; }
refused() { if "$root/scripts/next-version.sh" "$1" >/dev/null 2>&1; then fail "'$1' was taken"; fi; }

is --last ""; is minor 0.1.0; is 0.1.0 0.1.0; refused 0.0.0
for t in v0.9.0 v0.10.2 v9.0.0-rc1 v1.2 nightly; do git push -q origin "HEAD:refs/tags/$t"; done
is --last 0.10.2; is patch 0.10.3; is minor 0.11.0; is major 1.0.0; is 0.10.10 0.10.10
for bad in "" 0.10.2 0.9.9 v0.11.0 1.2 1.2.3-rc1 01.2.3 $'1.2.3\n--draft' '1.2.3;id'; do refused "$bad"; done
git remote set-url origin "$T/missing"; refused patch

mkdir -p scripts pkg/app; cp "$root/scripts/set-version.sh" "$root/scripts/version.sh" scripts/
printf 'namespace app\npub const VERSION: str = "0.0.0"\n// 0.0.0\n' > pkg/app/state.blood
scripts/set-version.sh 1.20.3
[ "$(cat pkg/app/state.blood)" = $'namespace app\npub const VERSION: str = "1.20.3"\n// 0.0.0' ] || fail "set-version wrote $(cat pkg/app/state.blood)"
if scripts/set-version.sh 1.2 2>/dev/null; then fail "set-version took 1.2"; fi
echo "version: ok"
