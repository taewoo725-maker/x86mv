#!/bin/bash
# browser: go into a folder and back up -> the folder we came from is selected (and in view).  usage: foldtest.sh FOLDERS   (SUB is the last folder)
cd "$(dirname "$0")"
export TOFF=${TOFF:-4}; export SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy
N=${1:-30}; MV2=${MV2:-/home/claude/flyhigh/FLYHIGH.mv2}
BIGFOLD=$N NOARG=1 PROD=1 python3 mkrom.py $MV2 1500 40 >/dev/null
python3 - $N <<'PY'
import sys
n = int(sys.argv[1]) - 1
ks = []; t = 1.0
for i in range(n): ks += ['%.2f' % t, '%.2f' % (t + 0.12), '8', '0x40']; t += 0.35
t += 0.5; ks += ['%.2f' % t, '%.2f' % (t + 0.15), '7', '0x80']; t += 1.5      # RET: into SUB
ks += ['%.2f' % t, '%.2f' % (t + 0.15), '7', '0x20']; t += 2                   # BS: back up
open('/tmp/ft_keys.txt', 'w').write(' '.join(ks)); open('/tmp/ft_t.txt', 'w').write('%.1f' % t)
PY
T=$(cat /tmp/ft_t.txt); rm -rf out
RELKEYS="$(cat /tmp/ft_keys.txt)" RELDUMP="$T" TLIMIT=$(python3 -c "print(int($T)+4)") HZ=3579545 timeout 900 openmsx -machine C-BIOS_MSX2+ -cart harness.rom -romtype ASCII16 -script test.tcl >/dev/null 2>&1
S=$(cat out/snap_$T.txt); sel=$(echo "$S" | grep -o 'sel [0-9]*' | cut -d' ' -f2); top=$(echo "$S" | grep -o 'top [0-9]*' | cut -d' ' -f2); dep=$(echo "$S" | grep -o 'depth [0-9]*' | cut -d' ' -f2)
echo "selected entry $sel (expected $((N-1))), top $top, depth $dep: $([ "$sel" = "$((N-1))" ] && [ "$dep" = 0 ] && [ $((sel-top)) -ge 0 ] && [ $((sel-top)) -lt 18 ] && echo PASS || echo FAIL)"
