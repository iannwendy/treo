#!/usr/bin/env bash
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Trạng thái treo
# @raycast.mode inline
# @raycast.refreshTime 1m
#
# Optional parameters:
# @raycast.icon 🔋
# @raycast.packageName treo
# @raycast.description Hiển thị trạng thái phiên treo hiện tại

set -euo pipefail
export PATH="${HOME}/.local/bin:/opt/homebrew/bin:/usr/local/bin:${PATH}"

STATE_FILE="${TREO_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/treo}/state"
if [[ ! -f "$STATE_FILE" ]]; then
  echo "💤 Không treo"
  exit 0
fi

PID=""
END_EPOCH="0"
MODE="timer"
TARGET_PID=""
while IFS='=' read -r k v; do
  case "$k" in
    PID) PID="$v" ;;
    END_EPOCH) END_EPOCH="$v" ;;
    MODE) MODE="$v" ;;
    TARGET_PID) TARGET_PID="$v" ;;
  esac
done < "$STATE_FILE"

if [[ ! "$PID" =~ ^[0-9]+$ ]] || ! kill -0 "$PID" 2>/dev/null; then
  echo "💤 Không treo"
  exit 0
fi

if [[ "$MODE" == "pid" ]]; then
  echo "☕ Đang treo theo PID ${TARGET_PID}"
  exit 0
fi

NOW="$(date +%s)"
REM=$(( END_EPOCH - NOW ))
if (( REM <= 0 )); then
  echo "☕ Sắp kết thúc"
  exit 0
fi

H=$(( REM / 3600 ))
M=$(( (REM % 3600) / 60 ))
END_STR="$(date -r "$END_EPOCH" "+%H:%M")"
if (( H > 0 )); then
  printf '☕ Còn %dh%02dm (đến %s)\n' "$H" "$M" "$END_STR"
else
  printf '☕ Còn %dm (đến %s)\n' "$M" "$END_STR"
fi
