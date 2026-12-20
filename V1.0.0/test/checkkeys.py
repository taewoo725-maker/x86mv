#!/usr/bin/env python3
import sys, numpy as np, itertools
mva, first, count = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
a = open(mva, 'rb').read(); spf = a[13] | (a[14] << 8)
data = np.frombuffer(a[16 + first*spf: 16 + (first+count)*spf], dtype=np.uint8)
# volume sets from voltabs.inc
sets = {}; cur = None
for l in open('voltabs.inc'):
    l = l.strip()
    if l.startswith('psgs'): cur = (int(l[4]), l[5]); sets[cur] = []
    elif l.startswith('pcms'): cur = None
    elif l.startswith('defb') and cur: sets[cur] += [int(x) for x in l[4:].split(',')]
def triple(s, v): return (sets[(s,'A')][v], sets[(s,'B')][v], sets[(s,'C')][v])
# --- frames and volume level timeline
cl = [(float(x[0]), int(x[1]), int(x[2])) for x in (l.split() for l in open('out/cur.log')) if len(x) == 3]
print('frames logged:', len(cl))
ok = True
def chk(name, cond, extra=''):
    global ok; print('%-52s %s %s' % (name, 'OK' if cond else 'FAIL', extra)); ok &= bool(cond)
lv = [c[2] for c in cl]
chk('volume level 0 -> 1 after DOWN', 0 in lv and 1 in lv and lv.index(1) > lv.index(0), 'levels seen: %s' % sorted(set(lv)))
jumps = [(cl[i-1][1], cl[i][1], round(cl[i][0], 2)) for i in range(1, len(cl)) if abs(cl[i][1]-cl[i-1][1]) >= 40]
print('big frame jumps (from, to, t):', jumps)
fwd = [j for j in jumps if j[1] > j[0]]; back = [j for j in jumps if j[1] < j[0]]
chk('RIGHT: frame +75 (+- progress)', any(60 <= j[1]-j[0] <= 120 for j in fwd), str(fwd[:2]))
chk('LEFT while paused: frame -75', any(60 <= j[0]-j[1] <= 90 for j in back), str(back[:2]))
# --- PSG triples
ev = [(float(l.split()[0]), l.split()[1], int(l.split()[2])) for l in open('out/psg.log') if len(l.split()) == 3]
i0 = next(i for i in range(len(ev)-1) if ev[i][1]=='A0' and ev[i][2]==7 and ev[i+1][1]=='A1' and ev[i+1][2]==191)
regsel = None; vol = {}; tr = []
for t, p, v in ev[i0+2:]:
    if p == 'A0': regsel = v
    elif p == 'A1' and regsel in (8, 9, 10):
        vol[regsel] = v
        if regsel == 10: tr.append((t, vol.get(8, 0), vol.get(9, 0), vol[10]))
T = np.array([x[0] for x in tr]); V = [x[1:] for x in tr]
d = np.diff(T)
gaps = [(round(T[i], 2), round(d[i], 2)) for i in np.where(d > 0.15)[0]]
print('audio silences > 150 ms (start, length):', gaps)
chk('audio stops during pause and during seeks', len(gaps) >= 2)
# mute window: zero triples while muted
zero = [i for i, x in enumerate(V) if x == (0, 0, 0)]
tz = [T[i] for i in zero]
mute_runs = []
if zero:
    start = zero[0]; prev = zero[0]
    for i in zero[1:]:
        if i != prev + 1: mute_runs.append((start, prev)); start = i
        prev = i
    mute_runs.append((start, prev))
mute_runs = [r for r in mute_runs if r[1]-r[0] > 50]
print('mute runs (time range, interrupts):', [(round(T[a_],2), round(T[b_],2), b_-a_+1) for a_, b_ in mute_runs])
chk('M: one silent run of PSG volume 0 (mute) then sound again', len(mute_runs) >= 1 and mute_runs[0][1] < len(V)-100)
# audio position vs video position: locate a 40-triple window in the expected stream
def keyarr(s):
    avg = ((data[0::2][:len(data)//2].astype(int) + data[1::2][:len(data)//2].astype(int)) >> 1)
    A = np.array(sets[(s,'A')]); B = np.array(sets[(s,'B')]); C = np.array(sets[(s,'C')])
    return (A[avg] << 8) | (B[avg] << 4) | C[avg]
E1 = keyarr(0)
Vk = np.array([(x[0] << 8) | (x[1] << 4) | x[2] for x in V])
def locate(t):
    ib = int(np.searchsorted(T, t)); w = Vk[ib:ib+40]
    cand = np.where(E1 == w[0])[0]
    for j in cand:
        if j + 40 <= len(E1) and np.array_equal(E1[j:j+40], w): return j
    return None
def video_at(t):
    r = [c for c in cl if c[0] <= t]
    return r[-1][1] if r else None
for t, name in ((5.2, 'before RIGHT'), (5.95, 'after RIGHT')):
    j = locate(t)
    af = None if j is None else j * 2 / spf
    vf = video_at(t)
    chk('audio position follows video (%s)' % name, af is not None and abs(af - vf) < 14, 'audio frame %s, video frame %s' % (None if af is None else round(af, 1), vf))
print('RESULT:', 'PASS' if ok else 'FAIL')
sys.exit(0 if ok else 1)
