#!/bin/bash
# Run the real X86MV.COM (in the fake-DOS harness ROM) on the X86MSX core with the real "X86MV Sound" cartridge.
# usage: integ_x86msx.sh /path/to/msxemu8   (X86MSX 8.0.55 or later source tree)   [MV2]
SRC=${1:?path to msxemu8}; MV2=${2:-/home/claude/flyhigh/FLYHIGH.mv2}
cd "$(dirname "$0")"
FORCEVER=1 CART=1 PROD=1 python3 mkrom.py $MV2 1500 60 >/dev/null
DONE=$(awk '$1=="r_done"{print $3}' rt.sym | tr -d 'H')
cp harness.rom /tmp/x86mv_harness.rom
cp x86mvinteg.c $SRC/tests/
cd $SRC
gcc -O1 -w -o build/x86mvinteg src/z80.c src/vdp.c src/psg.c src/msx.c src/cart.c src/scc.c src/flash.c src/msxstate.c src/vsrc.c src/persist.c src/media.c src/status.c src/spcat.c src/mididev.c src/fdc.c src/fdc765.c src/ide.c src/wd33c93.c src/mb89352.c src/ym64.c src/opl4.c src/v9990.c src/gmsynth.c src/sc55_all.c src/profile.c src/devcat.c host/msx_host.c src/opll.c src/y8950.c src/y8950a.c src/netcard.c src/mvsnd.c tests/x86mvinteg.c -lm
./build/x86mvinteg /tmp/x86mv_harness.rom $DONE | grep -E "^t= *[0-9]*[05]\.0s|^end"
