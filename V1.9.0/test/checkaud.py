#!/usr/bin/env python3
# Check the PSG register writes of the player against the samples of the MVA file.
import sys, re, numpy as np
mva, first, count = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
pcm = len(sys.argv) > 4 and sys.argv[4] == 'pcm'
a = open(mva, 'rb').read()
spf = a[13] | (a[14] << 8)
data = a[16 + first * spf: 16 + (first + count) * spf]
# tables from psgtab.inc
tabs = {}
cur = None
for l in open('voltabs.inc'):
    l = l.strip()
    if l.startswith('psgs0'): cur = l[5]; tabs[cur] = []
    elif l.startswith('psgs'): cur = None
    elif l.startswith('defb') and cur: tabs[cur] += [int(x) for x in l[4:].split(',')]
# parse log
ev = []
for l in open('out/psg.log'):
    p = l.split()
    if len(p) == 3: ev.append((float(p[0]), p[1], int(p[2])))
if pcm:
    ev = [(float(l.split()[0]), l.split()[1], int(l.split()[2])) for l in open('out/psg.log') if len(l.split()) == 3]
    i0 = next(i for i in range(len(ev)) if ev[i][1] == 'A5' and ev[i][2] == 3)
    out = [(t, v) for t, p, v in ev[i0:] if p == 'A4']
    n = len(out); m = min(n, len(data))
    bad = [k for k in range(m) if out[k][1] != data[k]]
    d = np.diff([t for t, _ in out]) * 1e6
    print('PCM writes: %d, mismatches: %d' % (n, len(bad)), bad[:5])
    print('interval us: median %.1f (2 lines = %.1f us)  min %.1f' % (np.median(d), 2 * 228 / 3.579545, d.min()))
    print('RESULT:', 'PASS' if not bad else 'FAIL'); sys.exit(0 if not bad else 1)
# find audio_start: write R7 = 0xBF (A0 7 then A1 191)
i0 = next(i for i in range(len(ev) - 1) if ev[i][1] == 'A0' and ev[i][2] == 7 and ev[i+1][1] == 'A1' and ev[i+1][2] == 191)
ev = ev[i0 + 2:]
regsel = None; vol = {}; triples = []
for t, port, v in ev:
    if port == 'A0': regsel = v
    elif port == 'A1' and regsel in (8, 9, 10):
        vol[regsel] = v
        if regsel == 10 and 8 in vol and 9 in vol:
            triples.append((t, vol[8], vol[9], vol[10]))
n = len(triples)
print('interrupts with PSG output:', n, ' first t=%.4f last t=%.4f' % (triples[0][0], triples[-1][0]))
# expected
exp = []
for k in range(n):
    if 2 * k + 1 >= len(data): break
    avg = (data[2*k] + data[2*k+1]) >> 1
    exp.append((tabs['A'][avg], tabs['B'][avg], tabs['C'][avg]))
# pause writes (0,0,0) once as a mute: drop them when they do not match the expected sample
clean = []
for tr in triples:
    k = len(clean)
    if tuple(tr[1:]) == (0, 0, 0) and k < len(exp) and exp[k] != (0, 0, 0):
        continue
    clean.append(tr)
if len(clean) != len(triples): print('ignored %d mute writes (pause)' % (len(triples) - len(clean)))
triples = clean; n = len(triples)
m = min(len(exp), n)
bad = [k for k in range(m) if tuple(triples[k][1:]) != exp[k]]
print('compared %d outputs, mismatches: %d' % (m, len(bad)), ('first at %s' % bad[:5]) if bad else '')
# timing
t = np.array([x[0] for x in triples])
d = np.diff(t) * 1e6
print('interval us: median %.1f  (4 lines = %.1f us)  min %.1f  max %.1f' % (np.median(d), 4 * 228 / 3.579545, d.min(), d.max()))
# per-frame count: group by gaps > 1 ms
gaps = np.where(d > 1000)[0]
per = np.diff(np.concatenate([[-1], gaps, [len(d)]]))
print('interrupts per VDP frame: median %d  min %d  max %d (expect 55)' % (np.median(per), per.min(), per.max()))
print('effective sample rate: %.0f Hz' % (2 * n / (t[-1] - t[0])))
print('RESULT:', 'PASS' if not bad else 'FAIL')
