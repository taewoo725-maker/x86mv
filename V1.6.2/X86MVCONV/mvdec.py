#!/usr/bin/env python3
# X86MVCONV test decoder: MV5 / MV6 / MV7 / MV8 / MVA / MVB / MVC frame -> PNG (what the VDP shows).   python3 mvdec.py file.MV8 FRAME out.png
import sys
from PIL import Image
f, fr, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
d = open(f, 'rb').read()
fmt = chr(d[0x11])
sz = {'5': 0x7400, '6': 0x7400, '7': 0xD400, '8': 0xD400, 'A': 0xD400, 'B': 0xD400, 'C': 0xD400}[fmt]
fb = d[16384 + fr * sz: 16384 + (fr + 1) * sz]
WW = 512 if fmt in '67' else 256
im = Image.new('RGB', (WW, 192))
px = im.load()
if fmt in '567':
    po = 0x6000 if fmt in '56' else 0xC000
    pal = []
    for i in range(16):
        rb, g = fb[po + i * 2], fb[po + i * 2 + 1]
        pal.append(((rb >> 4) * 255 // 7, (g & 7) * 255 // 7, (rb & 7) * 255 // 7))
    for y in range(192):
        for x in range(WW):
            if fmt == '6':
                b = fb[y * 128 + (x >> 2)]; c = (b >> (6 - 2 * (x & 3))) & 3
            elif fmt == '7':
                b = fb[y * 256 + (x >> 1)]; c = (b >> 4) if x % 2 == 0 else (b & 15)
            else:
                b = fb[y * 128 + (x >> 1)]; c = (b >> 4) if x % 2 == 0 else (b & 15)
            px[x, y] = pal[c]
elif fmt == '8':
    BL = (0, 2, 4, 7)
    for y in range(192):
        for x in range(256):
            b = fb[y * 256 + x]
            px[x, y] = (((b >> 2) & 7) * 255 // 7, (b >> 5) * 255 // 7, BL[b & 3] * 255 // 7)
else:
    def s6(v): return v - 64 if v & 32 else v
    for y in range(192):
        for g in range(0, 256, 4):
            row = fb[y * 256 + g: y * 256 + g + 4]
            K = s6((row[0] & 7) | ((row[1] & 7) << 3)); J = s6((row[2] & 7) | ((row[3] & 7) << 3))
            for i in range(4):
                Y = (row[i] >> 3) if fmt == 'C' else ((row[i] >> 4) << 1)
                r = max(0, min(31, Y + J)); gg = max(0, min(31, Y + K)); b = max(0, min(31, (5 * Y - 2 * J - K) // 4))
                px[g + i, y] = (r * 255 // 31, gg * 255 // 31, b * 255 // 31)
im.save(out)
print(fmt, 'frame', fr, '->', out)
