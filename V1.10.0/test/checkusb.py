#!/usr/bin/env python3
# Check the command log of the fake X86 Multimedia cartridge for the USB drives test (out/fkvlog.bin) and the screens (out/vd_*.bin)
import sys
mode = sys.argv[1] if len(sys.argv) > 1 else 'play'
raw = open('out/fkvlog.bin', 'rb').read()
n = raw[0]
recs = [raw[1 + i * 12: 13 + i * 12] for i in range(min(n, 60))]
cmds = [r for r in recs if r[0] == 3]
seq = [r[1] for r in cmds if r[1] != 9 and not (mode == 'lg' and r[1] == 0x30)]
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
    chk('TEXT asked once, for the Korean part only (6 bytes): UTF-8, height 9, limit 226', len(txt) == 1 and list(txt[0][2:7]) == [0, 9, 226, 0, 6])
    lst = [r for r in cmds if r[1] == 0x24 and list(r[2:6]) == [2, 0, 1, 2]]
    chk('no LIST of one entry: the name comes from the list cache (V1.10.0)', len(lst) == 0)
    d = vd('9.0')
    ok_px = False
    if d is not None:
        for row in (8, 9):
            seg = d[row * 256 + 8: row * 256 + 80]
            if 0xFF in seg: ok_px = True
    chk('the bitmap of the cartridge is in the list row (entry 2: tile rows 8-9)', ok_px)
if mode == 'lg':
    txt = [r for r in cmds if r[1] == 0x30]
    chk('the ASCII name of 22 characters needs no TEXT (built-in font)', not [r for r in txt if r[7] == ord('M')])
    chk('the Korean part of the other name is drawn by TEXT (6 bytes; the last TEXT: the DOS rows come first)', bool(txt) and txt[-1][6] == 6 and list(txt[-1][7:10]) == [237, 149, 156])
    d = vd('9.0')
    far = [any(d[r * 256 + 8 * 13: r * 256 + 8 * 28]) for r in (10, 11)] if d is not None else [False]
    chk('the long name is drawn beyond the 12th character (entry 3, tile rows 10-11)', any(far))
if mode == 'mp4':
    lst = [r for r in cmds if r[1] == 0x24]
    chk('USB LIST asked with filter 8 (video) because the cartridge has caps bit 3', bool(lst) and all(r[5] == 8 for r in lst))
    op = first(0x11)
    chk('OPEN of V.MP4: folder FFFFh, item 3 or 4, P4 = the MP4 SCREEN setting (not 2)', op is not None and list(op[2:4]) == [0xFF, 0xFF] and op[6] != 2)
    a, b = vd('9.9'), vd('12.0')
    foot = lambda d: d[22 * 256: 24 * 256] if d is not None else b''
    chk('the note line changed after the failed OPEN (the cartridge error code 5 -> message)', a is not None and b is not None and foot(a) != foot(b))
if mode == 'mv':
    op = first(0x11)
    chk('OPEN of M.MV5: folder FFFFh, item 3, P4 = 5 (SCREEN of the .MV5 extension)', op is not None and list(op[2:7]) == [0xFF, 0xFF, 3, 0, 5])
    chk('PLAY follows the OPEN', 3 in seq and seq.index(3) > seq.index(0x11))
if mode == 'mvc':
    ops = [r for r in cmds if r[1] == 0x11]
    chk('OPEN of C.MVC: P4 = 12, once only (no retry with SCREEN 8 after error 6)', len(ops) == 1 and ops[0][6] == 12)
    a, b = vd('9.9'), vd('12.0')
    foot = lambda d: d[22 * 256: 24 * 256] if d is not None else b''
    chk('the note line shows a message after error 6', a is not None and b is not None and foot(a) != foot(b))
if mode == 'krpath':
    cd = first(0x23)
    chk('CD into the Korean folder (item 1 of the sorted list = item 3 of the cartridge)', cd is not None and list(cd[2:4]) == [3, 0])
    pos = cmds.index(cd) if cd is not None else 0
    before = [r for r in cmds[:pos] if r[1] == 0x30 and r[6] == 12]
    after = [r for r in cmds[pos:] if r[1] == 0x30 and r[6] == 12]
    chk('the folder name (12 bytes UTF-8) was asked for the list row before CD, and again for the path line after it', len(before) >= 1 and len(after) >= 1 and list(after[0][7:10]) == [237, 149, 156])
    d = vd('10.0')
    ff = [r for r in (2, 3) if d is not None and 0xFF in d[r * 256 + 4 * 8: r * 256 + 22 * 8]]
    chk('the path line (pattern rows 2-3, cells 4..21) holds the cartridge bitmap inside the folder', bool(ff))
    d0 = vd('7.5')
    chk('before the CD the path line has no cartridge bitmap', d0 is not None and not any(0xFF in d0[r * 256 + 4 * 8: r * 256 + 22 * 8] for r in (2, 3)))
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
# screens: the list page rows (pattern table rows 3.. contain text)
d = vd('6.9') or vd('9.9') or vd('9.0') or vd('7.5')
chk('popup screen dumped (rows 5..18 drawn)', d is not None and any(d[5*256:19*256]))
if mode == 'chg':
    d2 = vd('10.5')
    chk('after the refused play: note on row 22', d2 is not None and any(d2[22*256:23*256]))
info = dict(l.split(None, 1) for l in open('out/info.txt', errors='replace').read().splitlines() if len(l.split(None, 1)) == 2)
chk('VDP in SCREEN 2 at the end (R#0 = 2)', info.get('R#0', '').strip() == '2')
print('RESULT:', 'PASS' if ok else 'FAIL')
sys.exit(0 if ok else 1)
