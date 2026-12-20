#!/usr/bin/env python3
# check the VRAM dump of an MV8 play: the page on screen holds the last frame shown (cur) exactly
import sys, struct
mv8, nf, mode = sys.argv[1], int(sys.argv[2]), sys.argv[3]
d = open(mv8, 'rb').read()
try:
    vr = open('out/vram8.bin', 'rb').read()
    info = dict(l.split(None, 1) for l in open('out/info8.txt').read().splitlines())
except Exception as e:
    print('RESULT: FAIL no dump', e); sys.exit(1)
cur = int(info['cur'].strip())
r2 = int(info['R#2'].strip())
page = 1 if (r2 & 0x20) else 0
r0, r1 = int(info['R#0'].strip()), int(info['R#1'].strip())
ok = True
msgs = []
if r0 & 0x0E != 0x0E: ok = False; msgs.append('R#0=%02X not graphic 7' % r0)
if not (r1 & 0x40): ok = False; msgs.append('display off R#1=%02X' % r1)
if cur >= nf: msgs.append('cur %d >= frames %d' % (cur, nf))
f0 = 0x4000 + cur * 0xD400
pic = d[f0:f0 + 49152]
got = vr[page * 0x10000: page * 0x10000 + 49152]
bad = sum(1 for a, b in zip(pic, got) if a != b)
if bad: ok = False; msgs.append('%d bytes differ (frame %d, page %d)' % (bad, cur, page))
print('cur %d page %d R#0=%02X R#1=%02X R#2=%02X differ %d  %s' % (cur, page, r0, r1, r2, bad, ' '.join(msgs)))
print('RESULT:', 'PASS' if ok else 'FAIL')
