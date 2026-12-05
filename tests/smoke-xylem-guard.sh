#!/usr/bin/env bash
# pak/launch.sh must refuse on xylem before it writes anything: no log folder,
# no manager start (the manager's self-heal rewrites Leaf's Ports runner). On
# stock firmware it must still reach the manager.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

SDCARD="$TMP_ROOT/sd"
PAK="$SDCARD/Apps/mlp1/PortMaster.pak"
EVIDENCE="$TMP_ROOT/manager-ran"
mkdir -p "$PAK/bin"
cp "$ROOT_DIR/pak/launch.sh" "$PAK/launch.sh"
cat >"$PAK/bin/portmaster-mlp1" <<STUB
#!/bin/sh
echo ran >"$EVIDENCE"
STUB
chmod 0755 "$PAK/launch.sh" "$PAK/bin/portmaster-mlp1"

BOARD="$TMP_ROOT/etc/gg/board"
mkdir -p "$(dirname "$BOARD")"
echo mlp1 >"$BOARD"

snapshot() { (cd "$SDCARD" && find . | LC_ALL=C sort); }

# xylem: refused, nothing written, manager never started.
before="$(snapshot)"
status=0
env -u SDCARD_PATH -u USERDATA_PATH -u LOGS_PATH PLATFORM=mlp1 \
    PORTMASTER_MLP1_XYLEM_BOARD_FILE="$BOARD" \
    sh "$PAK/launch.sh" 2>"$TMP_ROOT/xylem.err" || status=$?
[ "$status" -ne 0 ] || { echo "xylem case: launch.sh exited 0" >&2; exit 1; }
grep -q "does not run on xylem" "$TMP_ROOT/xylem.err" ||
    { echo "xylem case: no refusal message" >&2; cat "$TMP_ROOT/xylem.err" >&2; exit 1; }
[ ! -e "$EVIDENCE" ] || { echo "xylem case: manager ran" >&2; exit 1; }
[ "$(snapshot)" = "$before" ] ||
    { echo "xylem case: launch.sh wrote to the card" >&2; diff <(echo "$before") <(snapshot) >&2; exit 1; }
echo "xylem case: ok"

# Stock: no board file, the manager starts.
env -u SDCARD_PATH -u USERDATA_PATH -u LOGS_PATH PLATFORM=mlp1 \
    PORTMASTER_MLP1_XYLEM_BOARD_FILE="$TMP_ROOT/absent" \
    sh "$PAK/launch.sh"
[ "$(cat "$EVIDENCE" 2>/dev/null)" = "ran" ] ||
    { echo "stock case: manager did not run" >&2; exit 1; }
echo "stock case: ok"
