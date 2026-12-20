#!/bin/bash
# V1.7.0: the SCREEN 6 look of the list (X86MVUI.BIN): list page, drive popup (D), settings page (S), back to the list.  usage: s6test.sh
cd "$(dirname "$0")"; export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy HZ=${HZ:-3579545}
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}
S6UI=1 LFNT=1 DRVT=1 USBT=1 VCP=1 NOARG=1 VCLEN=300 python3 mkrom.py $MV2 1500 40 >/dev/null || exit 1
rm -rf out; mkdir out
# D (popup) 6.0, ESC 8.0, S (settings) 10.0, DOWN 12.0, ESC 14.0
K="6.0 6.15 3 0x02  8.0 8.15 7 0x04  10.0 10.15 5 0x01  12.0 12.15 8 0x40  14.0 14.15 7 0x04"
VDUMP6="5.5 7.4 9.5 11.6 13.0 15.5" BTEST="$K" TLIMIT=17 timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
python3 checks6.py
# play a file from the list and come back: DOWN x3 (A2.MV2), RET 8.0 (plays in SCREEN 2), ESC 12.0, the list is drawn again in SCREEN 6 with entry 3 selected
rm -rf out; mkdir out
K="6.0 6.15 8 0x40  6.5 6.65 8 0x40  7.0 7.15 8 0x40  8.0 8.15 7 0x80  12.0 13.0 7 0x04"
VDUMP6="7.5 9.0 16.5" BTEST="$K" TLIMIT=18 timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
python3 checks6.py play
# A key: every file is listed (ALL FILES in the header), A again: back to MV / MP4 files only
rm -rf out; mkdir out
K="6.0 6.2 2 0x40  10.0 10.2 2 0x40"
VDUMP6="5.5 9.0 14.0" BTEST="$K" TLIMIT=16 timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
python3 checks6.py all
