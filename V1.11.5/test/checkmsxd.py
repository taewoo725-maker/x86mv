#!/usr/bin/env python3
# MSX disk MP4 (V1.11.0): command log of the fake cartridge (out/fkvlog.bin)
import sys
mode = sys.argv[1] if len(sys.argv) > 1 else 'play'
raw = open('out/fkvlog.bin', 'rb').read(); n = raw[0]
recs = [raw[1 + i * 12: 13 + i * 12] for i in range(min(n, 72))]
cmds = [r for r in recs if r[0] == 3]
seq = [r[1] for r in cmds if r[1] not in (9, 0x30)]
print('commands:', ' '.join('%02X' % c for c in seq)[:300])
ok = True
def chk(name, cond):
    global ok
    print('%-70s %s' % (name, 'OK' if cond else 'FAIL'))
    ok &= bool(cond)
sp = [r for r in cmds if r[1] == 0x2A]
NAME = {'m4v': b'E.M4V', 'mov': b'F.MOV', 'avi': b'G.AVI'}.get(mode, b'D.MP4')
op = [r for r in cmds if r[1] == 0x11]
if mode == 'old':
    chk('no SETPATH and no OPEN without caps bit 5 (the old note)', not sp and not op)
else:
    chk('SETPATH sent once: drive 2 (C:), path \\' + NAME.decode(), len(sp) == 1 and sp[0][2] == 2 and bytes(sp[0][3:3 + 1 + len(NAME)]) == b'\\' + NAME and sp[0][3 + 1 + len(NAME)] == 0)
    chk('OPEN with folder FFFDh, item 0, P4 = the MP4 SCREEN', len(op) >= 1 and list(op[0][2:4]) == [0xFD, 0xFF] and list(op[0][4:6]) == [0, 0] and op[0][6] in (5, 6, 7, 8, 12))
    a = lambda c: seq.index(c) if c in seq else 999
    chk('SETPATH comes before OPEN', a(0x2A) < a(0x11))
    if mode in ('play', 'm4v', 'mov', 'avi'):
        chk('INFO, PLAY follow OPEN', a(0x11) < a(8) < a(3))
        chk('STOP after ESC', 5 in seq)
        try: badge = open('out/mem_10.0.bin', 'rb').read().split(b'\0')[0].decode('latin1')
        except Exception: badge = ''
        print('재생 화면 배지:', badge)
        chk('재생 화면 배지가 보낸 SCREEN 번호(12)를 표시: SCR12', badge == 'SCR12')
    else:
        chk('after the error no INFO / PLAY', 8 not in seq and 3 not in seq)
        try: note = open('out/mem_16.0.bin', 'rb').read().split(b'\0')[0].decode('latin1')
        except Exception: note = ''
        print('note:', note)
        want = {'err8': 'MSX disk file not readable c8', 'err9': 'Drive not readable c9', 'err11': 'AVI is not supported yet c11'}[mode]
        chk('the note says: ' + want, note.startswith(want))
print('RESULT:', 'PASS' if ok else 'FAIL')
sys.exit(0 if ok else 1)
