#!/usr/bin/env bash
# Prepare a folder as an IdeaBar sync repo.
#   ./scripts/init-inbox-repo.sh [path]     (default: ~/Documents/idea-inbox)
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:-$HOME/Documents/idea-inbox}"
TEMPLATE="$DIR/Resources/inbox-template"

mkdir -p "$TARGET"
cd "$TARGET"

if [ ! -d .git ]; then
  git init -q -b main
  echo "→ initialised git repo in $TARGET"
fi

for f in .gitattributes README.md inbox.md; do
  if [ ! -f "$f" ]; then
    cp "$TEMPLATE/$f" .
    echo "→ created $f"
  fi
done

git add -A
if git -c commit.gpgsign=false commit -q -m "init: idea inbox" 2>/dev/null; then
  echo "→ committed initial files"
fi

echo
echo "Ready. Next:"
echo "  git remote add origin git@github.com:<you>/idea-inbox.git"
echo "  git push -u origin main"
