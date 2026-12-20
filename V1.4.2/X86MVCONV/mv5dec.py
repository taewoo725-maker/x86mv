#!/usr/bin/env python3
# MV5 프레임 -> RGB (검증용)
import sys, numpy as np
from PIL import Image
LV=np.array([0,36,73,109,146,182,219,255],dtype=np.uint8)
FRM5=0x7400
def frame_rgb(fr):
    v=np.frombuffer(fr[:24576],dtype=np.uint8).reshape(192,128)
    px=np.empty((192,256),dtype=np.uint8); px[:,0::2]=v>>4; px[:,1::2]=v&15
    pal=np.zeros((16,3),dtype=np.uint8)
    for i in range(16):
        b0=fr[0x6000+i*2]; b1=fr[0x6000+i*2+1]
        pal[i]=[LV[b0>>4],LV[b1&7],LV[b0&15]]
    return pal[px]
def read(path,n):
    with open(path,'rb') as f:
        f.seek(0x4000+n*FRM5); return f.read(FRM5)
if __name__=='__main__':
    path,n,out=sys.argv[1],int(sys.argv[2]),sys.argv[3]
    Image.fromarray(frame_rgb(read(path,n))).resize((768,576),Image.NEAREST).save(out)
