#!/usr/bin/env python3
# Check what the X86MSX core really RENDERED (x86mvcap dump) against the MV2 frames:
#   1. every displayed screen must be ONE whole movie frame (no tear, no pattern/color mix)
#   2. the displayed palette must be the palette of that same frame
# usage: capcheck.py MV2 first count capfile [skip_records]
import sys, collections
import numpy as np
mv2, first, cnt, cap = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
skip = int(sys.argv[5]) if len(sys.argv) > 5 else 0
d = open(mv2, 'rb').read()
def expect(k):
    o = 0x4000 + k * 0x4000; f = d[o:o + 0x4000]
    P = np.frombuffer(f[:6144], np.uint8).reshape(24, 32, 8); C = np.frombuffer(f[6144:12288], np.uint8).reshape(24, 32, 8)
    img = np.zeros((128, 256), np.uint8)
    for ty in range(3, 19):
        for y in range(8):
            p = P[ty, :, y]; c = C[ty, :, y]
            for x in range(8): img[(ty - 3) * 8 + y, x::8] = np.where((p >> (7 - x)) & 1, c >> 4, c & 15)
    return img
def filepal(k):
    o = 0x4000 + k * 0x4000 + 12288; p = d[o:o + 30]
    return [(0, 0, 0)] + [(((p[j * 2] >> 4) & 7), (p[j * 2 + 1] & 7), (p[j * 2] & 7)) for j in range(15)]
E = [expect(first + i) for i in range(cnt)]
rec = 128 * 256 + 128 * 48 + 4
raw = open(cap, 'rb').read(); n = len(raw) // rec
recs = []; was_on = False
for i in range(skip, n):
    r = raw[i * rec + rec - 4:(i + 1) * rec]
    on = bool(r[3] & 0x40)
    first_on = on and not was_on         # the screen in which the display was switched on is partly blank by construction
    was_on = on
    if not on or first_on: continue
    fb = np.frombuffer(raw[i * rec:i * rec + 32768], np.uint8).reshape(128, 256)
    ds = [int((fb != e).sum()) for e in E]; k = int(np.argmin(ds))
    if ds[k] > 30000: continue          # not the movie (browser page etc.)
    pal = np.frombuffer(raw[i * rec + 32768:i * rec + 32768 + 6144], np.uint8).reshape(128, 16, 3)
    recs.append((i, first + k, ds[k], pal, fb))
vote = [collections.Counter() for _ in range(8)]
for i, k, bd, pal, fb in recs:
    fp = filepal(k)
    for c in range(1, 16):
        for ch in range(3): vote[fp[c][ch]][int(pal[64][c][ch])] += 1
DAC = [0, 39, 82, 115, 155, 186, 224, 255]          # V9958 3 bit -> 8 bit (the core's table); values seen in the dump win
tab = [v.most_common(1)[0][0] if v else DAC[j] for j, v in enumerate(vote)]
torn = []; flags = []
for i, k, bd, pal, fb in recs:
    if bd: torn.append((i, k, bd))
    fp = filepal(k); used = set(np.unique(fb).tolist()) - {0}
    bad = False
    for y in range(128):
        if any(tuple(int(x) for x in pal[y][c]) != tuple(tab[v] for v in fp[c]) for c in used): bad = True; break
    flags.append(bad)
# after the movie the player restores the default palette while the last frame stays on screen: drop that trailing run
while flags and flags[-1]: flags.pop(); recs.pop()
palbad = [(recs[j][0], recs[j][1]) for j, b in enumerate(flags) if b]
chg = sum(1 for p, q in zip(recs, recs[1:]) if p[1] != q[1]); span = (recs[-1][0] - recs[0][0]) / 60.0 if recs else 1
print('screens of the movie:', len(recs), ' movie frames shown: %d in %.1f s = %.1f fps' % (chg, span, chg / span))
print('torn / mixed screens :', len(torn), torn[:10])
print('palette not of the shown frame:', len(palbad), palbad[:10])
try:
    pos = np.frombuffer(open('/tmp/pos.bin', 'rb').read(), np.uint16)
    lags = [(int(pos[q[0]]) - (q[1] - first)) for p, q in zip([None] + recs, recs) if p is None or p[1] != q[1]]
    lags = lags[3:-3]
    if lags: print('sound clock minus shown frame when the picture appears: mean %.1f frames = %.0f ms (positive = picture behind the sound), %d frames' % (sum(lags) / len(lags), 1000 * sum(lags) / len(lags) / 15.0, len(lags)))
except Exception as e:
    pass
print('RESULT:', 'PASS' if recs and not torn and not palbad else 'FAIL')
