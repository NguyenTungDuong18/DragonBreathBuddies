#!/bin/bash
# kiểm tra kiểu + build
cd "$(dirname "$0")"
tools/rojo sourcemap default.project.json -o sourcemap.json --include-non-scripts >/dev/null
tools/luau-lsp analyze --defs=tools/globalTypes.d.luau --sourcemap=sourcemap.json --ignore="**/MeshData/**" src "$@"
tools/rojo build default.project.json -o build.rbxlx
