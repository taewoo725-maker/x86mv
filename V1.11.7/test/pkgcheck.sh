#!/bin/bash
# 배포 전 점검 (V1.11.6): 저장하기 전에 반드시 실행한다.  사용: pkgcheck.sh <버전 폴더>   예) pkgcheck.sh /mnt/user-data/outputs/X86MV/V1.11.6
# 1) 폴더의 carttest.inc 가 실제 장치용(CARTTEST equ 0)인지  2) 실행파일 폴더의 X86MV.COM + X86MV8.BIN + X86MVUI.BIN 이 시험 환경에서 시작되어 목록(SCREEN 6, R#0 = 8)이 뜨는지
cd "$(dirname "$0")"
P=$(realpath "$1")
grep -q "^CARTTEST equ 0" "$P/carttest.inc" || { echo "실패: $P/carttest.inc 가 실제 장치용(CARTTEST equ 0)이 아닙니다"; exit 1; }
echo "carttest.inc: 실제 장치용(CARTTEST 0)  OK"
R=$(./pkgsmoke.sh "$P/실행파일" 10)
echo "시작 점검: $R"
echo "$R" | grep -q "R#0 8" && echo "RESULT: PASS" || { echo "RESULT: FAIL (목록이 뜨지 않음)"; exit 1; }
