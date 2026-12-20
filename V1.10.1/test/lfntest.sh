#!/bin/bash
# Long names of DOS entries (X86 Multimedia sound port block LFN: 07h path, 0Dh UTF-8) drawn by the cartridge TEXT command.
# MODE=on (default: the fake sound cartridge has 0Dh) or off (IDENT bit 3 = 0: the 8.3 names stay, no TEXT).
cd "$(dirname "$0")"
export TOFF=${TOFF:-4}
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy HZ=${HZ:-3579545}
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}
MODE=${MODE:-on}
[ $MODE = on ] && export LFNT=1
[ $MODE = play ] && export LFNT=1
DRVT=1 USBT=1 VCP=1 NOARG=1 python3 mkrom.py $MV2 1500 40 >/dev/null || exit 1
rm -rf out; mkdir out
K=""
[ $MODE = play ] && K="5.0 5.15 8 0x40  5.4 5.55 8 0x40  5.8 5.95 8 0x40  6.2 6.35 8 0x40  6.6 6.75 8 0x40  7.0 7.15 7 0x80" && export VDUMP_DEFAULT="7.5 8.0 8.5 9.0 9.5"
BTEST="$K" VDUMP="${VDUMP:-${VDUMP_DEFAULT:-5.0 6.0}}" TLIMIT=${TLIMIT:-$([ $MODE = play ] && echo 11 || echo 7)} timeout 600 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
python3 checklfn.py $MODE
