#!/usr/bin/env python3
# Check the command log of the fake X86 Multimedia cartridge for the USB drives test (out/fkvlog.bin) and the screens (out/vd_*.bin)
import sys
mode = sys.argv[1] if len(sys.argv) > 1 else 'play'
raw = open('out/fkvlog.bin', 'rb').read()
n = raw[0]
recs = [raw[1 + i * 12: 13 + i * 12] for i in range(min(n, 72))]
cmds = [r for r in recs if r[0] == 3]
seq = [r[1] for r in cmds if r[1] != 9 and r[1] != 0x30]   # (V1.10.1: the SCREEN 6 list asks for names with TEXT all the time: they are left out of the order checks)
print('commands:', ' '.join('%02X' % c for c in seq)[:400])
ok = True
def chk(name, cond):
    global ok
    print('%-62s %s' % (name, 'OK' if cond else 'FAIL'))
    ok &= bool(cond)
def first(c, k=0):
    l = [r for r in cmds if r[1] == c]
    return l[k] if len(l) > k else None
chk('IDENT first', seq[:1] == [1])
chk('CHANGE then VOLS(0), VOLS(1)', seq[1:4] == [0x20, 0x21, 0x21] and first(0x21, 0)[2] == 0 and first(0x21, 1)[2] == 1)
sel = first(0x22)
chk('SEL drive 2', sel is not None and sel[2] == 2)
lst = first(0x24)
chk('LIST start 0, 8 items, filter 2 (mv2), 8 (video) with caps bit 3', lst is not None and lst[2:6] == bytes([0, 0, 8, {'mp4': 8, 'mv': 24, 'mvc': 24}.get(mode, 2)]))
if mode == 'dir':
    cds = [r for r in cmds if r[1] == 0x23]
    chk('CD item 0 (Clips) then CD FFFFh (..)', len(cds) == 2 and list(cds[0][2:4]) == [0, 0] and list(cds[1][2:4]) == [0xFF, 0xFF])
    chk('LIST of Clips and again of the top folder', len([r for r in cmds if r[1] == 0x24 and list(r[4:6]) != [1, 2]]) == 3)
    chk('no OPEN', first(0x11) is None)
def vd(t):
    try: return open('out/vd_%s.bin' % t, 'rb').read()
    except Exception: return None
if mode == 'kr':
    txt = [r for r in cmds if r[1] == 0x30]
    chk('TEXT asked for the Korean part only (6 bytes UTF-8)', bool(txt) and all(r[6] == 6 for r in txt[-1:]) and any(list(r[7:10]) == [237, 149, 156] for r in txt))
    lst = [r for r in cmds if r[1] == 0x24 and list(r[2:6]) == [2, 0, 1, 2]]
    chk('no LIST of one entry: the name comes from the list cache (V1.10.0)', len(lst) == 0)
if mode == 'lg':
    txt = [r for r in cmds if r[1] == 0x30]
    chk('the ASCII name of 22 characters needs no TEXT (built-in font)', not [r for r in txt if r[7] == ord('M')])
    chk('the Korean part of the other name is drawn by TEXT (6 bytes; the last TEXT: the DOS rows come first)', bool(txt) and txt[-1][6] == 6 and list(txt[-1][7:10]) == [237, 149, 156])
if mode == 'mp4':
    lst = [r for r in cmds if r[1] == 0x24]
    chk('USB LIST asked with filter 8 (video) because the cartridge has caps bit 3', bool(lst) and all(r[5] == 8 for r in lst))
    op = first(0x11)
    chk('OPEN of V.MP4: folder FFFFh, P4 = a SCREEN of the machine (5 6 7 8 12), not 2 and not a stray register value (V1.11.7)', op is not None and list(op[2:4]) == [0xFF, 0xFF] and op[6] in (5, 6, 7, 8, 12))
if mode == 'mv':
    op = first(0x11)
    chk('OPEN of M.MV5: folder FFFFh, item 3, P4 = 5 (SCREEN of the .MV5 extension)', op is not None and list(op[2:7]) == [0xFF, 0xFF, 3, 0, 5])
    chk('PLAY follows the OPEN', 3 in seq and seq.index(3) > seq.index(0x11))
if mode == 'mvc':
    ops = [r for r in cmds if r[1] == 0x11]
    chk('OPEN of C.MVC: P4 = 12, once only (no retry with SCREEN 8 after error 6)', len(ops) == 1 and ops[0][6] == 12)
if mode == 'krpath':
    cd = first(0x23)
    chk('CD into the Korean folder (item 1 of the sorted list = item 3 of the cartridge)', cd is not None and list(cd[2:4]) == [3, 0])
    pos = cmds.index(cd) if cd is not None else 0
    before = [r for r in cmds[:pos] if r[1] == 0x30 and r[6] == 12]
    after = [r for r in cmds[pos:] if r[1] == 0x30 and r[6] == 12]
    chk('the folder name (12 bytes UTF-8) was asked for the list row before CD (the SCREEN 6 path line is ASCII)', len(before) >= 1 and any(list(r[7:10]) == [237, 149, 156] for r in before))
if mode == 'krplay':
    op = first(0x11)
    chk('OPEN of the Korean file: folder FFFFh, item 2, SCREEN 2', op is not None and list(op[2:8]) == [0xFF, 0xFF, 2, 0, 2, 192])
    txt = [r for r in cmds if r[1] == 0x30]
    after = [r for r in cmds[cmds.index(op):] if r[1] == 0x30] if op is not None else []
    chk('TEXT (6 bytes, UTF-8) asked again for the title after OPEN', any(r[6] == 6 and list(r[7:10]) == [237, 149, 156] for r in after))
    ov = open('out/ov_11.0.bin', 'rb').read()
    n = sum(1 for r in range(3) for cc in range(4, 25) for l in range(8) if ov[r * 256 + cc * 8 + l] == 0xFF)
    chk('the cartridge bitmap is in the top bar of the overlay (cells 4..24)', n >= 3)
if mode == 'play':
    chg = [r for r in cmds if r[1] == 0x20]
    chk('CHANGE asked again before the file is opened', len(chg) >= 2)
    op = first(0x11)
    chk('OPEN P0,P1 = FFFFh, item 1 (SONG.MV2), SCREEN 2', op is not None and list(op[2:8]) == [0xFF, 0xFF, 1, 0, 2, 192])
    a = lambda c: seq.index(c) if c in seq else 999
    chk('INFO, OVL, PLAY follow OPEN', a(0x11) < a(8) < a(0x0D) < a(3))
    chk('STOP after ESC', 5 in seq)
    chk('CD never needed for a file in the drive top folder', 0x23 not in seq)
elif mode not in ('mp4', 'krplay', 'krpath', 'mv', 'mvc'):
    chk('no OPEN when the drive generation changed', first(0x11) is None)
    chk('no PLAY', 3 not in seq)
info = dict(l.split(None, 1) for l in open('out/info.txt', errors='replace').read().splitlines() if len(l.split(None, 1)) == 2)
print('RESULT:', 'PASS' if ok else 'FAIL')
sys.exit(0 if ok else 1)
