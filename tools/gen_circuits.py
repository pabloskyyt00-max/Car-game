"""Resumen de los circuitos para los menús (data/circuits.json) y rótulo del pórtico de salida de cada uno (assets/tex/gantry_<id>.png)."""
import json,glob,os
from PIL import Image,ImageDraw,ImageFont
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); ORDER=['valdoria','kurohane','montebravo','puerto','sierra','desierto','landas']
ACC=dict(valdoria=(235,75,35),kurohane=(225,90,135),montebravo=(40,140,80),puerto=(200,30,40),sierra=(60,140,215),desierto=(225,150,40),landas=(50,120,110))
F=next((p for p in glob.glob('/usr/share/fonts/**/*.ttf',recursive=True) if 'Bold' in p and 'Sans' in p and 'Oblique' not in p and 'Mono' not in p),None)
out=[]
for i in ORDER:
    d=json.load(open(f'{R}/data/tracks/{i}.json')); f=json.load(open(f'{R}/data/tracks/{i}.def.json')); k=max(1,round(24/d['step']))
    out.append(dict(id=i,name=d['name'],type=d['type'],desc=f.get('desc') or 'El circuito de casa: una recta larga, curvas enlazadas y un final muy rápido. Ideal para aprender y para medir los coches.',length=d['length'],corners=len(d['corners']),climb=round(max(d['y'])-min(d['y']),1),width=[round(2*min(d['half_width']),1),round(2*max(d['half_width']),1)],ref=d['theoretical'],start=round(d['start_s']/d['step']/k),pts=[[round(x),round(z)] for x,z in zip(d['x'][::k],d['z'][::k])]))
    im=Image.new('RGB',(2048,192),(14,15,18)); D=ImageDraw.Draw(im); D.rectangle([0,168,2048,180],fill=ACC[i]); t=d['name'].upper(); s=100
    while True:
        ft=ImageFont.truetype(F,s) if F else ImageFont.load_default(s); b=D.textbbox((0,0),t,font=ft)
        if b[2]-b[0]<1460: break
        s-=2
    D.text(((2048-b[2]-b[0])/2,(168-b[3]-b[1])/2),t,font=ft,fill=(255,255,255))
    for a in (0,1808):
        for q in range(8):
            for w in range(6): D.rectangle([a+q*30,w*28,a+q*30+29,w*28+27],fill=(245,245,245) if (q+w)%2 else (12,12,12))
    im.save(f'{R}/assets/tex/gantry_{i}.png',optimize=True)
json.dump(out,open(f'{R}/data/circuits.json','w'),ensure_ascii=False,separators=(',',':')); print(len(out),'circuitos',[(o['id'],o['length'],o['corners'],o['climb']) for o in out])
