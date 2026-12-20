import math, os, sys
def luma(x, y, k, w, h):
    # test picture: horizontal gradient + moving disc + dark bottom band
    v = int(255 * x / (w - 1)) // 2 + 30
    cx = (60 + k * 40) % w; cy = h // 2 + 10
    if (x - cx) ** 2 + ((y - cy) * 2) ** 2 < (h // 3) ** 2: v = 250
    if y > h - 24: v = 40
    if y < 20 and (x // 16) % 2 == 0: v = 220
    return max(0, min(255, v))
def cidx(x, y, k, w, h):
    # coloured test scene: sky 3, hills 4/5, sun 8, ground 13, dark band 2, stripes 6/7
    c = 3
    if y > h * 0.55: c = 4 if (x // 24) % 2 == 0 else 5
    if y > h * 0.8: c = 13
    cx = (60 + k * 40) % w; cy = h // 2 - 20
    if (x - cx) ** 2 + (y - cy) ** 2 < 400: c = 8
    if y < 12 and (x // 16) % 2 == 0: c = 6 if (x // 32) % 2 == 0 else 7
    if y > h - 14: c = 2
    return c
def hdr(frames):
    h = bytearray(16384); h[0:8] = b'MMCSD_MV'; h[0x18] = frames & 255; h[0x19] = frames >> 8; return h
COLS = [(0,0,0),(7,7,7),(1,2,6),(2,4,7),(1,5,1),(3,7,2),(6,1,1),(7,4,1),(7,7,1),(6,5,3),(4,2,6),(2,2,2),(5,5,5),(3,2,1),(0,3,3),(7,3,5)]
def gray_pal():
    p = bytearray(32)
    for i, (r, g, b) in enumerate(COLS):
        p[2 * i] = (r << 4) | b; p[2 * i + 1] = g
    return p
N = 20
def mv5(path):
    out = hdr(N)
    for k in range(N):
        f = bytearray(29696)
        for y in range(192):
            for x in range(256):
                i = cidx(x, y, k, 256, 192)
                o = y * 128 + x // 2
                f[o] |= (i << 4) if x % 2 == 0 else i
        f[24576:24608] = gray_pal(); out += f
    open(path, 'wb').write(out)
def mv6(path):
    out = hdr(N)
    for k in range(N):
        f = bytearray(29696)
        for y in range(192):
            for x in range(512):
                i = luma(x // 2, y, k, 256, 192) >> 6
                o = y * 128 + x // 4
                f[o] |= i << (6 - 2 * (x % 4))
        pal = bytearray(32)
        for i, c in enumerate((0, 2, 5, 7)): pal[2 * i] = (c << 4) | c; pal[2 * i + 1] = c
        f[24576:24608] = pal; out += f
    open(path, 'wb').write(out)
def mv7(path):
    out = hdr(N)
    for k in range(N):
        f = bytearray(54272)
        for y in range(192):
            for x in range(512):
                i = cidx(x // 2, y, k, 256, 192)
                o = y * 256 + x // 2
                f[o] |= (i << 4) if x % 2 == 0 else i
        f[49152:49184] = gray_pal(); out += f
    open(path, 'wb').write(out)
def mv8(path):
    out = hdr(N)
    for k in range(N):
        f = bytearray(54272)
        for y in range(192):
            for x in range(256):
                l = luma(x, y, k, 256, 192)
                f[y * 256 + x] = ((l >> 5) << 5) | ((l >> 5) << 2) | (l >> 6)
        out += f
    open(path, 'wb').write(out)
def mvy(path, shift):
    out = hdr(N)
    for k in range(N):
        f = bytearray(54272)
        for y in range(192):
            for x in range(256):
                l = luma(x, y, k, 256, 192)
                f[y * 256 + x] = ((l >> shift) << shift)
        out += f
    open(path, 'wb').write(out)
def mv2(path):
    out = hdr(N)
    for k in range(N):
        f = bytearray(16384)
        for y in range(192):
            for x in range(256):
                if luma(x, y, k, 256, 192) > 110:
                    r = y // 8; c = x // 8
                    f[r * 256 + c * 8 + (y % 8)] |= 0x80 >> (x % 8)
        for r in range(24):
            for c in range(32):
                for l in range(8): f[0x1800 + r * 256 + c * 8 + l] = 0xF1
        out += f
    open(path, 'wb').write(out)
d = sys.argv[1]
mv5(os.path.join(d, 'C1.MV5')); mv5(os.path.join(d, 'C2.MV5')); mv6(os.path.join(d, 'D1.MV6')); mv7(os.path.join(d, 'E1.MV7')); mv8(os.path.join(d, 'F1.MV8'))
mvy(os.path.join(d, 'G1.MVA'), 4); mvy(os.path.join(d, 'H1.MVC'), 3)
for n in ('FLYHIGH', 'GHOSTSTR', 'CREEP', 'YOUYOUNG', 'MOVIE08', 'MOVIE09', 'MOVIE10'): mv2(os.path.join(d, n + '.MV2'))