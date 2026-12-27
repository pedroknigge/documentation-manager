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

# One awk process extracts all link events; bash builtins test each target
# relative to the linking file, avoiding grep/sed and per-link subshells.
while IFS=$'\t' read -r kind file path target; do
  case "$kind" in
    F)
      FILES=$((FILES + 1))
      ;;
    L)
      LINKS=$((LINKS + 1))
      if [[ "$path" == /* ]]; then
        check="$path"
      elif [[ "$file" == */* ]]; then
        check="${file%/*}/$path"
      else
        check="$path"
      fi
      if [[ ! -e "$check" ]]; then
        if [[ "$BROKEN" -eq 0 ]]; then
          echo "FAIL: broken relative links:" >&2
        fi
        echo "  - $file → $target" >&2
        BROKEN=$((BROKEN + 1))
      fi
      ;;
  esac
done < <(git ls-files --cached --others --exclude-standard '*.md' | awk '
{
  file = $0
  if (file == "") next
  if ((index(file, "docs/") == 1 && file ~ /\.md$/) || file == "skills/documentation-manager/SKILL.md") {
    # in scope
  } else if (index(file, "/") > 0) {
    next
  } else if (file !~ /\.md$/) {
    next
  }
  printf "F\t%s\n", file
  while ((getline line < file) > 0) {
    s = line
    while (match(s, /][(][^)]+[)]/)) {
      target = substr(s, RSTART + 2, RLENGTH - 3)
      s = substr(s, RSTART + RLENGTH)
      if (target == "") continue
      if (substr(target, 1, 7) == "http://" ||
          substr(target, 1, 8) == "https://" ||
          substr(target, 1, 7) == "mailto:" ||
          substr(target, 1, 1) == "#") continue
      p = index(target, "#")
      path = p ? substr(target, 1, p - 1) : target
      if (path == "") continue
      printf "L\t%s\t%s\t%s\n", file, path, target
    }
  }
  close(file)
}')

if [[ "$BROKEN" -gt 0 ]]; then
  echo "FAIL: $BROKEN broken link(s) across $FILES file(s)" >&2
  exit 1
fi

echo "✓ doc links: $LINKS relative links resolve across $FILES files"
