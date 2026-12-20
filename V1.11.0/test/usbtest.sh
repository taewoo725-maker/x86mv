#!/bin/bash
# X86 Multimedia USB drives through the drive popup (D key): D -> USB 2 (Drive 2) -> SONG.MV2 plays (OPEN with folder FFFFh) -> ESC -> BS (popup) -> ESC
# MODE=play (default), chg (a drive was "plugged" after the list was made: no OPEN, note) or dir (folder in / out with CD)
cd "$(dirname "$0")"
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy HZ=${HZ:-3579545}
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}
MODE=${MODE:-play}
export TOFF=${TOFF:-4}
TLIMIT=${TLIMIT:-24}; export TLIMIT
[ $MODE = chg ] && export USBCHG=1
[ $MODE = lg ] && export LFNT=1
[ $MODE = mp4 ] && export MP4T=1
[ $MODE = mv ] && export MVT=1 MP4T=0
[ $MODE = mvc ] && export MVT=1 MP4T=0
[ $MODE = krpath ] && export KRF=1
# popup entries: A: C: D: Drive 2 (USB 0 and 1 are hidden).  D, DOWN x3, RET = Drive 2
SEL="4.6 4.75 3 0x02  5.6 5.75 8 0x40  6.0 6.15 8 0x40  6.4 6.55 8 0x40  7.4 7.55 7 0x80"
case $MODE in
 play|chg) K="$SEL  8.4 8.55 8 0x40  8.8 8.95 8 0x40  9.2 9.35 8 0x40  9.8 9.95 7 0x80  14.5 14.65 7 0x04  16.0 16.15 7 0x20  17.2 17.35 7 0x04"; V="6.9 8.0 13.0 15.5 17.8"; [ $MODE = chg ] && V="6.9 10.5" ;;
 kr) K="$SEL"; V="6.9 9.0" ;;
 lg) K="$SEL"; V="6.9 9.0" ;;
 krplay) K="$SEL  8.4 8.55 8 0x40  8.8 8.95 8 0x40  9.4 9.55 7 0x80  14.5 14.65 7 0x04"; V="9.0"; MDUMP="${MDUMP:-11.0}"; TLIMIT=${TLIMIT:-17} ;;
 krpath) K="$SEL  8.4 8.55 8 0x40  8.9 9.05 7 0x80"; V="7.5 10.0" ;;
 mp4) K="$SEL  8.4 8.55 8 0x40  8.8 8.95 8 0x40  9.2 9.35 8 0x40  9.6 9.75 8 0x40  10.2 10.35 7 0x80"; V="9.9 12.0" ;;
 mv) K="$SEL  8.4 8.55 8 0x40  8.8 8.95 8 0x40  9.2 9.35 8 0x40  9.6 9.75 8 0x40  10.2 10.35 7 0x80  14.5 14.65 7 0x04"; V="9.9 12.0" ;;
 mvc) K="$SEL  8.4 8.55 8 0x40  8.8 8.95 8 0x40  9.2 9.35 8 0x40  9.8 9.95 7 0x80"; V="9.9 12.0" ;;
 dir) K="$SEL  8.4 8.55 8 0x40  8.9 9.05 7 0x80  10.4 10.55 7 0x20  11.4 11.55 7 0x20  12.4 12.55 7 0x04"; V="6.9 8.0 10.0 13.0" ;;
esac
DRVT=1 USBT=1 VCP=1 NOARG=1 VCLEN=${VCLEN:-300} python3 mkrom.py $MV2 1500 40 >/dev/null || exit 1
rm -rf out; mkdir out
MDUMP="${MDUMP:-}" VDUMP="${VDUMP:-$V}" BTEST="${KEYS:-$K}" TLIMIT=${TLIMIT:-19} timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
python3 checkusb.py $MODE
