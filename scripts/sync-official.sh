#!/usr/bin/env bash
# Sync skills/cf-pin into the official optional-skills tree and update the PR.
#
# One source of truth: this repo. The official copy is regenerated from it and
# stamped with the commit it came from, so nobody hand-edits two trees.
#
#   ./scripts/sync-official.sh            # sync + push the PR branch
#   ./scripts/sync-official.sh --dry-run  # build and commit locally, no push
#
# Env overrides: UPSTREAM_DIR, TARGET_REPO, FORK, BRANCH, CATEGORY, SKILL.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UPSTREAM_DIR="${UPSTREAM_DIR:-$HOME/.cache/cf-pin/official}"
TARGET_REPO="${TARGET_REPO:-NousResearch/hermes-agent}"
FORK="${FORK:-borealBytes/hermes-agent}"
BRANCH="${BRANCH:-add-cf-pin-skill}"
CATEGORY="${CATEGORY:-devops}"
SKILL="${SKILL:-cf-pin}"
DEST="optional-skills/$CATEGORY/$SKILL"
DRY_RUN=0

[ "${1:-}" = "--dry-run" ] && DRY_RUN=1

say() { printf '  %-11s %s\n' "$1" "$2"; }

command -v gh >/dev/null || { echo "error: gh CLI required" >&2; exit 1; }
command -v rsync >/dev/null || { echo "error: rsync required" >&2; exit 1; }

# A 1.6 GB repo, so sparse + blob-filtered: only the skills trees and docs tooling.
if [ ! -d "$UPSTREAM_DIR/.git" ]; then
  say bootstrap "fork + sparse clone into $UPSTREAM_DIR"
  mkdir -p "$(dirname "$UPSTREAM_DIR")"
  gh repo fork "$TARGET_REPO" --clone=false >/dev/null 2>&1 || true
  git clone --depth 1 --filter=blob:none --sparse "https://github.com/$FORK.git" "$UPSTREAM_DIR" >/dev/null
  git -C "$UPSTREAM_DIR" sparse-checkout set --skip-checks \
      skills optional-skills apps/docs website/docs website/scripts hermes_yaml.py >/dev/null
fi

say refresh "syncing fork with $TARGET_REPO"
gh repo sync "$FORK" --source "$TARGET_REPO" >/dev/null 2>&1 || say warn "fork sync skipped"
git -C "$UPSTREAM_DIR" fetch --depth 1 origin main >/dev/null 2>&1
git -C "$UPSTREAM_DIR" checkout -q -B "$BRANCH" origin/main

# Upstream moved the docs tree to apps/docs; older checkouts still have website/.
GEN=""
for cand in apps/docs/scripts/generate-skill-docs.py website/scripts/generate-skill-docs.py; do
  [ -f "$UPSTREAM_DIR/$cand" ] && GEN="$cand" && break
done
if [ -z "$GEN" ]; then
  git -C "$UPSTREAM_DIR" sparse-checkout reapply >/dev/null 2>&1 || true
  for cand in apps/docs/scripts/generate-skill-docs.py website/scripts/generate-skill-docs.py; do
    [ -f "$UPSTREAM_DIR/$cand" ] && GEN="$cand" && break
  done
fi
if [ -z "$GEN" ]; then
  echo "error: cannot find generate-skill-docs.py — delete $UPSTREAM_DIR and re-run" >&2
  exit 1
fi
say docs-tree "$GEN"

say content "$REPO_DIR/skills/$SKILL -> $DEST"
rsync -a --delete "$REPO_DIR/skills/$SKILL/" "$UPSTREAM_DIR/$DEST/"
find "$UPSTREAM_DIR/$DEST" -name __pycache__ -type d -exec rm -rf {} + 2>/dev/null || true

say docs "regenerating skill docs"
( cd "$UPSTREAM_DIR" && python3 "$GEN" >/dev/null )

SRC_SHA="$(git -C "$REPO_DIR" rev-parse HEAD)"
SRC_SHORT="$(git -C "$REPO_DIR" rev-parse --short HEAD)"
SRC_URL="https://github.com/borealBytes/cf-pin/commit/$SRC_SHA"

cd "$UPSTREAM_DIR"
git add -A
if git diff --cached --quiet; then
  say result "already in sync with $SRC_SHORT — nothing to push"
  exit 0
fi

git -c user.name="Boreal Bytes" -c user.email="206480607+borealBytes@users.noreply.github.com" \
    commit -q -m "Add $SKILL skill: share a local page on a Cloudflare Tunnel behind an email + PIN

Vendored from borealBytes/cf-pin@$SRC_SHORT — that repository is the source of
truth; run scripts/sync-official.sh there to update this copy.

Docs regenerated with $GEN."

say commit "$(git rev-parse --short HEAD) (from $SRC_SHORT)"

if [ "$DRY_RUN" = "1" ]; then
  say result "dry run — not pushed"
  exit 0
fi

git push -q --force origin "$BRANCH"
say result "pushed $BRANCH → $TARGET_REPO ($SRC_URL)"
