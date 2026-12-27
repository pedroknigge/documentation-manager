#!/usr/bin/env bash
# check-contract.sh — enforce the package's prose contract from one manifest.
# One row: file<TAB>concept<TAB>mode. mode is literal or literal-ci.
# Air-gapped: reads tracked repo files only.
set -euo pipefail

ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TSV="${1:-$ROOT/scripts/contract.tsv}"

[[ -f "$TSV" ]] || { echo "FAIL: contract manifest not found: $TSV" >&2; exit 1; }

# Bash builtins test file presence; one awk process caches each file once and
# checks every row, avoiding a grep fork per row.
while IFS=$'\t' read -r file concept mode; do
  [[ -z "${file:-}" || "$file" == \#* ]] && continue
  if [[ ! -f "$ROOT/$file" ]]; then
    printf 'M\t%s\t%s\n' "$file" "$concept"
  else
    mode_flag="literal"
    [[ "${mode:-literal}" == "literal-ci" ]] && mode_flag="literal-ci"
    printf 'C\t%s\t%s\t%s\n' "$file" "$concept" "$mode_flag"
  fi
done < "$TSV" | awk -v root="$ROOT" -v tsv="$TSV" '
function load(path,  line) {
  if (path in loaded) return
  loaded[path] = 1
  raw[path] = ""
  has[path] = 0
  while ((getline line < (root "/" path)) > 0) {
    raw[path] = raw[path] line "\n"
    has[path] = 1
  }
  close(root "/" path)
  low[path] = tolower(raw[path])
}
BEGIN { FS = "\t"; nrows = 0; nviol = 0 }
{
  nrows++
  if ($1 == "M") {
    viol[++nviol] = $2 " → missing file (token: " $3 ")"
    next
  }
  file = $2
  concept = $3
  load(file)
  if (concept == "") {
    found = has[file]
  } else if ($4 == "literal-ci") {
    found = index(low[file], tolower(concept)) > 0
  } else {
    found = index(raw[file], concept) > 0
  }
  if (!found) viol[++nviol] = file " → " concept
}
END {
  if (nviol > 0) {
    print "FAIL: contract violations (" nviol "):" > "/dev/stderr"
    for (i = 1; i <= nviol; i++) print "  - " viol[i] > "/dev/stderr"
    exit 1
  }
  nfiles = 0
  while ((getline line < tsv) > 0) {
    if (line ~ /^#/) continue
    n = split(line, parts, "\t")
    if (n >= 2) seen[parts[1]] = 1
  }
  close(tsv)
  for (k in seen) nfiles++
  printf "✓ contract: %d tokens across %d files\n", nrows, nfiles
}
'
