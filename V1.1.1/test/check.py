#!/usr/bin/env python3
# Compare what the player left in VRAM / palette with the frame it claims to have shown last.
import sys, re
src, first = sys.argv[1], int(sys.argv[2])
d = open(src, 'rb').read()
pre = 'mid_' if len(sys.argv) > 3 else ''
info = dict(l.split(None, 1) for l in open('out/'+pre+'info.txt').read().splitlines() if len(l.split(None, 1)) == 2)
last = int(info['last'])
fr = d[0x4000 + (first + last) * 0x4000: 0x4000 + (first + last + 1) * 0x4000]
vram = open('out/'+pre+'vram.bin', 'rb').read()
pal = open('out/'+pre+'pal.bin', 'rb').read()
ok = True
def cmp(name, a, b):
    global ok
    bad = sum(1 for x, y in zip(a, b) if x != y)
    print('%-14s %s (%d/%d bytes differ)' % (name, 'OK' if bad == 0 else 'DIFF', bad, len(a)))
    ok &= bad == 0
# the overlay owns tile rows 0-2 and 19-23; the video rows 3..18 must be untouched
vr = slice(3 * 256, 19 * 256)
cmp('pattern rows 3..18', vram[0:6144][vr], fr[0:6144][vr])
cmp('color rows 3..18', vram[0x2000:0x2000 + 6144][vr], fr[6144:12288][vr])
cmp('name table', vram[0x1800:0x1B00], bytes(list(range(256)) * 3))
cmp('palette 1..15', pal[2:32], fr[12288:12318])
cmp('palette 0', pal[0:2], b'\x00\x00')
print('shown frames:', info['shown'], ' last frame index:', last, ' fpos:', info.get('fpos','-'))
print('RESULT:', 'PASS' if ok else 'FAIL')
sys.exit(0 if ok else 1)
