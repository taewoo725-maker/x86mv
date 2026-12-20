#!/usr/bin/env python3
# Check the fake-cartridge log: command sequence and the MP3 byte stream against the file's frames.
import sys, struct
src = sys.argv[1]; first = int(sys.argv[2])
d = open(src,'rb').read()
NF = (len(d) - 0x4000) // 0x4000
def piece(n):
    if n >= NF: return b''
    o = 0x4000 + n*0x4000 + 0x3200
    k = d[o]
    return d[o+1:o+1+k*32]
raw = open('out/fklog.bin','rb').read()
n = raw[0]; recs = [raw[1+i*12:13+i*12] for i in range(n)]
cmds = []; sums = []
for r in recs:
    if r[0] == 1: cmds.append((r[1], r[2] | r[3] << 8))
    else: sums.append((r[4] | r[5] << 8 | r[6] << 16, r[7] | r[8] << 8, r[9] | r[10] << 8))
names = {1:'OPEN',2:'PLAY',3:'PAUSE',4:'STOP',5:'SETFPS',6:'VOL'}
print('commands:', ' '.join('%s(%d)' % (names.get(c,c), p) for c,p in cmds))
ok = True
# stream sessions: each OPEN starts at its param; match count to a number of whole frames
opens = [p for c,p in cmds if c == 1]
if len(opens) != len(sums):
    print('FAIL: %d OPEN but %d stream summaries' % (len(opens), len(sums))); ok = False
for p, (cnt, s1, s2) in zip(opens, sums):
    tot = 0; a = b = 0; k = 0; found = None
    while True:
        pc = piece(first + p + k) if first + p + k < NF else b''
        if tot == cnt:
            found = (k, a, b); break
        if tot > cnt or not pc and tot < cnt and k > 400: break
        for x in pc:
            a = (a + x) & 0xFFFF; b = (b + a) & 0xFFFF
        tot += len(pc); k += 1
    if not found: print('FAIL: session from %d: %d bytes do not end on a frame boundary' % (p, cnt)); ok = False; continue
    good = found[1] == s1 and found[2] == s2
    print('session OPEN(%d): %d bytes = %d whole frames, checksum %s' % (p, cnt, found[0], 'OK' if good else 'MISMATCH'))
    ok &= good
print('RESULT: PASS' if ok else 'RESULT: FAIL')
