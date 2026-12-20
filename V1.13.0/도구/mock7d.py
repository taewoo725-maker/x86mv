# SCREEN 7 mockup: 512x212, 16 colours (palette of 512), same layout as the SCREEN 6 list.
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import sys

W, H = 512, 212
PAL = [  # 16 colours (RGB, 3 bits each on a real V9938: values are multiples of 36)
    (0x0A, 0x16, 0x36),  # 0 dark page
    (0x12, 0x2A, 0x52),  # 1 panel / tile body
    (0x3C, 0xA8, 0xFF),  # 2 accent blue
    (0xFF, 0xB4, 0x00),  # 3 yellow
    (0xF4, 0xF6, 0xFF),  # 4 white text
    (0x9A, 0xAC, 0xCC),  # 5 light grey text
    (0x4E, 0x5E, 0x82),  # 6 mid grey (lines)
    (0xE8, 0x50, 0x3C),  # 7 red
    (0xFF, 0x8C, 0x28),  # 8 orange
    (0x5A, 0xC8, 0x5A),  # 9 green
    (0x1E, 0x82, 0x78),  # 10 teal
    (0x8C, 0x50, 0xC8),  # 11 purple
    (0xF0, 0xC8, 0xA0),  # 12 skin / sand
    (0x78, 0x50, 0x32),  # 13 brown
    (0x28, 0x3C, 0x78),  # 14 deep blue
    (0xC8, 0xDC, 0xFF),  # 15 pale sky
]
P = np.array(PAL, dtype=float)
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.5


