#!/bin/bash
# V1.11.0: MP4 of the MSX disk (X86MSX 8.0.109): the browser's DOS list, RET on M.MP4 -> SETPATH (drive, "\M.MP4") then OPEN with folder FFFDh.
# MODE=play (default, current drive C:), err8 / err9 (the cartridge answers OPEN with code 8 / 9: the note shows the message), old (caps bit 5 = 0: the old note)
cd "$(dirname "$0")"
export TOFF=${TOFF:-4}
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy HZ=${HZ:-3579545}
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}
MODE=${MODE:-play}
[ $MODE = err8 ] && export MSXDE=8
[ $MODE = err9 ] && export MSXDE=9
[ $MODE = err11 ] && export MSXDE=11
export MP4DISK=1
[ $MODE = m4v -o $MODE = mov -o $MODE = avi ] && export MP4DISK=2 NDOWN=$([ $MODE = m4v ] && echo 6 || ([ $MODE = mov ] && echo 7 || echo 9))
[ $MODE = old ] && MSXD=0 || export MSXD=1
K=""; t=4.6
for i in $(seq 1 ${NDOWN:-5}); do K="$K $t $(python3 -c "print($t+0.15)") 8 0x40"; t=$(python3 -c "print($t+0.5)"); done
K="$K $t $(python3 -c "print($t+0.15)") 7 0x80"; t=$(python3 -c "print($t+5)")
[ $MODE = play -o $MODE = m4v -o $MODE = mov -o $MODE = avi ] && K="$K $t $(python3 -c "print($t+0.15)") 7 0x04"
USBT=1 VCP=1 NOARG=1 python3 mkrom.py $MV2 1500 40 >/dev/null || exit 1
rm -rf out; mkdir out
BADGE=$(python3 -c "
for l in open('x86mv.sym'):
    p=l.split()
    if p and p[0]=='s_badge': print(int(p[2].rstrip('Hh'),16))")
MEMT="${MEMT:-$([ $MODE = err8 -o $MODE = err9 -o $MODE = err11 ] && echo "16.0 $((0x7140)) 64"; [ $MODE = play -o $MODE = m4v -o $MODE = mov -o $MODE = avi ] && echo "10.0 $BADGE 8")}" BTEST="$K" SNAPT="${SNAPT:-}" TLIMIT=${TLIMIT:-24} timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
python3 checkmsxd.py $MODE
