#!/usr/bin/env python3
# drive popup test: command log of the fake cartridge (USB part) + what the screens show (rows of the dumps)
raw = open('out/fkvlog.bin', 'rb').read(); n = raw[0]
seq = [raw[1 + i * 12 + 1] for i in range(min(n, 72)) if raw[1 + i * 12] == 3]
recs = [raw[1 + i * 12: 13 + i * 12] for i in range(min(n, 72)) if raw[1 + i * 12] == 3]
print('commands:', ' '.join('%02X' % c for c in seq))
ok = True
def chk(name, cond):
    global ok
    print('%-66s %s' % (name, 'OK' if cond else 'FAIL'))
    ok &= bool(cond)
def vd(t):
    try: return open('out/vd_%s.bin' % t, 'rb').read()
    except Exception: return None
def row_has_color(d, row, color):
    return color in d[0x2000 + row * 256: 0x2000 + (row + 1) * 256]
# (the popup look of the old SCREEN 2 list was removed in V1.10.0; the SCREEN 6 popup look is checked by s6test.sh)
chk('USB 2 entered twice: SEL(2) twice', [r[2] for r in recs if r[1] == 0x22] == [2, 2])
cds = [r for r in recs if r[1] == 0x23]
chk('first visit: CD Clips; second visit: walks into Clips again (CD item 0); BS: CD ..', len(cds) == 3 and all(list(r[2:4]) == [0, 0] for r in cds[:2]) and list(cds[2][2:4]) == [0xFF, 0xFF])
# selected entry remembered: snapshots (br_sel) at 17.6 = back on C: and 22.0 = USB 2 / Clips: entry 1 both times
def snap(t):
    try: return open('out/snap_%s.txt' % t).read()
    except Exception: return ''
import re
for t, name in (('17.6', 'C: shows its last selection (entry 1)'), ('22.0', 'USB 2 shows Clips with K.MV2 selected (entry 1)')):
    m = re.search(r'sel (\d+)', snap(t))
    chk(name + ' (br_sel %s)' % (m.group(1) if m else None), m is not None and m.group(1) == '1')
print('RESULT:', 'PASS' if ok else 'FAIL')
raise SystemExit(0 if ok else 1)
