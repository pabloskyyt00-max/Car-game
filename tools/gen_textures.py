"""Texturas procedurales propias (sin material de terceros)."""
import numpy as np, os, glob
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/assets/tex/'; rng=np.random.default_rng(3)
def spec(n,beta,lo=0,hi=1e9,seed=0):
    g=np.random.default_rng(seed).normal(size=(n,n)); f=np.hypot(np.fft.fftfreq(n)[:,None],np.fft.fftfreq(n)[None])*n; f[0,0]=1
    o=np.real(np.fft.ifft2(np.fft.fft2(g)*f**(-beta)*((f>=lo)&(f<=hi)))); return (o-o.mean())/o.std()
def cells(n,k,seed=0,jit=True):
    r=np.random.default_rng(seed); p=r.uniform(0,n,(k,2)); g=np.stack(np.meshgrid(np.arange(n),np.arange(n),indexing='ij'),-1).reshape(-1,2)+.5
    d,i=cKDTree(p,boxsize=n).query(g,k=2,workers=-1); return d[:,0].reshape(n,n),d[:,1].reshape(n,n),i[:,0].reshape(n,n)
def normal(h,s):
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*s; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*s; q=np.sqrt(dx*dx+dy*dy+1); return np.stack([-dx/q,dy/q,1/q],-1)*.5+.5
def save(name,a):
    a=np.clip(a,0,1); Image.fromarray((a*255+.5).astype(np.uint8)).save(R+name)
rgb=lambda g,c: np.stack([g*c[0],g*c[1],g*c[2]],-1)
n=1024
# asfalto: árido + betún. alfa = rugosidad, canal de altura en la normal (alfa)
d1,d2,i=cells(n,42000,1); tone=np.random.default_rng(2).uniform(0,1,42000)[i]; st=np.clip((d2-d1)/2.6,0,1); big=spec(n,1.2,2,60,5)
h=st*(.5+.5*tone)+.06*spec(n,.2,seed=8); g=.17+.115*st*(tone**1.6)+.016*big+.012*spec(n,0,seed=6); pale=(tone>.93)*st*.16
alb=rgb(g,(1.0,.985,.96))+pale[...,None]; save('asphalt_a.png',np.dstack([alb,.70+.18*(1-st)+.05*spec(n,.5,seed=9)])); save('asphalt_n.png',np.dstack([normal(gaussian_filter(h,.7,mode='wrap'),1.5),np.clip(h/1.1,0,1)]))
# suelo de hierba
b=np.zeros((n,n)); hb=np.zeros((n,n)); im=Image.new('RGB',(n,n),(48,60,24)); dr=ImageDraw.Draw(im); hi=Image.new('L',(n,n),40); dh=ImageDraw.Draw(hi)
for q in range(52000):
    x,y=rng.uniform(0,n,2); a=rng.uniform(0,2*np.pi); L=rng.uniform(8,26); t=q/52000; v=.55+.6*t*rng.uniform(.7,1.15); dry=rng.random()<.16
    c=(int((122 if dry else 72)*v),int((112 if dry else 98)*v),int((58 if dry else 34)*v)); xx,yy=x+np.cos(a)*L,y+np.sin(a)*L
    for ox in ((0,n) if xx<0 else (0,-n) if xx>n else (0,)):
        for oy in ((0,n) if yy<0 else (0,-n) if yy>n else (0,)): dr.line([x+ox,y+oy,xx+ox,yy+oy],fill=c,width=2); dh.line([x+ox,y+oy,xx+ox,yy+oy],fill=int(60+190*t),width=2)
