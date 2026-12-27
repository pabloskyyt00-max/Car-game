import sys
from PIL import Image
# lam.py salida prefijo ancho nombres…
o,p,w,*n=sys.argv[1:]; w=int(w); I=[Image.open(p+x+'.png').convert('RGB') for x in n]; I=[i.resize((w,i.height*w//i.width)) for i in I]; h=max(i.height for i in I); c=2; r=(len(I)+1)//2
W=Image.new('RGB',(w*c,h*r))
for k,i in enumerate(I): W.paste(i,((k%c)*w,(k//c)*h))
W.save(o)
