#!/bin/bash
# 배포한 실행 파일(X86MV.COM + X86MV8.BIN + X86MVUI.BIN)을 그대로 시험 환경에서 시작해 목록이 뜨는지 본다.  사용: pkgsmoke.sh <실행파일 폴더> [시험 시간(초)]
cd "$(dirname "$0")"
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy HZ=${HZ:-3579545}
PKGDIR=$(realpath "$1") PROD=1 NOARG=1 python3 mkrom_pkg.py ${MV2:-/home/claude/flyhigh/FLYHIGH.mv2} 1500 40 >/dev/null 2>&1 || { echo "ROM 만들기 실패"; exit 1; }
rm -rf out; mkdir out
TLIMIT=${2:-10} timeout 300 openmsx -machine ${MACHINE:-C-BIOS_MSX2+} -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
grep -a "^R#0\|^log\|^jiffy\|^done" out/info.txt | tr -d '\000-\010\016-\037' | tr '\n' ' '; echo
