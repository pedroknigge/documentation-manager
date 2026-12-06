#!/usr/bin/env bash
# check-doc-links.sh — relative Markdown link integrity for package docs.
# Scope: root *.md, docs/**, SKILL.md. Templates, consumer-relative
# reference examples, and fixtures are excluded: their links point at a
# consumer repo, not this one.
# Air-gapped: reads tracked files only.
set -euo pipefail

ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

FILES=0
LINKS=0
BROKEN=0

fail() {
  if [[ "$BROKEN" -eq 0 ]]; then
    echo "FAIL: broken relative links:" >&2
  fi
  echo "  - $*" >&2
  BROKEN=$((BROKEN + 1))
}

while IFS= read -r file; do
  [[ -n "$file" ]] || continue
  case "$file" in
    docs/*.md|skills/documentation-manager/SKILL.md) ;;
    */*) continue ;;
    *.md) ;;
    *) continue ;;
  esac
  FILES=$((FILES + 1))
  dir="$(dirname "$file")"
  while IFS= read -r target; do
    [[ -n "$target" ]] || continue
    case "$target" in
      http://*|https://*|mailto:*|\#*) continue ;;
    esac
    path="${target%%#*}"
    [[ -n "$path" ]] || continue
    LINKS=$((LINKS + 1))
    ( cd "$dir" && [[ -e "$path" ]] ) || fail "$file → $target"
  done < <(grep -oE '\]\([^)]+\)' "$file" 2>/dev/null | sed 's/^](//; s/)$//' || true)
done < <(git ls-files --cached --others --exclude-standard '*.md')

if [[ "$BROKEN" -gt 0 ]]; then
  echo "FAIL: $BROKEN broken link(s) across $FILES file(s)" >&2
  exit 1
fi

echo "✓ doc links: $LINKS relative links resolve across $FILES files"
