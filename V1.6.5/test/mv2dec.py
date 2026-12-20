#!/usr/bin/env python3
# MV2 프레임 -> PNG (검증용), 원본과 비교
import sys, numpy as np
from PIL import Image
LV=np.array([0,36,73,109,146,182,219,255],dtype=np.uint8)
def frame_rgb(fr):
    pat=np.frombuffer(fr[0:6144],dtype=np.uint8).reshape(24,32,8)
    col=np.frombuffer(fr[0x1800:0x3000],dtype=np.uint8).reshape(24,32,8)
    pal=np.zeros((16,3),dtype=np.uint8)
    for i in range(1,16):
        b0=fr[0x3000+(i-1)*2]; b1=fr[0x3000+(i-1)*2+1]
        pal[i]=[LV[b0>>4],LV[b1&7],LV[b0&15]]
    bits=((pat[:,:,:,None]>>(7-np.arange(8)))&1).astype(bool)   # ty,tx,line,x
    fg=(col>>4)[:,:,:,None]; bg=(col&15)[:,:,:,None]
    idx=np.where(bits,fg,bg)                                    # ty,tx,line,x
    idx=idx.transpose(0,2,1,3).reshape(192,256)
    return pal[idx]
def read(path,n):
    with open(path,'rb') as f:
        f.seek(0x4000+n*16384); return f.read(16384)
if __name__=='__main__':
    path,n,out=sys.argv[1],int(sys.argv[2]),sys.argv[3]
    Image.fromarray(frame_rgb(read(path,n))).resize((768,576),Image.NEAREST).save(out)
