#!/bin/bash
# V1.6.0: MV8 playback (module X86MV8.BIN) in openMSX.  MODE=full (cartridge sound, default) | nocart | vram64 | pal
cd "$(dirname "$0")"
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy HZ=${HZ:-3579545}
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}
MODE=${MODE:-full}
MVCONV=${MVCONV:-/tmp/mvconv}                 # X86MVCONV built for Linux (build.txt); SRC = a short clip with sound
SRC=${SRC:-/home/claude/cv/t.mp4}
case $MODE in ovl) MV8=${MV8:-/tmp/s.MV8}; FPS=""; NF=${NF:-20}; TLIMIT=${TLIMIT:-11};; browse) MV8=${MV8:-/tmp/s.MV8}; FPS=""; NF=${NF:-12}; TLIMIT=${TLIMIT:-19};; keys) MV8=${MV8:-/tmp/s2.MV8}; FPS="-fps 7.5"; NF=${NF:-30}; TLIMIT=${TLIMIT:-40};; vram64) MV8=${MV8:-/tmp/s.MV8}; FPS=""; NF=${NF:-6};; *) MV8=${MV8:-/tmp/s.MV8}; FPS=""; NF=${NF:-20};; esac
FMT=${FMT:-8}
if [ "$FMT" = 5 ]; then MV8=${MV8_5:-/tmp/s.MV5}; [ "$MODE" = keys ] && MV8=/tmp/s.MV5; NF=${NF5:-30}; fi
if [ ! -f $MV8 ]; then $MVCONV $SRC -fmt $FMT $FPS -o $MV8 -t 4 >/dev/null 2>&1; fi
CARTENV=1; [ "$MODE" = nocart ] && CARTENV=0
[ "$MODE" = browse ] && export NOARG=1 ONLYMV8=1 VDUMP="4.5 17.0"
MV8F=$MV8 CART=$CARTENV NOARG=${NOARG:-0} PROD=${PROD:-} python3 mkrom.py $MV2 0 $NF >/dev/null || exit 1
rm -rf out; mkdir out
MACH=${MACHINE:-C-BIOS_MSX2}
[ "$MODE" = vram64 ] && MACH=${MACHINE:-C-BIOS_MSX2}
[ "$MODE" = ovl ] && { KEYS="5.0 6.2 8 0x01"; export DUMP8T=8.5; }
[ "$MODE" = browse ] && KEYS="5.0 5.9 7 0x80"
[ "$MODE" = keys ] && KEYS="4.9 5.9 8 0x01  7.0 8.0 8 0x01  8.3 9.3 8 0x10  9.6 10.6 8 0x20  12.5 13.5 7 0x04"
[ "$MODE" = vram64 ] && export POKEVMASK=3
MV8CHK=1 MIDN=999 TLIMIT=${TLIMIT:-30} BTEST="${KEYS:-}" timeout 900 openmsx -machine $MACH -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
if [ "$MODE" = vram64 ] && [ "$FMT" != 5 ]; then grep -a "^log" out/info.txt | tr -d "\000-\010\016-\037"; grep -aq "128 KB of VRAM" out/info.txt && echo "RESULT: PASS" || echo "RESULT: FAIL"; exit; fi
if [ "$MODE" = browse ]; then python3 checkbr8.py; exit; fi
if [ "$MODE" = keys ]; then python3 checkcart8.py $MV8 $NF; exit; fi
python3 checkmv8.py $MV8 $NF $MODE
[ "$MODE" = ovl ] && exit
[ "$MODE" != nocart ] && python3 checkcart8.py $MV8 $NF
