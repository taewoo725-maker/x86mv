#!/usr/bin/env python3
# Check the overlay: video area untouched, overlay uses only colors 0/1, progress cells, and render a picture.
import sys, numpy as np
from PIL import Image
src, first = sys.argv[1], int(sys.argv[2])
pre = 'mid_'
info = dict(l.split(None, 1) for l in open('out/mid_info.txt').read().splitlines() if len(l.split(None, 1)) == 2)
last = int(info['last'])
d = open(src, 'rb').read()
fr = d[0x4000 + (first + last) * 0x4000: 0x4000 + (first + last + 1) * 0x4000]
vram = open('out/mid_vram.bin', 'rb').read()
P, C = vram[0:6144], vram[0x2000:0x2000 + 6144]
fP, fC = fr[0:6144], fr[6144:12288]
ok = True
def chk(name, cond, extra=''):
    global ok
    print('%-46s %s %s' % (name, 'OK' if cond else 'FAIL', extra)); ok &= bool(cond)
mid = slice(3 * 256, 19 * 256)
chk('video area rows 3..18 pattern unchanged', P[mid] == fP[mid])
chk('video area rows 3..18 color unchanged', C[mid] == fC[mid])
ui_rows = list(range(0, 3)) + list(range(19, 24))
used = set()
for r in ui_rows: used |= set(C[r * 256:(r + 1) * 256])
chk('overlay colors only black/white (0x10,0x01,0x11,0x00)', used <= {0x10, 0x01, 0x11, 0x00}, str(sorted(hex(x) for x in used)))
# progress row 19: pattern line 3 of cols 1..30
row19 = [P[19 * 256 + c * 8 + 3] for c in range(32)]
played = sum(1 for c in range(1, 31) if row19[c] == 0xFF)
nfr = int(sys.argv[3]) if len(sys.argv) > 3 else (int.from_bytes(d[0x18:0x1c], 'little') or 1)   # the test ROM's header says how many frames it holds
unit = max(nfr // 30, 1)
exp = min(last // unit, 29) + 1
chk('progress cells (played+knob)', played == exp, 'got %d expected %d (frame %d of %d)' % (played, exp, last, nfr))
# picture
pal = [(0, 0, 0)]
for i in range(15):
    b0, b1 = fr[12288 + 2 * i], fr[12289 + 2 * i]
    pal.append(tuple(round(v * 255 / 7) for v in ((b0 >> 4) & 7, b1 & 7, b0 & 7)))
img = np.zeros((192, 256, 3), np.uint8)
for y in range(192):
    for tx in range(32):
        o = ((y // 8) * 32 + tx) * 8 + (y % 8)
        p, c = P[o], C[o]
        for b in range(8): img[y, tx * 8 + b] = pal[(c >> 4) if (p >> (7 - b)) & 1 else (c & 15)]
Image.fromarray(img).resize((768, 576), Image.NEAREST).save('out/ui.png')
print('RESULT:', 'PASS' if ok else 'FAIL')
sys.exit(0 if ok else 1)
