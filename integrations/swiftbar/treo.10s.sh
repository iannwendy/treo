#!/usr/bin/env bash
# SwiftBar / xbar plugin for `treo` (refreshes every 10s)
# Copy or symlink into your SwiftBar plugins folder.

set -euo pipefail
export PATH="${HOME}/.local/bin:/opt/homebrew/bin:/usr/local/bin:${PATH}"

TREO_CMD="$(command -v treo || echo "${HOME}/.local/bin/treo")"
STATE_FILE="${TREO_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/treo}/state"

active=0
PID=""
END_EPOCH="0"
MODE="timer"
TARGET_PID=""
MIN_BATTERY="0"

if [[ -f "$STATE_FILE" ]]; then
  while IFS='=' read -r k v; do
    case "$k" in
      PID) PID="$v" ;;
      END_EPOCH) END_EPOCH="$v" ;;
      MODE) MODE="$v" ;;
      TARGET_PID) TARGET_PID="$v" ;;
      MIN_BATTERY) MIN_BATTERY="$v" ;;
    esac
  done < "$STATE_FILE"

  if [[ "$PID" =~ ^[0-9]+$ ]] && kill -0 "$PID" 2>/dev/null; then
    comm="$(ps -p "$PID" -o comm= 2>/dev/null || true)"
    [[ "$comm" == *caffeinate* ]] && active=1
  fi
fi

if [[ "$active" == "1" ]]; then
  if [[ "$MODE" == "pid" ]]; then
    echo "☕ PID ${TARGET_PID}"
  else
    now="$(date +%s)"
    rem=$(( END_EPOCH - now ))
    (( rem < 0 )) && rem=0
    h=$(( rem / 3600 ))
    m=$(( (rem % 3600) / 60 ))
    if (( h > 0 )); then
      printf '☕ %dh%02dm\n' "$h" "$m"
    else
      printf '☕ %dm\n' "$m"
    fi
  fi
  echo "---"
  if [[ "$MODE" == "timer" && "$END_EPOCH" =~ ^[0-9]+$ && "$END_EPOCH" != "0" ]]; then
    echo "Tự tắt lúc: $(date -r "$END_EPOCH" "+%H:%M (%d/%m)")"
    (( MIN_BATTERY > 0 )) && echo "Bảo vệ pin: <= ${MIN_BATTERY}%"
    echo "---"
    echo "Gia hạn +30 phút | bash='${TREO_CMD}' param1='+30m' param2='--no-off' terminal=false refresh=true"
    echo "Gia hạn +1 giờ | bash='${TREO_CMD}' param1='+1' param2='--no-off' terminal=false refresh=true"
  fi
  echo "🛑 Dừng treo | bash='${TREO_CMD}' param1='stop' terminal=false refresh=true"
else
  echo "💤"
  echo "---"
  echo "Treo 1 giờ (tắt màn hình) | bash='${TREO_CMD}' param1='1' param2='-b' param3='15' terminal=false refresh=true"
  echo "Treo 3 giờ (tắt màn hình) | bash='${TREO_CMD}' param1='3' param2='-b' param3='15' terminal=false refresh=true"
  echo "Treo 6 giờ (tắt màn hình) | bash='${TREO_CMD}' param1='6' param2='-b' param3='15' terminal=false refresh=true"
  echo "---"
  echo "Treo 3 giờ (giữ màn hình) | bash='${TREO_CMD}' param1='3' param2='--no-off' terminal=false refresh=true"
fi

echo "---"
echo "⚡ Bật Low Power Mode | bash='${TREO_CMD}' param1='lowpower' param2='on' terminal=false refresh=true"
echo "🚀 Tắt Low Power Mode | bash='${TREO_CMD}' param1='lowpower' param2='off' terminal=false refresh=true"
echo "📒 Xem lịch sử treo | bash='${TREO_CMD}' param1='log' terminal=true"
