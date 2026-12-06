#!/usr/bin/env bash
# check-contract.sh — enforce the package's prose contract from one manifest.
# One row: file<TAB>concept<TAB>mode. mode is literal or literal-ci.
# Air-gapped: reads tracked repo files only.
set -euo pipefail

ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TSV="${1:-$ROOT/scripts/contract.tsv}"
MISSING="$(mktemp)"
trap 'rm -f "$MISSING"' EXIT

[[ -f "$TSV" ]] || { echo "FAIL: contract manifest not found: $TSV" >&2; exit 1; }

ROWS=0
FILES=0
while IFS=$'\t' read -r file concept mode; do
  [[ -z "${file:-}" || "$file" == \#* ]] && continue
  ROWS=$((ROWS + 1))
  if [[ ! -f "$ROOT/$file" ]]; then
    printf '%s → missing file (token: %s)\n' "$file" "$concept" >> "$MISSING"
    continue
  fi
  if [[ "${mode:-literal}" == "literal-ci" ]]; then
    grep -Fqi -- "$concept" "$ROOT/$file" || printf '%s → %s\n' "$file" "$concept" >> "$MISSING"
  else
    grep -Fq -- "$concept" "$ROOT/$file" || printf '%s → %s\n' "$file" "$concept" >> "$MISSING"
  fi
done < "$TSV"

if [[ -s "$MISSING" ]]; then
  echo "FAIL: contract violations ($(wc -l < "$MISSING" | tr -d ' ')):" >&2
  sed 's/^/  - /' "$MISSING" >&2
  exit 1
fi

FILES=$(awk -F'\t' '!/^#/ && NF >= 2 {seen[$1]=1} END {print length(seen)}' "$TSV")
echo "✓ contract: $ROWS tokens across $FILES files"
