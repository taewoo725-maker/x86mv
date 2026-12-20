import sys
from PIL import Image
letter,fn,out=sys.argv[1:4]; scale=int(sys.argv[4]) if len(sys.argv)>4 else 2
d=open(fn,'rb').read()
RB=128 if letter in '56' else 256
pic=d[:RB*212]; pal=d[RB*212:RB*212+32]
def c3(v): return v*255//7
P=[(c3((pal[2*i]>>4)&7),c3(pal[2*i+1]&7),c3(pal[2*i]&7)) for i in range(16)]
if letter=='6':
    W=512; P=P[:4]
elif letter in '57': W=512 if letter=='7' else 256
else: W=256
im=Image.new('RGB',(W,212))
px=im.load()
for y in range(212):
    row=pic[y*RB:(y+1)*RB] if letter in '56' else pic[y*RB:(y+1)*RB]
    if letter=='6':
        for x in range(512):
            px[x,y]=P[(row[x>>2]>>(6-2*(x&3)))&3]
    elif letter in '57':
        for x in range(W):
            b=row[x>>1]; v=(b>>4) if x%2==0 else b&15
            px[x,y]=P[v]
    elif letter=='8':
        for x in range(256):
            b=row[x]; g=(b>>5)&7; r=(b>>2)&7; bl=b&3
            px[x,y]=(r*255//7,g*255//7,bl*255//3)
    else:
        for x0 in range(0,256,4):
            g=row[x0:x0+4]
            K=(g[0]&7)|((g[1]&7)<<3); J=(g[2]&7)|((g[3]&7)<<3)
            if K>31: K-=64
            if J>31: J-=64
            for i in range(4):
                if letter=='C': Y=g[i]>>3
                else: Y=(g[i]>>4)*2
                r=max(0,min(31,Y+J)); gg=max(0,min(31,Y+K)); b=max(0,min(31,(5*Y-2*J-K)//4))
                px[x0+i,y]=(r*255//31,gg*255//31,b*255//31)
im=im.resize((W*scale if W==256 else W, 212*scale),Image.NEAREST) if W==256 else im.resize((W,212*2),Image.NEAREST)
im.save(out)
