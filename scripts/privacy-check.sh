#!/usr/bin/env bash
#
# Pre-push privacy check.
#
# Scans the working tree AND every commit in history for credential-shaped
# strings, absolute home paths, and unexpected commit authors. Deleted files
# still live in .git, which is why history is checked and not just `grep -r`.
#
#   ./scripts/privacy-check.sh
#   ./scripts/privacy-check.sh 'acme-corp|internal\.host'
#
# Exit codes: 0 = clean, 1 = review needed.

set -uo pipefail

cd "$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "error: not inside a git repository" >&2
  exit 1
}

if [ -t 1 ]; then
  RED=$'\033[31m'; GRN=$'\033[32m'; YEL=$'\033[33m'; DIM=$'\033[2m'; BLD=$'\033[1m'; RST=$'\033[0m'
else
  RED=''; GRN=''; YEL=''; DIM=''; BLD=''; RST=''
fi

SELF="scripts/privacy-check.sh"
EXTRA_PATTERNS="${*:-}"

ISSUES=0
WARNINGS=0

ok()    { printf "  %s✓%s %s\n"        "$GRN" "$RST" "$1"; }
warn()  { printf "  %s!%s %s\n"        "$YEL" "$RST" "$1"; WARNINGS=$((WARNINGS + 1)); }
bad()   { printf "  %s✗%s %s\n"        "$RED" "$RST" "$1"; ISSUES=$((ISSUES + 1)); }
head2() { printf "\n%s▸ %s%s\n"        "$DIM" "$1" "$RST"; }

echo "${BLD}privacy check${RST} — $(pwd)"

# ---------------------------------------------------------------------------
head2 "tracked files"
printf "  %s\n" "$(git ls-files | wc -l | tr -d ' ') files"
git ls-files | sed 's/^/    /' | head -40
[ "$(git ls-files | wc -l)" -gt 40 ] && echo "    …"

# ---------------------------------------------------------------------------
head2 "commit identities"
echo "  commits: $(git rev-list --all --count)   branches: $(git branch -a | wc -l | tr -d ' ')   tags: $(git tag | wc -l | tr -d ' ')"
while IFS= read -r line; do
  [ -n "$line" ] && echo "    $line"
done < <(git log --all --format='%an <%ae>' | sort -u)

if git log --all --format='%ae' | grep -qE '^(root|user)@|@example\.(com|org)$'; then
  warn "placeholder author email in history ($(git log --all --format='%ae' | grep -E '^(root|user)@|@example\.(com|org)$' | sort -u | tr '\n' ' '))"
fi

# ---------------------------------------------------------------------------
head2 "history scan (all commits, all diffs)"

SECRETS='BEGIN [A-Z ]*PRIVATE KEY|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}|AIza[0-9A-Za-z_-]{35}|sk-[A-Za-z0-9]{20,}|api[_-]?key[[:space:]]*[:=]|passw(or)?d[[:space:]]*[:=]|secret[[:space:]]*[:=]|access[_-]?token[[:space:]]*[:=]'
PATHS='/Users/[A-Za-z]|/home/[a-z]|C:\\\\Users'

SCAN="$SECRETS|$PATHS"
[ -n "$EXTRA_PATTERNS" ] && SCAN="$SCAN|$EXTRA_PATTERNS"

HITS=$(git log -p --all -- . ":(exclude)$SELF" 2>/dev/null \
  | grep -inE "$SCAN" \
  | grep -vE '^[0-9]+:(commit |Author:|Date:)' \
  | head -20)

if [ -n "$HITS" ]; then
  bad "possible sensitive strings in history:"
  printf "%s\n" "$HITS" | sed 's/^/    /'
else
  ok "no credential or home-path patterns in any commit"
fi

# ---------------------------------------------------------------------------
head2 "leftover objects"
DANGLING=$(git fsck --unreachable --dangling 2>/dev/null | grep -vE '^Checking' | head -10)
if [ -n "$DANGLING" ]; then
  warn "unreachable objects present (deleted content may still be recoverable):"
  printf "%s\n" "$DANGLING" | sed 's/^/    /'
else
  ok "no dangling or unreachable objects"
fi

REFS=$(git reflog --all 2>/dev/null | wc -l | tr -d ' ')
[ "$REFS" -gt 5 ] && warn "reflog has $REFS entries — you rewrote history recently" || ok "reflog clean ($REFS entries)"

# ---------------------------------------------------------------------------
head2 "file names"
if git ls-files | grep -qiE 'secret|credential|passwd|password|token|\.env$|\.pem$|\.key$|\.p12$|id_rsa|id_ed25519'; then
  bad "suspicious file names:"
  git ls-files | grep -iE 'secret|credential|passwd|password|token|\.env$|\.pem$|\.key$|\.p12$|id_rsa|id_ed25519' | sed 's/^/    /'
else
  ok "no credential-looking file names"
fi

# ---------------------------------------------------------------------------
head2 "working tree"
if [ -n "$(git status --porcelain)" ]; then
  warn "uncommitted changes present (they will not be pushed, but check them):"
  git status --porcelain | sed 's/^/    /'
else
  ok "working tree clean"
fi

IGNORED=$(git status --ignored --short 2>/dev/null | grep '^!!' | awk '{print $2}' | head -10)
if [ -n "$IGNORED" ]; then
  echo "  ${DIM}ignored (not pushed):${RST}"
  printf "%s\n" "$IGNORED" | sed 's/^/    /'
fi

# ---------------------------------------------------------------------------
head2 "remotes and binaries"

if git remote -v 2>/dev/null | grep -qE '://[^/@]+:[^/@]+@'; then
  bad "a remote URL contains embedded credentials"
else
  ok "no credentials embedded in remote URLs"
fi

BIG=$(git ls-files -z | xargs -0 ls -l 2>/dev/null | awk '$5 > 1048576 {print $5, $9}' | head -5)
[ -n "$BIG" ] && warn "tracked files over 1 MB:" && printf "%s\n" "$BIG" | sed 's/^/    /' || ok "no large tracked files"

BIN=$(git ls-files -z | xargs -0 file 2>/dev/null | grep -viE 'text|empty|script|json|plist' | head -5)
[ -n "$BIN" ] && warn "binary files tracked:" && printf "%s\n" "$BIN" | sed 's/^/    /' || ok "all tracked files are text"

# ---------------------------------------------------------------------------
echo
if [ "$ISSUES" -gt 0 ]; then
  printf "%s%s%d issue(s), %d warning(s) — review before pushing.%s\n" "$BLD" "$RED" "$ISSUES" "$WARNINGS" "$RST"
  exit 1
elif [ "$WARNINGS" -gt 0 ]; then
  printf "%s%d warning(s), nothing blocking.%s\n" "$YEL" "$WARNINGS" "$RST"
  exit 0
else
  printf "%s%s clean%s\n" "$BLD" "$GRN" "$RST"
  exit 0
fi
