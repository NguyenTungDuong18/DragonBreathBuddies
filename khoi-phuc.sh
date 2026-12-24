#!/bin/bash
# Dựng lại môi trường làm việc trong một phiên Claude mới (Linux). Chạy tại thư mục dbb sau khi giải nén nguon-day-du.zip.
set -e
cd "$(dirname "$0")"
mkdir -p tools
get() { # tên, url
  [ -x "tools/$1" ] && return
  t=$(mktemp -d); curl -fsSL "$2" -o "$t/a.zip"; unzip -qo "$t/a.zip" -d "$t"; find "$t" -type f -name "$1*" ! -name '*.zip' -exec cp {} "tools/$1" \; ; chmod +x "tools/$1"
}
get rojo https://github.com/rojo-rbx/rojo/releases/download/v7.8.1/rojo-7.8.1-linux-x86_64.zip
get lune https://github.com/lune-org/lune/releases/download/v0.11.2/lune-0.11.2-linux-x86_64.zip
get luau-lsp https://github.com/JohnnyMorganz/luau-lsp/releases/download/1.71.0/luau-lsp-linux-x86_64.zip
python3 -c "import bpy" 2>/dev/null || pip install --break-system-packages bpy==5.3.1 numpy scipy scikit-image pillow
./check.sh
tools/lune run tests/run.luau | tail -1
echo "Xong. Đọc docs/00-BAT-DAU-TAI-DAY.md"
