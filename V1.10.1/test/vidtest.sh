#!/bin/bash
# X86 Video cartridge client: browse the library, play CLIP.MP4 with the fake cartridge, pause, seek, ESC, back out
cd "$(dirname "$0")"
export TOFF=${TOFF:-4}
export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy HZ=${HZ:-3579545}
MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}
VCP=1 NOARG=1 VCLEN=${VCLEN:-300} python3 mkrom.py $MV2 1500 40 >/dev/null || exit 1
rm -rf out; mkdir out
# DOWN DOWN RET (into X86 VIDEO)  DOWN DOWN RET (play CLIP.MP4)  SPACE  SPACE  RIGHT  ESC (back to the list)  BS (back to the root)
KEYS=${KEYS:-"4.6 4.75 8 0x40  5.2 5.35 8 0x40  5.8 5.95 7 0x80  6.8 6.95 8 0x40  7.4 7.55 8 0x40  8.0 8.15 7 0x80  12.0 12.15 8 0x01  13.0 13.15 8 0x01  14.0 14.15 8 0x80  15.5 15.65 7 0x04  17.0 17.15 7 0x20"}
BTEST="$KEYS" TLIMIT=${TLIMIT:-20} timeout 900 openmsx -machine ${MACHINE:-C-BIOS_MSX2+} -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
python3 checkvid.py ${MODE:-full}
