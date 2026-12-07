#!/usr/bin/env bash
set -euo pipefail

INSTALL_DIR="${HOME}/.local/bin"
STATE_DIR="${TREO_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/treo}"

while (( $# > 0 )); do
  case "$1" in
    --prefix)
      (( $# >= 2 )) || { echo "❌ Thiếu đường dẫn cho --prefix" >&2; exit 1; }
      INSTALL_DIR="$2"
      shift 2
      ;;
    -h|--help)
      echo "Cách dùng: ./uninstall.sh [--prefix <dir>]"
      exit 0
      ;;
    *)
      echo "❌ Tùy chọn không hợp lệ: '$1'" >&2
      exit 1
      ;;
  esac
done

TARGET_BIN="${INSTALL_DIR}/treo"

if [[ -x "$TARGET_BIN" ]]; then
  "$TARGET_BIN" stop >/dev/null 2>&1 || true
fi

if [[ -e "$TARGET_BIN" || -L "$TARGET_BIN" ]]; then
  rm -f "$TARGET_BIN"
  echo "🗑️  Đã gỡ: ${TARGET_BIN}"
else
  echo "ℹ️  Không tìm thấy ${TARGET_BIN}"
fi

if [[ -d "$STATE_DIR" ]]; then
  rm -rf "$STATE_DIR"
  echo "🧹 Đã dọn thư mục trạng thái: ${STATE_DIR}"
fi
