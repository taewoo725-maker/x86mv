#!/bin/bash
# Drive popup (D key): A: -> C: (own files) -> USB 2 (Clips) -> C: (last place + selected name remembered) -> USB 2 (Clips and K.MV2 remembered)
cd "$(dirname "$0")"
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy HZ=${HZ:-3579545}
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}
USBT=1 VCP=1 DRVT=1 NOARG=1 python3 mkrom.py $MV2 1500 40 >/dev/null || exit 1
rm -rf out; mkdir out
K="4.6 4.75 3 0x02  5.6 5.75 8 0x40  6.2 6.35 7 0x80  7.6 7.75 8 0x40  8.4 8.55 3 0x02  9.2 9.35 8 0x40  9.6 9.75 8 0x40  10.0 10.15 8 0x40  10.6 10.75 7 0x80  12.0 12.15 8 0x40  12.5 12.65 7 0x80  13.2 13.35 8 0x40  14.4 14.55 3 0x02  15.0 15.15 8 0x20  15.4 15.55 8 0x20  15.8 15.95 8 0x20  16.4 16.55 7 0x80  18.0 18.15 3 0x02  18.6 18.75 8 0x40  19.0 19.15 8 0x40  19.4 19.55 8 0x40  20.4 20.55 7 0x80  22.8 22.95 7 0x20  23.6 23.75 7 0x04"
VDUMP="${VDUMP:-5.3 7.2 9.0 11.6 14.0 15.2 17.6 22.0 23.3}" BTEST="${KEYS:-$K}" TLIMIT=${TLIMIT:-25} timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
python3 checkdrv.py
