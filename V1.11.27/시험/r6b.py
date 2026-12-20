import sys
from PIL import Image
n=sys.argv[1]; d=open(n+'.bin','rb').read(); pal=d[128*212:128*212+12]
sc=int(sys.argv[2]) if len(sys.argv)>2 else 2
print('palette',list(pal))
col=[tuple(p*255//7 for p in pal[i*3:i*3+3]) for i in range(4)]
img=Image.new('RGB',(512,212)); px=img.load()
for y in range(212):
    for x in range(512): px[x,y]=col[(d[y*128+x//4]>>(6-2*(x%4)))&3]
img.resize((512*sc,212*sc),Image.NEAREST).save(n+'.png')
