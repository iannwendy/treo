#!/usr/bin/env bash
# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Dừng treo
# @raycast.mode compact
#
# Optional parameters:
# @raycast.icon 🛑
# @raycast.packageName treo
# @raycast.description Dừng phiên treo hiện tại

set -euo pipefail
export PATH="${HOME}/.local/bin:/opt/homebrew/bin:/usr/local/bin:${PATH}"

exec treo stop
