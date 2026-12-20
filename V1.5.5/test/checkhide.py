#!/usr/bin/env python3
import sys
from PIL import Image
import numpy as np
src, first = sys.argv[1], int(sys.argv[2])
d = open(src, 'rb').read()
ok = True
def chk(name, cond, extra=''):
    global ok; print('%-52s %s %s' % (name, 'OK' if cond else 'FAIL', extra)); ok &= bool(cond)
# 1) hidden overlay: a late frame must be byte-identical to the file frame everywhere
info = dict(l.split(None, 1) for l in open('out/mid_info.txt').read().splitlines() if len(l.split(None, 1)) == 2)
last = int(info['last']); fr = d[0x4000+(first+last)*0x4000: 0x4000+(first+last+1)*0x4000]
v = open('out/mid_vram.bin', 'rb').read()
chk('frame %d (no key for >45 frames): overlay hidden, whole frame identical' % last, v[0:6144] == fr[0:6144] and v[0x2000:0x2000+6144] == fr[6144:12288])
# 2) paused: overlay present and the play icon is shown (inverse)
pi = open('out/pause_info.txt').read().split()
pv = open('out/pause_vram.bin', 'rb').read()
cur = int(pi[1]); pf = d[0x4000+(first+cur)*0x4000: 0x4000+(first+cur+1)*0x4000]
chk('paused flag set while paused', pi[3] == '1')
Pp, Pc = pv[0:6144], pv[0x2000:0x2000+6144]
chk('paused: video rows untouched', Pp[3*256:19*256] == pf[3*256:19*256])
chk('paused: overlay present (rows 0-2 differ from raw frame)', Pp[0:768] != pf[0:768])
inc = open('uidata.inc').read()
def icon(name):
    lines = inc.split(name + ':')[1].split('\n')[1:5]
    return [bytes(int(x) for x in l.strip()[5:].split(',')) for l in lines]
play, pause = icon('ic_play'), icon('ic_pause')
cell = lambda r, c: Pp[r*256+c*8: r*256+c*8+8]
chk('paused: play icon at (row 21, col 3), color 0x01', cell(21, 3) == play[0] and pv[0x2000+21*256+3*8] == 0x01)
chk('paused: not the pause icon', cell(21, 3) != pause[0])
print('RESULT:', 'PASS' if ok else 'FAIL'); sys.exit(0 if ok else 1)
