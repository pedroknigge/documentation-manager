#!/usr/bin/env bash
# test-skill-hardening.sh — fixtures, golden anchors, version sync, dashboard smoke.
# Thin wrapper: the fast stdlib suite lives in test-skill-hardening.py.
set -euo pipefail
DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec python3 "$DIR/test-skill-hardening.py" "$@"
