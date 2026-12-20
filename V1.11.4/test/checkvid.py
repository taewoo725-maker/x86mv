#!/usr/bin/env python3
# Check the command log of the fake X86 Video cartridge (out/fkvlog.bin): browse -> play CLIP.MP4 -> pause -> seek -> ESC
import sys
mode = sys.argv[1] if len(sys.argv) > 1 else 'full'
raw = open('out/fkvlog.bin', 'rb').read()
n = raw[0]
recs = [raw[1 + i * 12: 13 + i * 12] for i in range(min(n, 72))]
NAMES = {1: 'IDENT', 0x10: 'LIST', 0x11: 'OPEN', 3: 'PLAY', 4: 'PAUSE', 5: 'STOP', 6: 'SEEK', 7: 'VOL', 8: 'INFO', 9: 'POS', 0x0D: 'OVL', 0x0E: 'OVLON'}
cmds = [r for r in recs if r[0] == 3]
ovls = [r for r in recs if r[0] == 4]
def cmdseq(): return [NAMES.get(r[1], hex(r[1])) for r in cmds]
print('records', n, ' commands:', ' '.join('%s%s' % (NAMES.get(r[1], hex(r[1])), '(%s)' % ','.join(str(x) for x in r[2:2+(8 if r[1] in (0x11,) else 4)]) if r[1] in (0x10, 0x11, 6, 7, 0x0E) else '') for r in cmds if r[1] != 9)[:900])
ok = True
def chk(name, cond):
    global ok
    print('%-52s %s' % (name, 'OK' if cond else 'FAIL'))
    ok &= bool(cond)
lists = [r for r in cmds if r[1] == 0x10]
chk('LIST of the library root asked (item FFFFh = ..)', any(r[4] == 0xFF and r[5] == 0xFF and r[2] == 0 and r[3] == 0 for r in lists))
chk('LIST items 0..2 of folder 0', all(any(r[2:4] == b'\0\0' and r[4] == i and r[5] == 0 for r in lists) for i in range(3)))
opens = [r for r in cmds if r[1] == 0x11]
chk('OPEN once', len(opens) >= 1)
want = {'full': [0, 0, 0, 0, 12, 192, 24, 40, 1, 75], 'end': [0, 0, 0, 0, 12, 192, 24, 40, 1, 75],
        'mv2': [0, 0, 1, 0, 2, 192, 24, 40, 1, 75], 'screen': [0, 0, 0, 0, 5, 192, 24, 40, 1, 75],
        'sub': [1, 0, 0, 0, 12, 192, 24, 40, 1, 75], 'v9938': [0, 0, 0, 0, 8, 192, 24, 40, 1, 75], 'fall': [0, 0, 0, 0, 12, 192, 24, 40, 1, 75], 'fit': [0, 0, 0, 0, 12, 192, 24, 40, 2, 75]}[mode]
if opens:
    p = list(opens[0][2:12])
    chk('OPEN params %s' % want, p == want)
if mode == 'fall':
    chk('the cartridge refused SCREEN 12 (code 6): OPEN again with SCREEN 8', len(opens) >= 2 and opens[1][6] == 8)
seq = [r[1] for r in cmds if r[1] != 9]
def after(a, b): return a in seq and b in seq[seq.index(a):]
chk('INFO after OPEN', after(0x11, 8))
chk('OVL after INFO (overlay uploaded)', after(8, 0x0D))
chk('OVLON(1) before PLAY', any(r[1] == 0x0E and r[2] == 1 for r in cmds))
chk('PLAY after OVL', after(0x0D, 3))
chk('overlay data sum is not zero', any((r[1] | (r[2] << 8)) != 0 for r in ovls))
if mode == 'full': chk('overlay re-sent when the clock text changed (>= 2)', len(ovls) >= 2)
if mode == 'full':
    chk('PAUSE then PLAY (SPACE twice)', 4 in seq and 3 in seq[seq.index(4):])
    chk('VOL sent', any(r[1] == 7 for r in cmds))
    chk('SEEK sent (RIGHT)', any(r[1] == 6 for r in cmds))
chk('STOP at the end (%s)' % ('video over' if mode == 'end' else 'ESC'), [c for c in seq if c != 0x30][-1:] == [5])
if mode == 'sub':
    chk('SUB listed (folder 1: item 0 = X.MP4)', any(r[2:4] == b'\x01\0' and r[4] == 0 for r in lists))
info = dict(l.split(None, 1) for l in open('out/info.txt', errors='replace').read().splitlines() if len(l.split(None, 1)) == 2)
chk('VDP back in the SCREEN 6 list (R#0 = 8)', info.get('R#0', '').strip() == '8')
print('RESULT:', 'PASS' if ok else 'FAIL')
sys.exit(0 if ok else 1)
