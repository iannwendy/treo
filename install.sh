#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_BIN="${SCRIPT_DIR}/bin/treo"
INSTALL_DIR="${HOME}/.local/bin"
MODE="link"

usage() {
  cat <<'EOF'
Cách dùng:
  ./install.sh                  Cài symlink tới ~/.local/bin/treo (mặc định, tự cập nhật khi git pull)
  ./install.sh --copy           Sao chép file độc lập vào ~/.local/bin/treo
  ./install.sh --prefix <dir>   Chọn thư mục cài đặt khác (mặc định: ~/.local/bin)
EOF
}

while (( $# > 0 )); do
  case "$1" in
    --link)
      MODE="link"
      shift
      ;;
    --copy)
      MODE="copy"
      shift
      ;;
    --prefix)
      (( $# >= 2 )) || { echo "❌ Thiếu đường dẫn cho --prefix" >&2; exit 1; }
      INSTALL_DIR="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "❌ Tùy chọn không hợp lệ: '$1'" >&2
      usage >&2
      exit 1
      ;;
  esac
done

[[ -f "$SOURCE_BIN" ]] || { echo "❌ Không tìm thấy ${SOURCE_BIN}" >&2; exit 1; }
chmod +x "$SOURCE_BIN"
mkdir -p "$INSTALL_DIR"

TARGET_BIN="${INSTALL_DIR}/treo"

if [[ "$MODE" == "link" ]]; then
  ln -sfn "$SOURCE_BIN" "$TARGET_BIN"
  echo "✅ Đã tạo symlink: ${TARGET_BIN} -> ${SOURCE_BIN}"
else
  rm -f "$TARGET_BIN"
  install -m 755 "$SOURCE_BIN" "$TARGET_BIN"
  echo "✅ Đã sao chép: ${TARGET_BIN}"
fi

case ":${PATH}:" in
  *":${INSTALL_DIR}:"*)
    echo "🚀 Sẵn sàng! Thử chạy: treo --help"
    ;;
  *)
    echo ""
    echo "⚠️  '${INSTALL_DIR}' chưa có trong PATH. Thêm dòng sau vào ~/.zshrc rồi mở lại Terminal:"
    echo "   export PATH=\"${INSTALL_DIR}:\$PATH\""
    ;;
esac
