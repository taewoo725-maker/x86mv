#!/bin/bash
# X86 Multimedia USB drives: [USB] folder -> drive 2 -> SONG.MV2 plays (OPEN with folder FFFFh) -> ESC -> BS (drive list) -> BS (DOS list)
# MODE=play (default) or MODE=chg (a drive was "plugged" after the list was made: no OPEN, note + drive list)
cd "$(dirname "$0")"
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy HZ=${HZ:-3579545}
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}
if [ "${MODE:-play}" = chg ]; then export USBCHG=1; fi
if [ "${MODE:-play}" = dir ]; then KEYS="4.6 4.75 8 0x40  5.2 5.35 8 0x40  5.8 5.95 7 0x80  6.8 6.95 8 0x40  7.4 7.55 8 0x40  8.0 8.15 7 0x80  9.0 9.15 8 0x40  9.6 9.75 7 0x80  11.6 11.75 7 0x20  13.6 13.75 7 0x20  14.6 14.75 7 0x20"; VDUMP="7.3 11.0 13.0"; fi
USBT=1 VCP=1 NOARG=1 VCLEN=${VCLEN:-300} python3 mkrom.py $MV2 1500 40 >/dev/null || exit 1
rm -rf out; mkdir out
# DOWN DOWN RET (into USB)  DOWN DOWN RET (drive 2)  DOWN DOWN RET (SONG.MV2)  ESC  BS  BS
KEYS=${KEYS:-"4.6 4.75 8 0x40  5.2 5.35 8 0x40  5.8 5.95 7 0x80  6.8 6.95 8 0x40  7.4 7.55 8 0x40  8.0 8.15 7 0x80  9.0 9.15 8 0x40  9.6 9.75 8 0x40  10.2 10.35 7 0x80  14.5 14.65 7 0x04  16.0 16.15 7 0x20  17.0 17.15 7 0x20"}
VDUMP="${VDUMP:-7.3 9.5 13.0 15.5 16.7}" BTEST="$KEYS" TLIMIT=${TLIMIT:-19} timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
python3 checkusb.py ${MODE:-play}
