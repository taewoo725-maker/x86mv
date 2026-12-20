#!/bin/bash
# X86MV regression: build the harness ROM and run every path in openMSX (C-BIOS)
cd "$(dirname "$0")"
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}; MVA=${MVA:-/home/claude/conv/FLYHIGH.MVA}
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy
run(){ rm -rf out; timeout 3000 openmsx -machine $1 -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1; }
res(){ echo "$1: $2"; }
PSGLOG=1 MIDN=4 python3 mkrom.py $MV2 1500 40 $MVA >/dev/null
for M in C-BIOS_MSX2 C-BIOS_MSX2+; do PSGLOG=1 MIDN=4 run $M
  res "[$M PSG sound]" "$(python3 checkaud.py $MVA 1500 40 2>&1 | grep -E 'RESULT')  video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)  overlay $(python3 checkui.py $MV2 1500 | tail -1)"; done
FORCEVER=3 python3 mkrom.py $MV2 1500 40 $MVA >/dev/null; PSGLOG=1 MIDN=3 run C-BIOS_MSX2+
res "[turbo R PCM (forced)]" "$(python3 checkaud.py $MVA 1500 40 pcm 2>&1 | grep -E 'RESULT')  video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)  overlay $(python3 checkui.py $MV2 1500 | tail -1)"
python3 mkrom.py $MV2 1500 40 >/dev/null; MIDN=4 run C-BIOS_MSX2+
res "[no MVA: video + overlay, JIFFY clock]" "video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)  overlay $(python3 checkui.py $MV2 1500 | tail -1)"
python3 mkrom.py $MV2 1500 160 >/dev/null; KOFF=0.75 KEYTEST=1 MIDN=3 run C-BIOS_MSX2+
res "[no MVA: seek keys (JIFFY clock)]" "$(awk '{print $2}' out/cur.log | tr '\n' ' ' | cut -c1-110)"
# ---- X86MV sound cartridge (fake device in the harness) ----
CART=1 python3 mkrom.py $MV2 1500 40 >/dev/null; MIDN=4 run C-BIOS_MSX2+
res "[cartridge: video + overlay + MP3 stream]" "video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)  overlay $(python3 checkui.py $MV2 1500 | tail -1)  $(python3 checkcart.py $MV2 1500 | grep -E 'session|RESULT' | tr '\n' ' ')"
CART=1 python3 mkrom.py $MV2 1500 250 >/dev/null; SLOWKEYS=1 KEYTEST=1 MIDN=3 run C-BIOS_MSX2+
res "[cartridge: keys, frames shown]" "$(awk '{print $2}' out/cur.log | tr '\n' ' ' | cut -c1-120)"
res "[cartridge: keys, commands]" "$(python3 checkcart.py $MV2 1500 | grep -E 'commands|RESULT' | tr '\n' ' ')"
python3 mkrom.py $MV2 1500 40 >/dev/null; MIDN=4 run C-BIOS_MSX2+
res "[no cartridge, no MVA: notice]" "$(grep -a '^log' out/info.txt | tr -d '\000-\010\016-\037' | cut -c1-80)  video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)"
PROD=1 python3 mkrom.py $MV2 1500 40 >/dev/null; MIDN=4 run C-BIOS_MSX2+
res "[release build, empty port bus: notice + video]" "$(grep -a '^log' out/info.txt | tr -d '\000-\010\016-\037' | cut -c1-80)  video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)"
python3 mkrom.py $MV2 1500 40 $MVA >/dev/null; run C-BIOS_MSX1
res "[MSX1]" "$(grep -a '^log' out/info.txt | tr -d '\000-\010\016-\037')"
sed -i 's/^DOSB    equ     2/DOSB    equ     0/' rt.asm; python3 mkrom.py $MV2 1500 40 $MVA >/dev/null; run C-BIOS_MSX2
res "[DOS1 answer]" "$(grep -a '^log' out/info.txt | tr -d '\000-\010\016-\037')"
sed -i 's/^DOSB    equ     0/DOSB    equ     2/' rt.asm
PROD=1 python3 mkrom.py $MV2 1500 40 $MVA | tail -1