gr=np.asarray(im.filter(ImageFilter.GaussianBlur(.6)))/255.; hh=np.asarray(hi)/255.; gr=gr*(1+.10*spec(n,1.4,2,40,11)[...,None]); save('grass_a.png',gr); save('grass_n.png',normal(gaussian_filter(hh,.9,mode='wrap'),2.2))
# grava
d1,d2,i=cells(n,5200,21); tn=np.random.default_rng(22).uniform(0,1,(5200,3)); edge=np.clip((d2-d1)/7,0,1); dome=np.sqrt(np.clip(1-(d1/11)**2,0,1))*edge; ton=tn[i]
base=np.stack([.52+.2*(ton[...,0]-.5),.47+.19*(ton[...,0]-.5)+.02*(ton[...,1]-.5),.385+.17*(ton[...,0]-.5)-.03*(ton[...,2]-.5)],-1); save('gravel_a.png',base*(.35+.65*edge[...,None])*(1+.05*spec(n,.3,seed=4)[...,None])); save('gravel_n.png',normal(gaussian_filter(dome,1.1,mode='wrap'),7.))
# hormigón
m=spec(n,1.5,2,200,31); por=(spec(n,.1,60,400,32)>2.5); c=.60+.035*m+.012*spec(n,.2,seed=33)-.18*gaussian_filter(por.astype(float),.8,mode='wrap'); save('concrete_a.png',rgb(c,(1,.985,.95))); save('concrete_n.png',normal(gaussian_filter(m*.3-por*2.,1,mode='wrap'),.8))
# ruido general: r=fbm, g=fbm fino, b=celdas, a=ruido suave (nubes, manchas, charcos)
f1=spec(512,1.9,1,120,41); f2=spec(512,1.1,4,256,42); c1,c2,_=cells(512,900,43); f3=spec(512,2.6,1,20,44); nm=lambda q:(q-q.min())/(q.max()-q.min()); save('noise.png',np.dstack([nm(f1),nm(f2),np.clip(c1/16,0,1),nm(f3)]))
# copos de pintura metalizada
fl=np.random.default_rng(51).normal(size=(512,512,2))*.23; z=np.ones((512,512)); q=np.sqrt((fl**2).sum(-1)+1); save('flakes_n.png',np.stack([fl[...,0]/q,fl[...,1]/q,z/q],-1)*.5+.5)
# ondas de lluvia (4 fases en canales) y gotas sobre carrocería
rp=np.zeros((256,256,4)); yy,xx=np.mgrid[:256,:256]
for q in range(70):
    x,y,ph,ch=rng.uniform(0,256),rng.uniform(0,256),rng.random(),q%4; dx=(xx-x+128)%256-128; dy=(yy-y+128)%256-128; d=np.hypot(dx,dy); r_=ph*18; rp[...,ch]+=np.exp(-((d-r_)/1.6)**2)*(1-ph)*np.cos((d-r_)*1.2)
save('ripples.png',rp*.5+.5)
dp=np.zeros((512,512))
for q in range(1500):
    x,y,r_=rng.uniform(0,512),rng.uniform(0,512),rng.uniform(1.5,6.5)**1.0; X0,Y0=int(x),int(y); w=9; ix=(np.arange(X0-w,X0+w+1))%512; iy=(np.arange(Y0-w,Y0+w+1))%512; gx,gy=np.meshgrid(np.arange(-w,w+1)-(x-X0),np.arange(-w,w+1)-(y-Y0)); v=np.sqrt(np.clip(1-(gx**2+gy**2)/r_**2,0,1))*r_/6.5; dp[np.ix_(iy,ix)]=np.maximum(dp[np.ix_(iy,ix)],v)
save('drops_n.png',np.dstack([normal(dp,5.),dp>0.05]))
# valla metálica
f=np.zeros((256,256)); u=(xx+yy)%64; v=(xx-yy)%64; f=np.maximum(np.exp(-((np.minimum(u,64-u))/2.3)**2),np.exp(-((np.minimum(v,64-v))/2.3)**2)); save('fence.png',np.dstack([np.full((256,256,3),.62),f]))
# ---- rótulos ----
def font(sz,bold=True):
    for p in ('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf','/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf'):
        if os.path.exists(p): return ImageFont.truetype(p,sz)
    return ImageFont.load_default(sz)
def txt(d,box,s,fill,maxh=.62,skew=False):
    x0,y0,x1,y1=box; sz=int((y1-y0)*maxh)
    while True:
        b=d.textbbox((0,0),s,font=font(sz)); 
        if b[2]-b[0]<(x1-x0)*.88 or sz<8: break
        sz-=2
    d.text(((x0+x1-b[2]-b[0])/2,(y0+y1-b[3]-b[1])/2),s,font=font(sz),fill=fill)