def quant(img, strength=40.0):
    a = np.asarray(img.convert('RGB'), dtype=float)
    h, w, _ = a.shape
    t = np.tile(BAY, (h // 4 + 1, w // 4 + 1))[:h, :w, None] * strength
    a = np.clip(a + t, 0, 255)
    d = ((a[:, :, None, :] - P[None, None, :, :]) ** 2).sum(-1)
    idx = d.argmin(-1)
    return Image.fromarray(np.array(PAL, dtype=np.uint8)[idx])


def scene(kind, w=112, h=32):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    u, v = x / w, y / h
    img = np.zeros((h, w, 3))
    if kind == 'sunset':
        top = np.array([60, 40, 140]); bot = np.array([255, 140, 40])
        for c in range(3):
            img[:, :, c] = top[c] + (bot[c] - top[c]) * np.clip(v * 1.4, 0, 1)
        r = np.hypot((x - w * 0.62) * 0.8, (y - h * 0.62))
        sun = r < 7
        img[sun] = (255, 230, 120)
        img[v > 0.72] = (30, 60, 110)
        img[(v > 0.72) & (abs(x - w * 0.62) < 6 + (v - 0.72) * 40) & (r < 20)] = (255, 170, 60)
    elif kind == 'forest':
        for c in range(3):
            img[:, :, c] = (150 + 70 * (1 - v))[...] * [0.6, 0.85, 1.0][c]
        for i in range(12):
            cx = (i * 9 + 5) % w
            top = 6 + (i * 7) % 9
            for yy in range(h):
                half = max(0, (yy - top) * 0.45)
                if yy > top and yy < h - 3:
                    img[yy, int(max(0, cx - half)):int(min(w, cx + half + 1))] = (30 + (i % 3) * 20, 110 + (i % 2) * 30, 50)
        img[v > 0.88] = (70, 50, 30)
    elif kind == 'ocean':
        for c in range(3):
            img[:, :, c] = [(120, 190, 255), (60, 140, 230), (20, 70, 150)][0][c] * (1 - v) + [20, 70, 150][c] * v
        img[v > 0.5] = (30, 100, 190)
        wave = np.sin(x * 0.6 + y * 0.9) > 0.55
        img[(v > 0.5) & wave] = (200, 225, 255)
        img[(v > 0.45) & (v < 0.5)] = (250, 245, 230)
        img[(abs(x - w * 0.25) < 1.5) & (v < 0.45) & (v > 0.12)] = (150, 90, 50)
        img[(abs(x - w * 0.25) < 8) & (abs(y - h * 0.18) < 3) & (y < h * 0.3)] = (255, 255, 255)
    elif kind == 'city':
        img[:, :] = (10, 12, 40)
        for i in range(9):
            bx = i * 13 + 2
            bh = 10 + (i * 11) % 15
            img[h - bh:h, bx:bx + 10] = (30, 40, 80)
            for wy in range(h - bh + 2, h - 2, 4):
                for wx in range(bx + 2, bx + 9, 3):
                    if (wx * 7 + wy * 3 + i) % 5 < 3 and wx < w and wy < h:
                        img[wy, wx] = (255, 210, 90)
        img[2:7, w - 20:w - 15] = (240, 240, 210)
    elif kind == 'face':
        img[:, :] = (200, 220, 255)
        img[v > 0.8] = (120, 160, 90)
        r = np.hypot((x - w * 0.5) * 0.9, (y - h * 0.5) * 1.5)
        img[r < 14] = (240, 200, 160)
        img[(abs(x - w * 0.43) < 2) & (abs(y - h * 0.45) < 2)] = (40, 30, 30)
        img[(abs(x - w * 0.57) < 2) & (abs(y - h * 0.45) < 2)] = (40, 30, 30)
        img[(abs(x - w * 0.5) < 5) & (abs(y - h * 0.62) < 1)] = (200, 70, 70)
        img[(r < 17) & (y < h * 0.3) & (r >= 14)] = (110, 60, 30)
    elif kind == 'abstract':
        img[:, :, 0] = 128 + 127 * np.sin(u * 9)
        img[:, :, 1] = 128 + 127 * np.sin(v * 6 + u * 3)
        img[:, :, 2] = 128 + 127 * np.cos(u * 5 - v * 7)
    elif kind == 'mountain':
        for c in range(3):
            img[:, :, c] = [120, 170, 255][c] * (1 - v * 0.5) + 255 * 0.15 * v
        m = h * 0.7 - np.abs(((x * 0.12) % 2) - 1) * 14 - np.sin(x * 0.07) * 4
        img[y > m] = (90, 110, 130)
        snow = (y > m) & (y < m + 4) & (m < h * 0.5)
        img[snow] = (250, 250, 255)
        img[y > h * 0.85] = (40, 90, 50)
    elif kind == 'neon':
        img[:, :] = (30, 10, 60)
        for i in range(6):
            yy = int(4 + i * 5)
            img[yy:yy + 2, :] = [(255, 60, 160), (60, 220, 255), (255, 200, 60)][i % 3]
        r = np.hypot(x - w * 0.5, (y - h * 0.5) * 2)
        img[r < 8] = (255, 255, 255)
    else:
        img[:, :] = (60, 60, 80)
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


canvas = Image.new('RGB', (W, H), PAL[0])
d = ImageDraw.Draw(canvas)
F9 = ImageFont.truetype('C:/Windows/Fonts/malgun.ttf', 9)
F8 = ImageFont.truetype('C:/Windows/Fonts/malgun.ttf', 8)
FB = ImageFont.truetype('C:/Windows/Fonts/malgunbd.ttf', 9)


def text(x, y, s, col, f=F9):
    d.text((x, y), s, font=f, fill=PAL[col])


# ---- refined layout ----
# title: no solid bar, a thin accent line
text(6, 1, 'X86MV', 2, FB)
text(52, 1, 'C:\\MV2', 5)
text(W - 44, 1, '21개', 5)
d.rectangle((0, 13, W - 1, 13), fill=PAL[6])
d.rectangle((0, 13, 47, 13), fill=PAL[2])
# left panel: rounded selection pill, dots, quiet counts
modes = [('ALL', 21), ('MV2', 7), ('MV5', 2), ('MV6', 1), ('MV7', 1), ('MV8', 1), ('MVA', 1), ('MVC', 1), ('MP4', 4)]
colors_dot = [4, 9, 8, 11, 7, 3, 10, 12, 2]
for i, (n, c) in enumerate(modes):
    y = 19 + i * 14
    if i == 0:
        d.rounded_rectangle((4, y - 2, 70, y + 10), radius=4, fill=PAL[2])
        text(10, y - 1, n, 0, FB); text(52, y - 1, str(c), 0, FB)
    else:
        d.rectangle((9, y + 3, 11, y + 5), fill=PAL[colors_dot[i]])
        text(17, y - 1, n, 5); text(52, y - 1, str(c), 6)
# tiles: 4 x 4, no heavy frame; the picture itself carries a thin edge
names = ['LASTXMAS', 'FLYHIGH', 'GHOSTSTR', 'CREEP', 'YOUYOUNG', 'MOVIE08', 'MOVIE09', 'SUNSET', 'CONCERT', 'TRAILER', 'DEMO', 'CLIP01', 'CLIP02', 'MV5TEST', 'ALPHA', 'BETA']
kinds = ['sunset', 'forest', 'ocean', 'city', 'face', 'mountain', 'abstract', 'neon', 'sunset', 'ocean', 'city', 'forest', 'mountain', 'face', 'neon', 'abstract']
badges = ['MV2', 'MV2', 'MV5', 'MV6', 'MV7', 'MV8', 'MVA', 'MVC', 'MP4', 'MP4', 'MP4', 'MP4', 'MV2', 'MV5', 'MV7', 'MV8']
for i in range(16):
    col, row = i % 4, i // 4
    x = 82 + 106 * col
    y = 20 + 41 * row
    sel = (i == 1)
    th = quant(scene(kinds[i], 98, 27))
    if sel:
        d.rounded_rectangle((x - 3, y - 3, x + 100, y + 38), radius=3, fill=PAL[2])
    canvas.paste(th, (x + 1, y))
    d.rectangle((x + 1, y, x + 98, y + 26), outline=PAL[6] if not sel else PAL[4])
    # badge: small chip in the corner of the picture
    d.rectangle((x + 2, y + 1, x + 18, y + 8), fill=PAL[0])
    text(x + 3, y - 1, badges[i], 3, F8)
    text(x + 2, y + 28, names[i], 0 if sel else 5, FB if sel else F9)
# scroll bar: slim track and thumb
d.rectangle((W - 5, 16, W - 3, 181), fill=PAL[1])
d.rectangle((W - 5, 16, W - 3, 62), fill=PAL[2])
# info line: a quiet strip
d.rectangle((0, 183, W - 1, 196), fill=PAL[1])
text(6, 184, 'FLYHIGH.MV2', 4, FB)
text(150, 184, 'SCREEN 2', 5); text(300, 184, '4:29', 5); text(350, 184, '69.6M', 5)
text(W - 34, 184, '2/21', 2, FB)
# help bar: keycaps
keys = [(6, 'ENTER', '재생'), (110, 'TAB', '모드'), (214, 'BS', '위로'), (300, 'S', '설정'), (390, 'ESC', '끝내기')]
for x0, k, wd in keys:
    kw = len(k) * 6 + 6
    d.rounded_rectangle((x0, 199, x0 + kw, 210), radius=2, fill=PAL[1], outline=PAL[6])
    text(x0 + 3, 199, k, 4, FB)
    text(x0 + kw + 5, 199, wd, 5)

# the text was drawn anti-aliased: put the whole picture on the 16 colours (no dither on text)
arr = np.asarray(canvas, dtype=float)
d2 = ((arr[:, :, None, :] - P[None, None, :, :]) ** 2).sum(-1)
out = Image.fromarray(np.array(PAL, dtype=np.uint8)[d2.argmin(-1)])
out.save(sys.argv[1] if len(sys.argv) > 1 else 'mock7.png')
out.resize((1024, 768), Image.NEAREST).save((sys.argv[1] if len(sys.argv) > 1 else 'mock7.png').replace('.png', '_43.png'))
print('ok', len(set(map(tuple, np.asarray(out).reshape(-1, 3)))), 'colours')
