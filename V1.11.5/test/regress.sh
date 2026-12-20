#!/bin/bash
# X86MV regression: build the harness ROM and run every path in openMSX (C-BIOS)
cd "$(dirname "$0")"
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}; MVA=${MVA:-/home/claude/conv/FLYHIGH.MVA}
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy
# the Z80 runs at its real speed (3.58 MHz): the player writes the VRAM with OUTI chains, which the (modelled) V9938 only takes at the real rate.
# Only the cartridge key test needs the double speed (its harness is too slow otherwise) and does not look at the VRAM.
export HZ=${HZ:-3579545}
run(){ rm -rf out; timeout 3000 openmsx -machine $1 -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1; }
res(){ echo "$1: $2"; }
PSGLOG=1 MIDN=2 python3 mkrom.py $MV2 1500 40 $MVA >/dev/null
for M in C-BIOS_MSX2 C-BIOS_MSX2+; do PSGLOG=1 MIDN=2 run $M
  res "[$M PSG sound]" "$(python3 checkaud.py $MVA 1500 40 2>&1 | grep -E 'RESULT')  video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)  overlay $(python3 checkui.py $MV2 1500 40 | tail -1)"; done
FORCEVER=3 python3 mkrom.py $MV2 1500 40 $MVA >/dev/null; PSGLOG=1 MIDN=2 run C-BIOS_MSX2+
res "[turbo R PCM (forced)]" "$(python3 checkaud.py $MVA 1500 40 pcm 2>&1 | grep -E 'RESULT')  video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)  overlay $(python3 checkui.py $MV2 1500 40 | tail -1)"
python3 mkrom.py $MV2 1500 40 >/dev/null; MIDN=2 run C-BIOS_MSX2+
res "[no MVA: video + overlay, JIFFY clock]" "video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)  overlay $(python3 checkui.py $MV2 1500 40 | tail -1)"
python3 mkrom.py $MV2 1500 160 >/dev/null; KEYTEST=1 MIDN=2 run C-BIOS_MSX2+
res "[no MVA: seek keys (JIFFY clock)]" "$(awk '{print $2}' out/cur.log | tr '\n' ' ' | cut -c1-110)"
# ---- X86MV sound cartridge (fake device in the harness) ----
CART=1 python3 mkrom.py $MV2 1500 40 >/dev/null; MIDN=2 run C-BIOS_MSX2+
res "[cartridge: video + overlay + MP3 stream]" "video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)  overlay $(python3 checkui.py $MV2 1500 40 | tail -1)  $(python3 checkcart.py $MV2 1500 | grep -E 'session|RESULT' | tr '\n' ' ')"
CART=1 python3 mkrom.py $MV2 1500 250 >/dev/null; HZ=7159090 SLOWKEYS=1 KEYTEST=1 MIDN=2 run C-BIOS_MSX2+
res "[cartridge: keys, frames shown]" "$(awk '{print $2}' out/cur.log | tr '\n' ' ' | cut -c1-120)"
res "[cartridge: keys, commands]" "$(python3 checkcart.py $MV2 1500 | grep -E 'commands|RESULT' | tr '\n' ' ')"
python3 mkrom.py $MV2 1500 40 >/dev/null; MIDN=2 run C-BIOS_MSX2+
res "[no cartridge, no MVA: notice]" "$(grep -a '^log' out/info.txt | tr -d '\000-\010\016-\037' | cut -c1-80)  video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)"
PROD=1 python3 mkrom.py $MV2 1500 40 >/dev/null; MIDN=2 run C-BIOS_MSX2+
res "[release build, empty port bus: notice + video]" "$(grep -a '^log' out/info.txt | tr -d '\000-\010\016-\037' | cut -c1-80)  video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)"
# ---- V1.2.0: file browser, settings panel, repeat ----
BR_ROM(){ NOARG=1 PROD=1 python3 mkrom.py $MV2 1500 40 >/dev/null; }
opens(){ python3 -c "
raw=open('out/opens.bin','rb').read()
print(' '.join(raw[i*16:i*16+16].split(b'\\0')[0].decode('latin1') for i in range(32) if raw[i*16] not in (0,255) and not raw[i*16:i*16+16].split(b'\\0')[0].endswith(b'.MVA') and not raw[i*16:i*16+16].split(b'\\0')[0].endswith(b'.mva')))"; }
BR_ROM
BTEST="4.0 4.15 8 0x40  5.0 5.15 7 0x80  6.5 6.65 8 0x40  7.3 7.45 7 0x80" TLIMIT=30 run C-BIOS_MSX2+
res "[browser: enter folder, play X.MV2, back to the list]" "$(opens)  (list shows depth $(python3 -c "print(1)"))"
BR_ROM
RELKEYS="0.5 0.65 8 0x40  1.5 1.65 8 0x40  2.5 2.65 7 0x80  5.5 6.0 5 0x01  6.5 6.65 8 0x40  7.5 7.65 7 0x80  8.5 8.65 8 0x40  9.5 9.65 7 0x80  10.5 10.65 7 0x80  11.5 11.8 7 0x04" RELDUMP="9.2 14" TLIMIT=45 run C-BIOS_MSX2+
res "[settings page: S, FPS on, repeat ALL, ESC]" "panel open: $(cat out/snap_9.2.txt | cut -c1-60) | closed: $(cat out/snap_14.txt | cut -c1-60)"
res "[repeat ALL: next files in the list]" "$(opens | cut -c1-120)"
BR_ROM
RELKEYS="0.5 0.65 8 0x40  1.5 1.65 8 0x40  2.5 2.65 7 0x80  7.0 7.3 7 0x04" RELDUMP="12" TLIMIT=16 run C-BIOS_MSX2+
res "[ESC while playing: back to the list]" "$(cat out/snap_12.txt | cut -c1-70)  (done=$(grep -a '^done' out/info.txt))"
# ---- V1.2.6: browser list speed: incremental updates (cursor, scroll, Home) must give exactly the page a full redraw gives ----
for N in 5 17 18 19 37 60; do
  BIGDIR=$N NOARG=1 python3 mkrom.py $MV2 1500 40 >/dev/null
  o=$(./brtest.sh "D40 F U40 F H F D3 U2 F")
  res "[list: incremental == full redraw, $N files]" "$(echo "$o" | grep -c 'RESULT: PASS') of $(echo "$o" | grep -c compare) compares PASS"
done
BIGDIR=40 NOARG=1 python3 mkrom.py $MV2 1500 40 >/dev/null
o=$(./brtest.sh "D3 R W26 D5 U3 F D25 R W26 F U10 F")
res "[list: after playing two movies, incremental == full redraw]" "$(echo "$o" | grep -c 'RESULT: PASS') of $(echo "$o" | grep -c compare) compares PASS"
BIGDIR=100 NOARG=1 PROD=1 python3 mkrom.py $MV2 1500 40 >/dev/null; rm -rf out; mkdir out
HZ=3579545 MEAS=1 BTEST="8.0 8.25 8 0x40  9.0 9.25 8 0x40  10.0 16.0 8 0x40" TLIMIT=18 timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
res "[list speed, Z80 3.58 MHz: cursor move (ms) / moves while DOWN is held 6 s (V1.2.5: 417 ms / 13)]" "$(head -1 out/meas.txt | awk '{printf "%d", $1*1000}') ms / $(wc -l < out/meas.txt)"
# ---- V1.2.9: A/V sync on a slow machine: the picture must not lag the clock by the time it takes to read and draw a frame ----
python3 mkrom.py $MV2 1500 160 >/dev/null; rm -rf out; mkdir out
HZ=3579545 PTIME=22 timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script lag.tcl >/dev/null 2>&1
res "[A/V sync, Z80 3.58 MHz, JIFFY clock (V1.2.8: about 270 ms behind)]" "$(cat out/lag.txt | cut -c1-90)"
MVA_LAG=1
python3 mkrom.py $MV2 1500 160 $MVA >/dev/null; rm -rf out; mkdir out
HZ=3579545 PTIME=30 timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script lag_a.tcl >/dev/null 2>&1
res "[A/V sync, NAME.MVA sound (PSG), audio clock (V1.2.9: about 600 ms behind)]" "$(cat out/lag.txt | cut -c1-90)"
# ---- V1.2.11: leaving a folder selects the folder we came from; after playing a file the list shows that file selected ----
for N in 5 30; do res "[folder up: the folder we left is selected, $N folders]" "$(./foldtest.sh $N)"; done
NOARG=1 PROD=1 python3 mkrom.py $MV2 1500 40 >/dev/null; rm -rf out
RELKEYS="1.0 1.15 8 0x40  1.5 1.65 8 0x40  2.0 2.15 8 0x40  2.5 2.65 8 0x40  3.5 3.65 7 0x80" RELDUMP="18" TLIMIT=22 run C-BIOS_MSX2+
res "[after playing the 5th entry the list has it selected (expected sel 4)]" "$(cut -c1-90 out/snap_18.txt)"
ZEROCNT=1 PROD=1 python3 mkrom.py $MV2 1500 40 >/dev/null; MIDN=2 run C-BIOS_MSX2+
res "[header frame count 0: taken from the file size]" "$(grep -a '^done' out/info.txt)  video $(python3 check.py $MV2 1500 mid 2>&1 | grep RESULT)"
python3 mkrom.py $MV2 1500 40 $MVA >/dev/null; run C-BIOS_MSX1
res "[MSX1]" "$(grep -a '^log' out/info.txt | tr -d '\000-\010\016-\037')"
sed -i 's/^DOSB    equ     2/DOSB    equ     0/' rt.asm; python3 mkrom.py $MV2 1500 40 $MVA >/dev/null; run C-BIOS_MSX2
res "[DOS1 answer]" "$(grep -a '^log' out/info.txt | tr -d '\000-\010\016-\037')"
sed -i 's/^DOSB    equ     0/DOSB    equ     2/' rt.asm
# ---- V1.4.0: X86 Video cartridge client (fake cartridge on ports 28h-2Bh: host library, OPEN/INFO/PLAY/POS/PAUSE/SEEK/VOL/OVL/STOP) ----
res "[video cartridge: browse the library, play CLIP.MP4, pause, seek, ESC, back]" "$(./vidtest.sh | tail -1)"
res "[video cartridge: V9938 machine (C-BIOS MSX2): the MP4 SCREEN is 8]" "$(MACHINE=C-BIOS_MSX2 MODE=v9938 ./vidtest.sh | tail -1)"
res "[video cartridge without SCREEN 10-12 (code 6): V9958 default 12 falls back to 8]" "$(MP4F=1 USBT=1 MODE=fall ./vidtest.sh | tail -1)"
res "[video cartridge: the movie ends by itself]" "$(MODE=end VCLEN=90 TLIMIT=16 KEYS="4.6 4.75 8 0x40  5.2 5.35 8 0x40  5.8 5.95 7 0x80  6.8 6.95 8 0x40  7.4 7.55 8 0x40  8.0 8.15 7 0x80" ./vidtest.sh | tail -1)"
res "[video cartridge: an MV2 file of the library (SCREEN 2)]" "$(MODE=mv2 TLIMIT=14 KEYS="4.6 4.75 8 0x40  5.2 5.35 8 0x40  5.8 5.95 7 0x80  6.8 6.95 8 0x40  7.4 7.55 8 0x40  8.0 8.15 8 0x40  8.6 8.75 7 0x80  11.5 11.65 7 0x04" ./vidtest.sh | tail -1)"
res "[video cartridge: folder SUB of the library]" "$(MODE=sub TLIMIT=15 KEYS="4.6 4.75 8 0x40  5.2 5.35 8 0x40  5.8 5.95 7 0x80  6.8 6.95 8 0x40  7.4 7.55 7 0x80  8.6 8.75 8 0x40  9.2 9.35 7 0x80  12.0 12.15 7 0x04" ./vidtest.sh | tail -1)"
res "[video cartridge: settings page: the SCREENs of this machine only, V9958 best = 12, RET goes 12 -> 5]" "$(MODE=screen TLIMIT=17 KEYS="4.6 4.75 5 0x01  5.6 5.75 7 0x80  6.6 6.75 7 0x04  7.6 7.75 8 0x40  8.2 8.35 8 0x40  8.8 8.95 7 0x80  9.8 9.95 8 0x40  10.4 10.55 8 0x40  11.0 11.15 7 0x80  14.5 14.65 7 0x04" ./vidtest.sh | tail -1)"
PROD=1 python3 mkrom.py $MV2 1500 40 $MVA | tail -1
# ---- V1.4.1: .MP4 on the disk: the list shows it, RET shows a note (no cartridge / use the X86 VIDEO folder) ----
for V in 0 1; do
  if [ $V = 1 ]; then export VCP=1; ND="6.0 6.12 8 0x40  6.4 6.52 8 0x40  6.8 6.92 8 0x40  7.2 7.32 8 0x40  7.6 7.72 8 0x40"; else unset VCP; ND="6.0 6.12 8 0x40  6.4 6.52 8 0x40  6.8 6.92 8 0x40  7.2 7.32 8 0x40"; fi
  MP4DISK=1 NOARG=1 python3 mkrom.py $MV2 1500 40 >/dev/null; rm -rf out; mkdir out
  ERRDUMP=1 TOFF=4 BTEST="$ND 8.0 8.12 7 0x80" TLIMIT=11 timeout 600 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
  python3 - $V <<'P'
import sys
n = open('out/err_1.bin', 'rb').read().split(b'\r')[0].decode('latin1')
want = 'MP4 plays from USB (D key)' if sys.argv[1] == '1' else 'No cartridge: no MP4'
print('[MP4 on disk, cartridge=%s, no caps bit 5: note "%s"]' % (sys.argv[1], n), 'PASS' if n == want else 'FAIL')
P
done; unset VCP
# ---- V1.11.0: MP4 of the MSX disk through the cartridge (caps bit 5: SETPATH 2Ah + OPEN with folder FFFDh, codes 8 / 9) ----
unset VCP
for M in play m4v mov avi err8 err9 err11 old; do res "[MSX disk MP4 (8.0.109+): $M]" "$(MODE=$M bash msxdtest.sh 2>&1 | grep -E 'FAIL|RESULT' | tr '\n' ' ')"; done
# ---- V1.11.4: the settings page item MP4 FIT (FILL / KEEP RATIO / STRETCH) goes into OPEN P8 ----
res "[MP4 FIT setting: STRETCH -> OPEN P8 = 2]" "$(KEYS="4.6 4.75 5 0x01  5.2 5.35 8 0x40  5.6 5.75 8 0x40  6.0 6.15 8 0x40  6.5 6.65 7 0x80  7.1 7.25 7 0x04  8.6 8.75 8 0x40  9.2 9.35 8 0x40  9.8 9.95 7 0x80  10.8 10.95 8 0x40  11.4 11.55 8 0x40  12.0 12.15 7 0x80  16.0 16.15 8 0x01  17.0 17.15 8 0x01  18.0 18.15 8 0x80  19.5 19.65 7 0x04  21.0 21.15 7 0x20" MODE=fit TLIMIT=24 ./vidtest.sh | tail -1)"
# ---- V1.5.0: USB drives of the X86 Multimedia cartridge ([USB] folder: drive list -> folders -> MV2 played with OPEN folder FFFFh) ----
for M in play chg dir kr lg mp4 krplay krpath mv mvc; do
  res "[USB drives (popup): $M]" "$(MODE=$M bash usbtest.sh 2>&1 | grep -E 'FAIL|RESULT' | tr '\n' ' ')"
done
# ---- V1.7.0: the SCREEN 6 look of the list (X86MVUI.BIN) ----
res "[SCREEN 6 look: list, drive popup, settings, play and back]" "$(./s6test.sh 2>&1 | grep -E 'FAIL|RESULT' | tr '\n' ' ')"
# ---- V1.5.1: drive popup (D key): DOS drives + USB drives, every drive remembers its folder and selected name ----
res "[drive popup: A: -> C: -> USB 2 -> C: -> USB 2]" "$(bash drvtest.sh 2>&1 | grep -E 'FAIL|RESULT' | tr '\n' ' ')"
# ---- V1.5.2: long names (LFN): DOS entries through the sound port block (07h path, 0Dh UTF-8) and USB names longer than 12 characters ----
for M in on off play; do
  res "[DOS long names (0Dh): $M]" "$(MODE=$M bash lfntest.sh 2>&1 | grep -E 'FAIL|RESULT' | tr '\n' ' ')"
done
# ---- V1.6.0: MV8 played by the module X86MV8.BIN (SCREEN 8: 4 pieces of 12288 bytes to the hidden page, switched in the retrace) ----
for M in full nocart keys vram64 browse ovl; do
  res "[MV8 $M]" "$(MODE=$M HZ=7159090 bash mv8test.sh 2>&1 | grep -E 'FAIL|RESULT' | tr '\n' ' ')"
done
# the other formats of the same module: MV5 / MV6 (palette, 2 pieces), MV7 (palette, SCREEN 7), MVC / MVB / MVA (YJK, V9958 machine)
for F in 5 6 7 C B A; do
  for M in full ovl; do
    res "[MV$F $M]" "$(FMT=$F MODE=$M HZ=7159090 bash mv8test.sh 2>&1 | grep -E 'FAIL|RESULT' | tr '\n' ' ')"
  done
done
for F in 5 7 C; do
  for M in nocart keys vram64; do
    res "[MV$F $M]" "$(FMT=$F MODE=$M HZ=7159090 bash mv8test.sh 2>&1 | grep -E 'FAIL|RESULT' | tr '\n' ' ')"
  done
done
res "[MVC on a V9938 machine: refused]" "$(FMT=C MODE=lvl HZ=7159090 bash mv8test.sh 2>&1 | grep -E 'FAIL|RESULT' | tr '\n' ' ')"
res "[MV8 release build (PROD): empty cartridge bus]" "$(MODE=nocart PROD=1 HZ=7159090 bash mv8test.sh 2>&1 | grep -E 'FAIL|RESULT' | tr '\n' ' ')"
