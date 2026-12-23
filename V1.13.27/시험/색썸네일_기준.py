# 카트리지 색 썸네일 기준 계산: py 색썸네일_기준.py 영상.mv2 나올그림.png  (약속: ..\카트리지_색썸네일_약속.md)
import sys, os
import numpy as np
from PIL import Image
# X86MV 목록 화면의 색표 (R, G, B 0~7). 13번은 목록 보기에서 갈색
PAL = [(0,1,2),(7,7,7),(2,5,7),(7,5,0),(1,2,3),(4,5,6),(2,3,4),(6,2,2),(7,4,1),(2,5,2),(1,4,3),(4,2,6),(7,5,4),(3,2,1),(1,1,3),(6,6,7)]
U = np.array(PAL) / 7 * 255
W = np.array([.30, .59, .11])

def mv2(fn, pos=32):
    n = (os.path.getsize(fn) - 0x4000) // 16384
    with open(fn, 'rb') as f:
        f.seek(0x4000 + (n * pos // 256) * 16384)
        d = np.frombuffer(f.read(16384), np.uint8)
    p = np.unpackbits(d[:6144].reshape(768, 8, 1), axis=2)
    c = d[6144:12288].reshape(768, 8, 1)
    P = np.zeros((16, 3))
    for i in range(1, 16):
        a, g = d[0x3000 + 2 * i - 2], d[0x3001 + 2 * i - 2]
        P[i] = [a >> 4 & 7, g & 7, a & 7]
    k = np.where(p, c >> 4, c & 15)
    return (P / 7 * 255)[k].reshape(24, 32, 8, 8, 3).transpose(0, 2, 1, 3, 4).reshape(192, 256, 3)

def thumb(im, w=192, h=54, U=U):
    c = np.stack([np.asarray(Image.fromarray(im[:, :, k].astype(np.float32)).resize((w, h), Image.BOX)) for k in range(3)], -1)
    y = c @ W
    lo, hi = np.percentile(y, 2), np.percentile(y, 98)
    g = 255 / max(hi - lo, 40)
    y2 = np.clip((y - lo) * g, 0, 255)
    s = np.minimum(1, .35 + y2 / 110)
    a = np.clip(y2[..., None] + (c - y[..., None]) * min(g, 1.6) * s[..., None], 0, 255)
    o = np.zeros((h, w), np.uint8)
    er = np.zeros((h + 1, w + 2, 3))
    for j in range(h):
        for i in range(w):
            v = np.clip(a[j, i] + np.clip(er[j, i + 1], -28, 28), 0, 255)
            k = (((U - v) ** 2) * W).sum(1).argmin()
            o[j, i] = k
            e = (v - U[k]) * .6
            er[j, i + 2] += e * 7 / 16
            er[j + 1, i] += e * 3 / 16
            er[j + 1, i + 1] += e * 5 / 16
            er[j + 1, i + 2] += e / 16
    return o

if __name__ == '__main__':
    o = thumb(mv2(sys.argv[1]))
    if sys.argv[2].endswith('.bin'):
        (o[:, ::2] << 4 | o[:, 1::2]).tofile(sys.argv[2])
    else:
        Image.fromarray(U[o].astype(np.uint8)).resize((768, 432), Image.NEAREST).save(sys.argv[2])
