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
is5 = d[0x11] == ord('5')
FSZ = 0x7400 if is5 else 0xD400
PSZ = 0x8000 if is5 else 0x10000
PIC = 24576 if is5 else 49152
RB = 128 if is5 else 256
f0 = 0x4000 + cur * FSZ
pic = d[f0:f0 + PIC]
got = vr[page * PSZ: page * PSZ + PIC]
want0 = 0x06 if is5 else 0x0E
if r0 & 0x0E != want0: ok = False; msgs.append('R#0=%02X (want %02X)' % (r0, want0))
if not (r1 & 0x40): ok = False; msgs.append('display off R#1=%02X' % r1)
if is5:                                                         # the palette of the frame on screen
    pal = open('out/pal8.bin', 'rb').read()[:32]
    if pal != d[f0 + 0x6000: f0 + 0x6020]: ok = False; msgs.append('palette differs from the frame palette')
if mode == 'ovl':
    mid = sum(1 for i in range(24 * RB, 152 * RB) if pic[i] != got[i])
    top = got[0:24 * RB]; bot = got[152 * RB:192 * RB]
    if is5:
        bgt = top.count(0x00); fgt = sum(top.count(v) for v in (0x11, 0x10, 0x01))
        bgb = bot.count(0x00); fgb = sum(bot.count(v) for v in (0x11, 0x10, 0x01)); acc = 0; dim = 1000
        okb = mid == 0 and bgt > 2000 and fgt > 20 and bgb > 3000 and fgb > 20
    else:
        bgt = top.count(0x02); fgt = top.count(0xFF); bgb = bot.count(0x02); fgb = bot.count(0xFF); acc = bot.count(0x5D); dim = bot.count(0x25)
        okb = mid == 0 and bgt > 4000 and fgt > 40 and bgb > 6000 and fgb > 40 and dim > 800
    print('cur %d page %d: middle rows differ %d; top bar BG %d FG %d; bottom BG %d FG %d progress %d track %d  %s' % (cur, page, mid, bgt, fgt, bgb, fgb, acc, dim, ' '.join(msgs)))
    try:
        from PIL import Image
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
