#!/usr/bin/env bash
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Treo (Tùy chỉnh)
# @raycast.mode compact
#
# Optional parameters:
# @raycast.icon ⏱️
# @raycast.packageName treo
# @raycast.description Bật Low Power Mode và treo MacBook theo thời lượng hoặc mốc giờ (vd: 6, 1h30m, 23:30, +1)
# @raycast.argument1 { "type": "text", "placeholder": "3 | 6 | 1h30m | 23:30 | +1" }
# @raycast.argument2 { "type": "text", "placeholder": "Pin tối thiểu % (vd: 15)", "optional": true }

set -euo pipefail
export PATH="${HOME}/.local/bin:/opt/homebrew/bin:/usr/local/bin:${PATH}"

DURATION="${1:-}"
MIN_BATT="${2:-}"

if [[ -n "$MIN_BATT" ]]; then
  exec treo "$DURATION" --min-battery "$MIN_BATT"
else
  exec treo "$DURATION"
fi
