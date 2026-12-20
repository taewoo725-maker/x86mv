#!/usr/bin/env python3
# drive popup test: command log of the fake cartridge (USB part) + what the screens show (rows of the dumps)
raw = open('out/fkvlog.bin', 'rb').read(); n = raw[0]
seq = [raw[1 + i * 12 + 1] for i in range(min(n, 60)) if raw[1 + i * 12] == 3]
recs = [raw[1 + i * 12: 13 + i * 12] for i in range(min(n, 60)) if raw[1 + i * 12] == 3]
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
# popup: yellow DOS tags (26h) and blue USB tags (27h), green square (9xh) on the screen
d = vd('5.3')
chk('popup shows yellow DOS tags, blue USB tags and the green square', d is not None and any(row_has_color(d, r, 0x26) for r in range(4, 22)) and any(row_has_color(d, r, 0x27) for r in range(4, 22)) and any((c & 0xF0) == 0x90 for r in range(4, 22) for c in d[0x2000 + r * 256: 0x2000 + r * 256 + 256]))
chk('USB 2 entered twice: SEL(2) twice', [r[2] for r in recs if r[1] == 0x22] == [2, 2])
cds = [r for r in recs if r[1] == 0x23]
chk('first visit: CD Clips; second visit: walks into Clips again (CD item 0); BS: CD ..', len(cds) == 3 and all(list(r[2:4]) == [0, 0] for r in cds[:2]) and list(cds[2][2:4]) == [0xFF, 0xFF])
# selected-row remembered: dump 17.6 = back on C: (selected C1.MV2 = list row 5), dump 22.0 = USB 2 / Clips (K.MV2 = row 5)
for t, name in (('17.6', 'C: shows its last selection (entry 1 = tile row 6)'), ('22.0', 'USB 2 shows Clips with K.MV2 selected (entry 1 = tile row 6)')):
    d = vd(t)
    sel = None
    if d is not None:
        for r in range(4, 22):
            if d[0x2000 + r * 256 + 160] == 0x15 and sel is None: sel = r
    chk(name + ' (selected row %s)' % sel, sel == 6)
print('RESULT:', 'PASS' if ok else 'FAIL')
raise SystemExit(0 if ok else 1)
