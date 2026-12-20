#!/usr/bin/env python3
# build a key schedule for the browser comparison test: prints "BTEST" and "VDUMP" strings
# usage: brseq.py  "D30 U30 F D29 H F"   (D = DOWN, U = UP, H = HOME, F = full redraw: the dumps before and after it are compared)
import sys
t = 6.0; ks = []; dumps = []
KEY = {'D': ('8', '0x40'), 'U': ('8', '0x20'), 'H': ('8', '0x02'), 'F': ('3', '0x08'), 'R': ('7', '0x80')}   # R = RET, Wn = wait n seconds
for tok in sys.argv[1].split():
    k, n = tok[0], int(tok[1:] or 1)
    if k == 'W': t += n; continue
    for _ in range(n):
        if k == 'F': dumps.append(t - 0.1)
        ks += ['%.2f' % t, '%.2f' % (t + 0.12), KEY[k][0], KEY[k][1]]
        if k == 'F': dumps.append(t + 1.0)
        t += 0.35 if k != 'F' else 1.3
print(' '.join(ks)); print(' '.join('%.2f' % d for d in dumps)); print('%.1f' % (t + 3))
