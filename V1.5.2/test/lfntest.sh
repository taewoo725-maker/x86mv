#!/bin/bash
# Long names of DOS entries (X86 Multimedia sound port block LFN: 07h path, 0Dh UTF-8) drawn by the cartridge TEXT command.
# MODE=on (default: the fake sound cartridge has 0Dh) or off (IDENT bit 3 = 0: the 8.3 names stay, no TEXT).
cd "$(dirname "$0")"
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy HZ=${HZ:-3579545}
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}
MODE=${MODE:-on}
[ $MODE = on ] && export LFNT=1
DRVT=1 USBT=1 VCP=1 NOARG=1 python3 mkrom.py $MV2 1500 40 >/dev/null || exit 1
rm -rf out; mkdir out
VDUMP="${VDUMP:-5.0 6.0}" TLIMIT=${TLIMIT:-7} timeout 600 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
python3 checklfn.py $MODE
