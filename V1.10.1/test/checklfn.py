#!/usr/bin/env python3
# Check the TEXT commands of the fake cartridge (out/fkvlog.bin) and the list screen for the DOS long-name test
import sys
mode = sys.argv[1] if len(sys.argv) > 1 else 'on'
raw = open('out/fkvlog.bin', 'rb').read()
n = raw[0]
recs = [raw[1 + i * 12: 13 + i * 12] for i in range(min(n, 72))]
txt = [r for r in recs if r[0] == 3 and r[1] == 0x30]
print('TEXT commands:', len(txt), [list(r[2:8]) for r in txt])
ok = True
def chk(name, cond):
    global ok
    print('%-66s %s' % (name, 'OK' if cond else 'FAIL'))
    ok &= bool(cond)
if mode == 'on':
    lens = sorted(r[6] for r in txt)
    chk('only Korean parts are asked for: every TEXT is 3, 6 or 12 bytes, 3 and 6 both seen', bool(txt) and all(l in (3, 6, 12) for l in lens) and 3 in lens and 6 in lens)
    chk('UTF-8 code 0, height 9 in every TEXT', all(list(r[2:4]) == [0, 9] for r in txt))
    chk('first TEXT of ZED starts with ED 95 9C', any(list(r[7:10]) == [237, 149, 156] for r in txt))
    chk('the ASCII long name (FLYHIGH) needs no TEXT', not [r for r in txt if r[7] == ord('A') and r[6] > 6])
elif mode == 'play':
    import glob
    far = False
    for fn in sorted(glob.glob('out/vd_*.bin')):                  # the snapshots while the movie plays (the timing moves a little with the harness)
        top = open(fn, 'rb').read()[0:768]
        far = far or any(any(top[r * 256 + 8 * 14: r * 256 + 8 * 24]) for r in range(3))   # cells 14..23: x 112..191: only a title longer than 12 characters gets there
    chk('play screen: the long name of FLYHIGH.MV2 is the title (pixels beyond the 12th character)', far)
    chk('no TEXT for the ASCII long title (every TEXT starts with a non-ASCII byte)', all(r[7] >= 0x80 for r in txt))
else:
    chk('without 0Dh no ASCII name goes to TEXT (V1.10.1: the SCREEN 6 list still draws non-ASCII 8.3 bytes of the fake directory with TEXT)', all(r[7] >= 0x80 for r in txt))
print('RESULT: PASS' if ok else 'RESULT: FAIL')
