#!/usr/bin/env python3
# MV8: the fake-cartridge log: command sequence and the MP3 byte stream against the file's frames (offset C200h of a 54272 byte frame).
import sys
src, nf = sys.argv[1], int(sys.argv[2])
d = open(src, 'rb').read()
FSZ, SND = (0x7400, 0x6200) if chr(d[0x11]) in '56' else (0xD400, 0xC200)
def piece(n):
    if n >= nf: return b''
    o = 0x4000 + n * FSZ + SND
    k = d[o]
    return d[o + 1:o + 1 + k * 32]
raw = open('out/fklog.bin', 'rb').read()
n = raw[0]; recs = [raw[1 + i * 12:13 + i * 12] for i in range(n)]
cmds = []; sums = []
for r in recs:
    if r[0] == 1: cmds.append((r[1], r[2] | r[3] << 8))
    else: sums.append((r[4] | r[5] << 8 | r[6] << 16, r[7] | r[8] << 8, r[9] | r[10] << 8))
names = {1: 'OPEN', 2: 'PLAY', 3: 'PAUSE', 4: 'STOP', 5: 'SETFPS', 6: 'VOL'}
print('commands:', ' '.join('%s(%d)' % (names.get(c, c), p) for c, p in cmds))
ok = True
opens = [p for c, p in cmds if c == 1]
if len(opens) != len(sums):
    print('FAIL: %d OPEN but %d stream summaries' % (len(opens), len(sums))); ok = False
for p, (cnt, s1, s2) in zip(opens, sums):
    tot = 0; a = b = 0; k = 0; found = None
    while True:
        pc = piece(p + k)
        if tot == cnt: found = (k, a, b); break
        if tot > cnt or (not pc and k > 400): break
        for x in pc:
            a = (a + x) & 0xFFFF; b = (b + a) & 0xFFFF
        tot += len(pc); k += 1
    if not found: print('FAIL: session from %d: %d bytes do not end on a frame boundary' % (p, cnt)); ok = False; continue
    good = found[1] == s1 and found[2] == s2
    print('session OPEN(%d): %d bytes = %d whole frames, checksum %s' % (p, cnt, found[0], 'OK' if good else 'MISMATCH'))
    ok &= good
if not any(c == 5 and p in (150, 75, 50, 38) for c, p in cmds): print('FAIL: no SETFPS'); ok = False
print('RESULT: PASS' if ok else 'RESULT: FAIL')
