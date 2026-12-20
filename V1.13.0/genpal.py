import sys
P=[(0,1,2),(7,7,7),(2,5,7),(7,5,0),(1,2,3),(4,5,6),(2,3,4),(6,2,2),(7,4,1),(2,5,2),(1,4,3),(4,2,6),(7,5,4),(3,2,1),(2,2,5),(6,6,7)]
d=sys.argv[1]
a="; V1.13.0 palette (R<<4|B, G): 0 page, 1 text, 2 blue, 3 yellow, 4 panel, 5 light grey, 6 mid grey, 7 red, 8 orange, 9 green, 10 teal, 11 purple, 12 skin, 13 brown, 14 deep blue, 15 pale sky\n"
a+="".join("        defb    %02Xh,%02Xh\n"%((r<<4)|b,g) for r,g,b in P)
open(d+"/s6pal.inc","w").write(a)
b="; the same colours as R,G,B (3 bits each) for the nearest colour search of the thumbnails\n"
b+="".join("        defb    %d,%d,%d\n"%(r,g,b_) for r,g,b_ in P)
open(d+"/thpal.inc","w").write(b)