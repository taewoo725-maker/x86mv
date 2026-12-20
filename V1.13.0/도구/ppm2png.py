import sys
from PIL import Image
im=Image.open(sys.argv[1]); im.save(sys.argv[2]); im.resize((1024,768),Image.NEAREST).save(sys.argv[3])
