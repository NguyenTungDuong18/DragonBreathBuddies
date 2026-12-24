#!/bin/bash
# Nén nguồn đầy đủ để lưu vào máy Dương (04-code/nguon-day-du.zip)
cd "$(dirname "$0")"; out=${1:-/mnt/user-data/outputs/nguon-day-du.zip}; rm -f "$out"
zip -qr "$out" . -x 'renders/*' 'build.rbxlx' 'tools/rojo' 'tools/lune' 'tools/luau-lsp' '*__pycache__*' 'art/audio/out/*' '*.blend1' 'sourcemap.json'
ls -la "$out"
