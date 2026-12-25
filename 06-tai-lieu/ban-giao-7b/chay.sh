# chay song song moi bai kiem: bash W7/chay.sh <thu muc 04-code> [so luong]
cd "$1" || exit 1; O=.kiem; mkdir -p $O; rm -f $O/*.txt
for t in tests/*.luau; do n=$(basename $t .luau); case $n in *_lib|*_env|ride_scene|ride_trace|storyfake|kit) continue;; esac; echo $n; done |
xargs -P ${2:-6} -I{} sh -c './tools/lune.exe run tests/{} > .kiem/{}.txt 2>&1; echo "$? {} $(tail -1 .kiem/{}.txt | cut -c1-120)"' | sort
