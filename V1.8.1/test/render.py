#!/usr/bin/env python3
# render the SCREEN 2 VRAM dump (out/vram.bin or mid_vram.bin) to a PNG (x3)
import sys
from PIL import Image
src = sys.argv[1] if len(sys.argv) > 1 else 'out/vram.bin'
dst = sys.argv[2] if len(sys.argv) > 2 else 'out/screen2.png'
v = open(src, 'rb').read()
import os
palpath = sys.argv[3] if len(sys.argv) > 3 else src.replace('vram', 'pal')
pal = open(palpath, 'rb').read()
def col(i):
    if i == 0: return (0, 0, 0)
    r = (pal[(i-1)*2 if len(pal) >= 30 else 0] >> 4) if len(pal) >= 30 else 7
    return None
img = Image.new('RGB', (256, 192))
px = img.load()
# palette dump from openMSX "VDP palette" = 32 bytes for colors 0..15 : (R<<4|B, G)
def rgb(i):
    r = (pal[i*2] >> 4) & 7; b = pal[i*2] & 7; g = pal[i*2+1] & 7
    return (r*255//7, g*255//7, b*255//7)
for ty in range(24):
    for tx in range(32):
        name = ty*32 + tx
        pat = v[(name)*8:(name)*8+8]
        colr = v[0x2000+name*8:0x2000+name*8+8]
        for y in range(8):
            for x in range(8):
                bit = (pat[y] >> (7-x)) & 1
                c = colr[y] >> 4 if bit else colr[y] & 15
                px[tx*8+x, ty*8+y] = rgb(c)
img = img.resize((768, 576), Image.NEAREST)
img.save(dst)
print('wrote', dst)
