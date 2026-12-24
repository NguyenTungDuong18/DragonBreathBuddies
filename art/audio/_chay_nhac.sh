#!/bin/bash
# Chạy các bài nhạc, mỗi lần hai bài để khỏi hết RAM
cd "$(dirname "$0")"
export PYTHONUTF8=1
PY=../../../venv-amthanh/Scripts/python.exe
$PY -u nhac_bay.py bay > out/log_bay.txt 2>&1 &
$PY -u nhac_quang_truong.py > out/log_plaza.txt 2>&1 &
wait
$PY -u nhac_bay.py bay_xa > out/log_flight.txt 2>&1 &
$PY -u nhac_dong_ngoc.py > out/log_cave.txt 2>&1 &
wait
$PY -u nhac_nen_khac.py > out/log_hn.txt 2>&1
echo XONG > out/log_xong.txt
