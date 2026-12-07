#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_BIN="${SCRIPT_DIR}/bin/treo"
SOURCE_COMP="${SCRIPT_DIR}/completions/_treo"
INSTALL_DIR="${HOME}/.local/bin"
COMP_DIR="${HOME}/.local/share/zsh/site-functions"
MODE="link"
INSTALL_COMP=1

usage() {
  cat <<'EOF'
Cách dùng:
  ./install.sh                       Cài symlink ~/.local/bin/treo + Zsh completion (mặc định)
  ./install.sh --copy                Sao chép file độc lập thay vì symlink
  ./install.sh --prefix <dir>        Chọn thư mục cài binary (mặc định: ~/.local/bin)
  ./install.sh --completions-dir <d> Chọn thư mục cài _treo (mặc định: ~/.local/share/zsh/site-functions)
  ./install.sh --no-completions      Không cài Zsh tab-completion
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
    --completions-dir)
      (( $# >= 2 )) || { echo "❌ Thiếu đường dẫn cho --completions-dir" >&2; exit 1; }
      COMP_DIR="$2"
      shift 2
      ;;
    --no-completions)
      INSTALL_COMP=0
      shift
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

if [[ "$INSTALL_COMP" == "1" && -f "$SOURCE_COMP" ]]; then
  mkdir -p "$COMP_DIR"
  TARGET_COMP="${COMP_DIR}/_treo"
  if [[ "$MODE" == "link" ]]; then
    ln -sfn "$SOURCE_COMP" "$TARGET_COMP"
  else
    rm -f "$TARGET_COMP"
    install -m 644 "$SOURCE_COMP" "$TARGET_COMP"
  fi
  echo "✅ Đã cài Zsh completion: ${TARGET_COMP}"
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

if [[ "$INSTALL_COMP" == "1" ]]; then
  echo "💡 Để kích hoạt Tab-completion trong Zsh, đảm bảo ~/.zshrc có:"
  echo "   fpath=(\"${COMP_DIR}\" \$fpath) && autoload -Uz compinit && compinit"
fi