ADS=[('ORVANT LUBRICANTES',(18,60,140),(255,255,255)),('KESTRA',(230,60,30),(255,255,255)),('TARVOS',(16,16,18),(230,190,110)),('NEUMÁTICOS DORAL',(250,200,0),(20,20,20)),('BRISA ENERGÍA',(0,130,90),(255,255,255)),('HALCYON AUDIO',(245,245,245),(30,30,30)),('VALDORIA',(140,20,40),(255,255,255)),('MONTIEL BANCA',(20,40,60),(140,210,230))]
im=Image.new('RGB',(1024,1024)); d=ImageDraw.Draw(im)
for q,(s,bg,fg) in enumerate(ADS): d.rectangle([0,q*128,1024,q*128+127],fill=bg); d.rectangle([0,q*128+116,1024,q*128+122],fill=fg); txt(d,(0,q*128,1024,q*128+116),s,fg)
im.save(R+'adboard.png')
# el pórtico de salida de cada circuito lo rotula gen_circuits.py
im=Image.new('RGB',(2048,192),(235,75,35)); d=ImageDraw.Draw(im); txt(d,(0,0,2048,192),'TARVOS   •   KESTRA   •   DORAL',(255,255,255),.55); im.save(R+'adbridge.png')
im=Image.new('RGB',(1024,512),(20,22,26)); d=ImageDraw.Draw(im)
for q in range(8): c=[(235,75,35),(30,90,180),(240,190,20),(20,140,100),(150,30,60),(230,230,230),(110,60,160),(60,180,210)][q]; d.rectangle([0,q*64,40,q*64+63],fill=c); d.rectangle([984,q*64,1024,q*64+63],fill=c); txt(d,(40,q*64,984,q*64+64),['ESCUDERÍA SOLANO','DELTA NORTE','KESTRA RACING','BRISA MOTORSPORT','GRANATE SPORT','AZOR COMPETICIÓN','VIOLA CORSE','LITORAL GT'][q],(240,240,240),.66)
im.save(R+'pitsign.png')
im=Image.new('RGB',(768,512),(250,250,250)); d=ImageDraw.Draw(im)
for q,s in enumerate(('150','100','50')): d.rectangle([q*256+8,8,q*256+247,503],outline=(20,20,20),width=10); txt(d,(q*256+14,120,q*256+242,392),s,(15,15,15),.9)
im.save(R+'distance.png')
# hojas: racimos con alfa (frondosa y conífera)
def leaves(name,kind):
    S=512; im=Image.new('RGBA',(S*2,S*2),(0,0,0,0)); d=ImageDraw.Draw(im); r=np.random.default_rng(61+kind)
    if kind==0:
        for q in range(230):
            a=r.uniform(0,2*np.pi); rad=S*.86*np.sqrt(r.random()); x,y=S+np.cos(a)*rad,S+np.sin(a)*rad; t=a+r.normal(0,.7); L=r.uniform(60,105); w=L*.33; v=r.uniform(.55,1.15); c=(int(70*v),int(98*v),int(32*v),255)
            ax=np.array([np.cos(t),np.sin(t)]); px=np.array([-ax[1],ax[0]]); o=np.array([x,y]); pts=[tuple(o+ax*L*u+px*w*np.sin(np.pi*u**.8)*sg) for sg,us in ((1,np.linspace(0,1,9)),(-1,np.linspace(1,0,9))) for u in us]; d.polygon(pts,fill=c); d.line([tuple(o),tuple(o+ax*L)],fill=(int(110*v),int(130*v),int(60*v),255),width=3)
    else:
        d.line([S,2*S,S,60],fill=(70,52,36,255),width=16)
        for q in range(26):
            y=2*S-60-q*(2*S-160)/26; L=S*.9*(1-(q/27)**1.4)+40
            for sg in (-1,1):
                x1,y1=S+sg*L,y-L*.35; d.line([S,y,x1,y1],fill=(66,52,36,255),width=6); m=int(L/5)
                for g in range(m):
                    t=g/m; bx,by=S+sg*L*t,y-L*.35*t; nl=46*(1-t*.5); v=r.uniform(.6,1.15); c=(int(44*v),int(74*v),int(42*v),255)
                    for s2 in (-1,1): d.line([bx,by,bx+sg*nl*.55,by+s2*nl*.8],fill=c,width=5)
    im=im.resize((S,S),Image.LANCZOS); a=np.asarray(im).astype(float); al=a[...,3:]/255; col=a[...,:3].reshape(-1,3)[(al>.5).reshape(-1)].mean(0)
    out=np.where(al>.02,a[...,:3],col); Image.fromarray(np.dstack([out,a[...,3]]).astype(np.uint8)).save(R+name)
leaves('leaf_broad.png',0); leaves('leaf_pine.png',1)
b=spec(256,1.0,3,128,71); ys,xs=np.mgrid[:256,:256]; rid=np.abs(np.sin(xs/256*2*np.pi*9+spec(256,1.6,1,12,72)*1.4)); g=.16+.17*rid+.03*b; save('bark_a.png',rgb(g,(1,.84,.68)))
# briznas de hierba
im=Image.new('RGBA',(512,512),(0,0,0,0)); d=ImageDraw.Draw(im); r=np.random.default_rng(81)
for q in range(95):
    x=r.uniform(60,452); L=r.uniform(200,490); lean=r.normal(0,70); v=r.uniform(.6,1.2); dry=r.random()<.18; c=(int((140 if dry else 78)*v),int((128 if dry else 104)*v),int((70 if dry else 38)*v),255); w=r.uniform(5,10); t=np.linspace(0,1,8); cxs=x+lean*t**2; cys=512-L*t; ww=w*(1-t)**.7; d.polygon([(a-b_,c_) for a,b_,c_ in zip(cxs,ww,cys)]+[(a+b_,c_) for a,b_,c_ in list(zip(cxs,ww,cys))[::-1]],fill=c)
a=np.asarray(im).astype(float); al=a[...,3:]/255; out=np.where(al>.02,a[...,:3],np.array([80,100,40])); Image.fromarray(np.dstack([out,a[...,3]]).astype(np.uint8)).save(R+'grass_blade.png')
# humo
yy,xx=np.mgrid[:256,:256]; rr=np.hypot(xx-128,yy-128)/128; s=np.clip(1-rr,0,1)**1.3*np.clip(.75+.28*spec(256,1.7,2,60,91),0,1.2); save('smoke.png',np.dstack([np.ones((256,256,3)),np.clip(s,0,1)]))
print(sorted(os.listdir(R)))
