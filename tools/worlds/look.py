"""look.py OUT PICTURE...   lay pictures side by side for judging"""
import sys
from PIL import Image
f=sys.argv[2:]; n=len(f); c=1 if n==1 else 2; W=Image.new('RGB',(1840,(n+c-1)//c*(1390//(1 if n==1 else 2))))
for i,q in enumerate(f):
    im=Image.open(q).convert('RGB'); bw,bh=(1840,1390) if n==1 else (917,690); k=min(bw/im.width,bh/im.height); W.paste(im.resize((int(im.width*k),int(im.height*k))),(i%c*922,i//c*695))
W.save(sys.argv[1])
