#!/usr/bin/env bash
# Builds the web version and publishes it to the gh-pages branch (GitHub Pages:
# https://bigkemp.github.io/a-git-story/). Usage: tools/deploy_pages.sh <godot binary>
set -euo pipefail
GODOT="$1"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mktemp -d)"
bash "$ROOT/tools/build_web.sh" "$GODOT" "$OUT"
touch "$OUT/.nojekyll"
WORK="$(mktemp -d)"
git -C "$ROOT" worktree add -f "$WORK" gh-pages 2>/dev/null || { git -C "$ROOT" fetch origin gh-pages:gh-pages && git -C "$ROOT" worktree add -f "$WORK" gh-pages; }
find "$WORK" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
cp -r "$OUT"/. "$WORK"/
git -C "$WORK" add -A
git -C "$WORK" commit -qm "Web build $(date -u +%Y-%m-%dT%H:%MZ)" || echo "nothing changed"
git -C "$WORK" push origin gh-pages
git -C "$ROOT" worktree remove --force "$WORK"
echo "pushed; Pages redeploys in about a minute"
