#!/bin/sh
set -eu

# This pak is for stock firmware. On xylem (Leaf's own OS) it must not run at
# all, because the manager's self-heal would rewrite Leaf's Ports runner; xylem
# has its own PortMaster pak. Refuse before anything is written.
if [ -e "${PORTMASTER_MLP1_XYLEM_BOARD_FILE:-/etc/gg/board}" ]; then
  echo "PortMaster: this build is for stock firmware and does not run on xylem" >&2
  exit 1
fi

PAK_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"

find_sdcard_root() {
  resolver="$PAK_DIR/scripts/resolve-sdcard-root.sh"
  if [ -f "$resolver" ]; then
    PLATFORM="$PLATFORM" "$resolver" "$PAK_DIR"
    return $?
  fi

  case "$PAK_DIR" in
    */Apps/*/*.pak)
      (CDPATH= cd -- "$PAK_DIR/../../.." && pwd)
      ;;
    *)
      echo "cannot resolve Leaf SD root; set SDCARD_PATH" >&2
      return 1
      ;;
  esac
}

PLATFORM="${PLATFORM:-mlp1}"
PAK_SDCARD_ROOT="$(find_sdcard_root)"
export SDCARD_PATH="$PAK_SDCARD_ROOT"

env_sh="$SDCARD_PATH/.system/leaf/platforms/$PLATFORM/launcher/env.sh"
if [ -n "${UMRK_ENV_FILE:-}" ] && [ -f "$UMRK_ENV_FILE" ]; then
  . "$UMRK_ENV_FILE"
elif [ -f "$env_sh" ]; then
  . "$env_sh"
fi

export PLATFORM="${PLATFORM:-mlp1}"
export PORTMASTER_MLP1_PAK_DIR="$PAK_DIR"
export PORTMASTER_MLP1_DATA_DIR="${PORTMASTER_MLP1_DATA_DIR:-${USERDATA_PATH:-$SDCARD_PATH/.userdata/$PLATFORM}/portmaster}"
export PORTMASTER_CONTROLFOLDER="${PORTMASTER_CONTROLFOLDER:-$PORTMASTER_MLP1_DATA_DIR/PortMaster}"
export LEAF_PM_TOOLS_DIR="${LEAF_PM_TOOLS_DIR:-$PORTMASTER_MLP1_DATA_DIR/compat/tools/aarch64/bin}"
if [ -d "$LEAF_PM_TOOLS_DIR" ]; then
  case ":${PATH:-}:" in
    *:"$LEAF_PM_TOOLS_DIR":*) ;;
    *) export PATH="$LEAF_PM_TOOLS_DIR:${PATH:-/usr/bin:/usr/sbin:/bin:/sbin}" ;;
  esac
fi

LOG_DIR="${LOGS_PATH:-${USERDATA_PATH:-$SDCARD_PATH/.userdata/$PLATFORM}/logs}"
mkdir -p "$LOG_DIR" 2>/dev/null || LOG_DIR=/tmp

if [ -n "${UMRK_LAUNCHER_PATH:-}" ] && [ -d "$UMRK_LAUNCHER_PATH/lib" ]; then
  export LD_LIBRARY_PATH="$UMRK_LAUNCHER_PATH/lib:${LD_LIBRARY_PATH:-}"
fi

cd "$PAK_DIR"
exec "$PAK_DIR/bin/portmaster-mlp1" "$@" 2>"$LOG_DIR/portmaster-mlp1.log"
