#!/usr/bin/env python3
# tear test: every snapshot of the displayed table set (rows 3..18) must equal ONE whole movie frame
import sys, glob
src, first, n = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
d = open(src, 'rb').read()
vr = slice(3 * 256, 19 * 256)
frames = []
for k in range(n):
    fr = d[0x4000 + (first + k) * 0x4000: 0x4000 + (first + k + 1) * 0x4000]
    frames.append((fr[0:6144][vr], fr[6144:12288][vr]))
snaps = sorted(glob.glob('out/snap*.bin'), key=lambda p: int(p[8:-4]))
whole = mixed = 0
v0 = open(snaps[0], 'rb').read()
for p in snaps:
    v = open(p, 'rb').read()
    if sum(1 for b in v[0x2000:0x2000 + 6144] if b) < 3000:
        continue   # before the first frame
    P, C = v[0:6144][vr], v[0x2000:0x2000 + 6144][vr]
    hit = [k for k, (fp, fc) in enumerate(frames) if fp == P and fc == C]
    if hit: whole += 1
    else:
        mixed += 1
        best = min(sum(1 for x, y in zip(P, fp) if x != y) for fp, fc in frames)
        print('  %s: NOT a whole frame (closest frame differs in %d pattern bytes)' % (p, best))
print('snapshots: %d whole frame, %d mixed (torn)' % (whole, mixed))
print('RESULT:', 'PASS' if mixed == 0 and whole > 0 else 'FAIL')
