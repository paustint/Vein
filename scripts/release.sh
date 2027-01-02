#!/usr/bin/env bash
# Starts the Release workflow on GitHub, follows it and approves its publication (docs/RELEASING.md).
# The same can be done on github.com: Actions, Release, Run workflow.
# usage: release.sh [patch|minor|major|X.Y.Z]    asks when nothing is given
# When a release is already under way, it goes on with that one.
set -euo pipefail
cd "$(dirname "$0")/.."
repo=paustint/Vein
die() { echo "release: $*" >&2; exit 1; }
ask() { read -r -p "$1 " answer || die "no answer"; }
case "${1:-}" in -*) die "usage: scripts/release.sh [patch|minor|major|X.Y.Z]" ;; esac
command -v gh >/dev/null || die "needs the GitHub CLI: https://cli.github.com"
gh auth status >/dev/null 2>&1 || die "not signed in: gh auth login"

id=$(gh run list --repo $repo --workflow release.yml --event workflow_dispatch --limit 10 --json databaseId,status \
  --jq 'map(select(.status != "completed"))[0].databaseId // empty')
if [ -n "$id" ]; then
  echo "A release is under way."
else
  last=$(scripts/next-version.sh --last)
  sha=$(gh api "repos/$repo/commits/main" --jq .sha)
  bump=${1:-}
  if [ -n "$last" ]; then
    echo "Last release: v$last ($(gh api "repos/$repo/compare/v$last...$sha" --jq .ahead_by) commits since)"
    echo "https://github.com/$repo/compare/v$last...$sha"
  else
    echo "No release yet."
    bump=${bump:-minor}
  fi
  if [ -z "$bump" ]; then
    printf '\n'
    n=0; for b in patch minor major; do n=$((n + 1)); echo "  $n  $b  v$(scripts/next-version.sh $b)"; done
    printf '\n'
    ask "Release [1-3]:"
    case "$answer" in 1) bump=patch ;; 2) bump=minor ;; 3) bump=major ;; *) die "cancelled" ;; esac
  fi
  version=$(scripts/next-version.sh "$bump")
  ask "Build v$version from main at ${sha:0:12}? [y/N]"
  [[ "$answer" =~ ^[yY] ]] || die "cancelled"
  # The run refuses to start when main has moved past the commit shown here.
  id=$(gh api --method POST "repos/$repo/actions/workflows/release.yml/dispatches" -f ref=main \
    -f "inputs[version]=$version" -f "inputs[sha]=$sha" -F return_run_details=true --jq .workflow_run_id)
  [ -n "$id" ] || die "started, but GitHub did not name the run: https://github.com/$repo/actions/workflows/release.yml"
fi
url=https://github.com/$repo/actions/runs/$id
echo "$url"

# Follows the run until it ends ($1 empty) or waits for approval ($1 is "approval"). Each job is printed once, as it ends.
seen=$'\n'
follow() {
  while :; do
    # A failed request is tried again: the build goes on without this script.
    if state=$(gh run view "$id" --repo $repo --json status,conclusion,jobs \
      --jq '"\(.status) \(.conclusion)", (.jobs[] | select(.status == "completed") | "  \(.conclusion)  \(.name)")' 2>/dev/null); then
      while read -r line; do
        case "$seen" in *$'\n'"$line"$'\n'*) ;; *) seen+=$line$'\n'; echo "  $line" ;; esac
      done < <(tail -n +2 <<<"$state")
      read -r status conclusion <<<"$(head -1 <<<"$state")" || true
      if [ "$status" = completed ]; then
        [ "$conclusion" = success ] || die "the run ended as $conclusion. To repeat what failed: gh run rerun $id --repo $repo --failed"
        return
      fi
      if [ "${1:-}" = approval ]; then
        environment=$(gh api "repos/$repo/actions/runs/$id/pending_deployments" \
          --jq '.[].environment | select(.name == "publish") | .id' 2>/dev/null) || environment=
        if [ -n "$environment" ]; then return; fi
      fi
    fi
    sleep 10
  done
}

environment=
follow approval
if [ -n "$environment" ]; then
  tag=$(gh run view "$id" --repo $repo --json jobs --jq '.jobs[].name | select(startswith("Draft v")) | ltrimstr("Draft ")')
  [ -n "$tag" ] || die "the run has no draft: $url"
  gh release download "$tag" --repo $repo --pattern '*.dmg' --dir "dist/$tag" --clobber
  echo "To try it first: open dist/$tag/*.dmg"
  ask "Publish $tag? It cannot be changed afterwards. [y/N]"
  [[ "$answer" =~ ^[yY] ]] || die "$tag is still a draft. Run this again to publish it, or drop it: gh run cancel $id --repo $repo"
  gh api --method POST "repos/$repo/actions/runs/$id/pending_deployments" \
    -F "environment_ids[]=$environment" -f state=approved -f comment="Approved with scripts/release.sh" >/dev/null
  follow
  echo "Published: https://github.com/$repo/releases/tag/$tag"
fi
