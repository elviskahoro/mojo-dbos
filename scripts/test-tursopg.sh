#!/usr/bin/env bash
# Run dbos-mojo tests against the Turso fork's tursopg PG wire listener.
#
# Build tursopg first, e.g.:
#   cd ../turso && cargo build -p tursopg
#
# Usage: MOJO=.venv/bin/mojo ./scripts/test-tursopg.sh [run-tests.sh args...]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TURSOPG="${TURSOPG:-$ROOT/../turso/target/debug/tursopg}"
if [ ! -x "$TURSOPG" ]; then
  echo "missing tursopg binary: $TURSOPG (set TURSOPG= or build with: cargo build -p tursopg)" >&2
  exit 1
fi
TMP="$ROOT/.context/tmp"
mkdir -p "$TMP"
DB="$TMP/dbos_tursopg_$$.db"
LOG="$TMP/tursopg_$$.log"
rm -f "$DB"
"$TURSOPG" "$DB" --server 127.0.0.1:0 >"$LOG" 2>&1 &
PID=$!
cleanup() { kill "$PID" 2>/dev/null || true; rm -f "$DB"; }
trap cleanup EXIT
for _ in $(seq 1 60); do
  grep -q 'PostgreSQL server listening' "$LOG" && break
  sleep 0.2
done
grep 'PostgreSQL server listening' "$LOG"
PORT=$(grep -oP '127.0.0.1:\K[0-9]+' "$LOG")
export DBOS_TEST_URL="postgresql://turso@127.0.0.1:${PORT}/main"
cd "$ROOT"
MOJO="${MOJO:-$ROOT/.venv/bin/mojo}" "$ROOT/run-tests.sh" "$@"