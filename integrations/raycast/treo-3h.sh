#!/usr/bin/env bash
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Treo 3 giờ
# @raycast.mode silent
#
# Optional parameters:
# @raycast.icon ☕
# @raycast.packageName treo
# @raycast.description Bật Low Power Mode, treo MacBook 3 giờ (bảo vệ pin 15%) và tắt màn hình

set -euo pipefail
export PATH="${HOME}/.local/bin:/opt/homebrew/bin:/usr/local/bin:${PATH}"

exec treo 3 --min-battery 15
