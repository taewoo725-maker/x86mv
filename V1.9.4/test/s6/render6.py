import sys
from PIL import Image
v=open(sys.argv[1],'rb').read(); pal=open(sys.argv[2],'rb').read()
def rgb(i):
    r=(pal[i*2]>>4)&7;b=pal[i*2]&7;g=pal[i*2+1]&7
    return (r*255//7,g*255//7,b*255//7)
cols=[rgb(i) for i in range(4)]
img=Image.new('RGB',(512,212)); px=img.load()
for y in range(212):
    for bx in range(128):
        b=v[y*128+bx]
        for k in range(4):
            px[bx*4+k,y]=cols[(b>>(6-2*k))&3]
img.resize((1024,848),Image.NEAREST).save(sys.argv[3])
