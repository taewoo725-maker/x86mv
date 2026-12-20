#!/bin/bash
# Video check on the REAL X86MSX core (V9958 VDP, 128 KiB VRAM): every screen the core renders while the movie plays must be one whole
# MV2 frame with its own palette.  usage: integ_video.sh /path/to/msxemu8  MV2   [R800]
SRC=${1:?path to msxemu8}; MV2=${2:?MV2 file}; FIRST=${FIRST:-20}; CNT=${CNT:-110}
cd "$(dirname "$0")"
FORCEVER=1 CART=1 PROD=1 python3 mkrom.py $MV2 $FIRST $CNT >/dev/null
DONE=$(awk '$1=="r_done"{print $3}' rt.sym | tr -d 'H')
cp harness.rom /tmp/x86mv_cap.rom
cp x86mvcap.c $SRC/tests/
rm -rf $SRC/machines/C-BIOS-V9958; cp -r $SRC/machines/C-BIOS $SRC/machines/C-BIOS-V9958
sed -i 's/version=TMS99x8A/version=V9958/; s/vram size=16kB/vram size=128kB/' $SRC/machines/C-BIOS-V9958/config.ini
cd $SRC
gcc -O1 -w -o build/x86mvcap src/z80.c src/vdp.c src/psg.c src/msx.c src/cart.c src/scc.c src/flash.c src/msxstate.c src/vsrc.c src/persist.c src/media.c src/status.c src/spcat.c src/mididev.c src/fdc.c src/fdc765.c src/ide.c src/wd33c93.c src/mb89352.c src/ym64.c src/opl4.c src/v9990.c src/gmsynth.c src/sc55_all.c src/profile.c src/devcat.c host/msx_host.c src/opll.c src/y8950.c src/y8950a.c src/netcard.c src/mvsnd.c tests/x86mvcap.c -lm
if [ -n "$3" ]; then export R800=1; fi
PROF=machines/C-BIOS-V9958 ./build/x86mvcap /tmp/x86mv_cap.rom $DONE /tmp/x86mv_cap.bin | tail -1
python3 "$OLDPWD/capcheck.py" $MV2 $FIRST $CNT /tmp/x86mv_cap.bin 180
