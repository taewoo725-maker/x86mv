#!/bin/bash
# browser: incremental updates (cursor, scroll) must give exactly the page a full redraw gives.  usage: brtest.sh "D30 U30 F"
cd "$(dirname "$0")"
export TOFF=${TOFF:-4}; export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy
mapfile -t L < <(python3 brseq.py "$1")
rm -rf out; mkdir out
VDUMP="${L[1]}" HZ=3579545 BTEST="${L[0]}" TLIMIT=${L[2]} timeout 1800 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
set -- ${L[1]}; n=0
while [ $# -ge 2 ]; do n=$((n+1)); echo "  compare $n: $(python3 brcmp.py out/vd_$1.bin out/vd_$2.bin | tr '\n' ' ')"; shift 2; done
