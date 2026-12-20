#!/usr/bin/env python3
# checks of the SCREEN 6 look: pixels of the dumps out/vs_<t>.bin (512 x 212, 2 bit pixels, 128 bytes per line)
import sys
ok = True
def chk(name, cond):
    global ok
    print('%-70s %s' % (name, 'OK' if cond else 'FAIL'))
    ok &= bool(cond)
def load(t):
    try: return open('out/vs_%s.bin' % t, 'rb').read(), open('out/vs_%s.r' % t).read().split()
    except Exception: return None, None
def px(d, x, y): return (d[y * 128 + x // 4] >> (6 - 2 * (x % 4))) & 3
if len(sys.argv) > 1 and sys.argv[1] == 'all':
    d0, r0 = load('5.5'); d1, r1 = load('9.0'); d2, r2 = load('14.0')
    ind = lambda d: any(px(d, x, y) == 3 for x in range(170, 215) for y in range(3, 11))
    chk('A key: no ALL FILES mark before', d0 is not None and not ind(d0))
    chk('A key: ALL FILES mark in the header, more rows (README.TXT)', d1 is not None and ind(d1) and d1 != d0)
    chk('A key again: the list is as before', d2 is not None and d2 == d0)
    print('RESULT: %s' % ('PASS' if ok else 'FAIL'))
    sys.exit(0)
if len(sys.argv) > 1 and sys.argv[1] == 'play':
    d, r = load('7.5')
    chk('before RET: the list is SCREEN 6 and entry 3 is selected', d is not None and r[0] == '8' and px(d, 100, 90) == 1)
    d, r = load('9.0')
    chk('while the movie plays: SCREEN 2 (R#0 = 2)', d is not None and r[0] == '2')
    d, r = load('16.5')
    chk('after ESC: the list is SCREEN 6 again, entry 3 selected', d is not None and r[0] == '8' and px(d, 100, 90) == 1 and px(d, 100, 13) == 3)
    print('RESULT: %s' % ('PASS' if ok else 'FAIL'))
    sys.exit(0)
info = dict(l.split(None, 1) for l in open('out/info.txt', errors='replace').read().splitlines() if len(l.split(None, 1)) == 2)
chk('X86MVUI.BIN was read (ui_ok = 1)', info.get('ui_ok', '').strip() == '1')
d, r = load('5.5')
chk('list page: SCREEN 6 (R#0 = 8)', d is not None and r[0] == '8')
if d is not None:
    chk('list page: cyan rule under the header (y 13)', px(d, 100, 13) == 3 and px(d, 400, 13) == 3)
    chk('list page: path box and column header box frames', px(d, 100, 16) == 3 and px(d, 100, 30) == 3 and px(d, 100, 42) == 3 and px(d, 100, 17) == 0)
    chk('list page: the selected row (entry 0) is a cream bar', px(d, 100, 50) == 1 and px(d, 100, 63) == 0)
    chk('list page: one amber key line (y 192..199)', any(px(d, x, y) == 2 for x in range(4, 100) for y in range(192, 200)))
d, r = load('7.4')
if d is not None:
    chk('popup: cream frame, cyan title bar, amber DOS tag, cyan USB tag', px(d, 140, 30) == 1 and px(d, 150, 36) == 3 and px(d, 168, 50) == 2 and px(d, 168, 50 + 12 * 3) == 3)
d, r = load('9.5')
if d is not None:
    chk('popup closed: the page is drawn again (no cream frame at y 30)', px(d, 140, 30) == 3 and px(d, 100, 50) == 1)
d, r = load('11.6')
chk('settings page: SCREEN 6, rule under the header', d is not None and r[0] == '8' and px(d, 100, 13) == 3)
if d is not None:
    chk('settings page: item 0 selected (cream band), items 1, 2 and 3 framed (4 items, V1.11.4)', px(d, 100, 50) == 1 and px(d, 100, 82) == 3 and px(d, 100, 118) == 3 and px(d, 100, 154) == 3)
d, r = load('13.0')
if d is not None:
    chk('settings page: DOWN selects item 1', px(d, 100, 50) == 0 and px(d, 100, 86) == 1)
d, r = load('15.5')
if d is not None:
    chk('back in the list after ESC: the page is there again', r[0] == '8' and px(d, 100, 50) == 1 and px(d, 100, 13) == 3)
print('RESULT: %s' % ('PASS' if ok else 'FAIL'))
