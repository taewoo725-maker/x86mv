#!/usr/bin/env python3
# check the VRAM dump of an MV8 play: the page on screen holds the last frame shown (cur) exactly
import sys, struct
mv8, nf, mode = sys.argv[1], int(sys.argv[2]), sys.argv[3]
d = open(mv8, 'rb').read()
try:
    vr = open('out/vram8.bin', 'rb').read()
    info = dict(l.split(None, 1) for l in open('out/info8.txt').read().splitlines())
except Exception as e:
    print('RESULT: FAIL no dump', e); sys.exit(1)
cur = int(info['cur'].strip())
r2 = int(info['R#2'].strip())
page = 1 if (r2 & 0x20) else 0
r0, r1 = int(info['R#0'].strip()), int(info['R#1'].strip())
ok = True
msgs = []
L = chr(d[0x11])
# per format: frame size, page size, picture bytes, row bytes, R#0, palette offset (or None), R#25 (YJK), bar colours (bg, fg-set, track-set)
FMTS = {'8': (0xD400, 0x10000, 49152, 256, 0x0E, None, 0, (0x02,), (0xFF,), (0x25,)),
        '5': (0x7400, 0x8000, 24576, 128, 0x06, 0x6000, 0, (0x00,), (0x11, 0x10, 0x01), ()),
        '7': (0xD400, 0x10000, 49152, 256, 0x0A, 0xC000, 0, (0x00,), (0x11,), ()),
        '6': (0x7400, 0x8000, 24576, 128, 0x08, 0x6000, 0, (0x00,), (0x55, 0x50, 0x05), ()),
        'C': (0xD400, 0x10000, 49152, 256, 0x0E, None, 0x08, (0x00,), (0xF8,), (0x50,)),
        'B': (0xD400, 0x10000, 49152, 256, 0x0E, None, 0x18, (0x00,), (0xF0,), (0x50,)),
        'A': (0xD400, 0x10000, 49152, 256, 0x0E, None, 0x18, (0x00,), (0xF0,), (0x50,))}
FSZ, PSZ, PIC, RB, want0, PALO, want25, BGV, FGV, DIMV = FMTS[L]
f0 = 0x4000 + cur * FSZ
pic = d[f0:f0 + PIC]
got = vr[page * PSZ: page * PSZ + PIC]
if r0 & 0x0E != want0 & 0x0E: ok = False; msgs.append('R#0=%02X (want %02X)' % (r0, want0))
if not (r1 & 0x40): ok = False; msgs.append('display off R#1=%02X' % r1)
if want25 and int(info.get('R#25', '0').strip()) & 0x18 != want25: ok = False; msgs.append('R#25=%s (want %02X)' % (info.get('R#25'), want25))
if PALO is not None:                                            # the palette of the frame on screen
    pal = open('out/pal8.bin', 'rb').read()[:32]
    if pal != d[f0 + PALO: f0 + PALO + 32]: ok = False; msgs.append('palette differs from the frame palette')
if mode == 'ovl':
    mid = sum(1 for i in range(24 * RB, 152 * RB) if pic[i] != got[i])
    top = got[0:24 * RB]; bot = got[152 * RB:192 * RB]
    bgt = sum(top.count(v) for v in BGV); fgt = sum(top.count(v) for v in FGV)
    bgb = sum(bot.count(v) for v in BGV); fgb = sum(bot.count(v) for v in FGV); dim = sum(bot.count(v) for v in DIMV) if DIMV else 1000; acc = 0
    okb = mid == 0 and bgt > 0.3 * 24 * RB and fgt > 20 and bgb > 0.3 * 40 * RB and fgb > 20 and dim > 800
    print('cur %d page %d: middle rows differ %d; top bar BG %d FG %d; bottom BG %d FG %d track %d  %s' % (cur, page, mid, bgt, fgt, bgb, fgb, dim, ' '.join(msgs)))
    try:
        from PIL import Image
        if L not in '85': raise Exception('no picture decode for MV' + L)
        is5 = L == '5'
        im = Image.new('RGB', (256, 192)); px = im.load()
        BL = (0, 2, 4, 7)
        pal = None
        if is5:
            pp = open('out/pal8.bin', 'rb').read()
            pal = [(((pp[i * 2] >> 4) & 7) * 255 // 7, (pp[i * 2 + 1] & 7) * 255 // 7, (pp[i * 2] & 7) * 255 // 7) for i in range(16)]
        for y in range(192):
            for x in range(256):
                if is5:
                    b = got[y * 128 + (x >> 1)]
                    px[x, y] = pal[(b >> 4) if x % 2 == 0 else (b & 15)]
                else:
                    b = got[y * 256 + x]
                    px[x, y] = (((b >> 2) & 7) * 255 // 7, (b >> 5) * 255 // 7, BL[b & 3] * 255 // 7)
        im.resize((768, 576), Image.NEAREST).save('out/ovl.png')
    except Exception as e:
        print('(no PNG:', e, ')')
    ok = ok and okb
    print('RESULT:', 'PASS' if ok else 'FAIL'); sys.exit(0 if ok else 1)
if cur >= nf: msgs.append('cur %d >= frames %d' % (cur, nf))
bad = sum(1 for a, b in zip(pic, got) if a != b)
if bad: ok = False; msgs.append('%d bytes differ (frame %d, page %d)' % (bad, cur, page))
print('cur %d page %d R#0=%02X R#1=%02X R#2=%02X differ %d  %s' % (cur, page, r0, r1, r2, bad, ' '.join(msgs)))
print('RESULT:', 'PASS' if ok else 'FAIL')
