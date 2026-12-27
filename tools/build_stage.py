"""Generador de tramos de rally: carreteras abiertas (de salida a meta) de tierra, asfalto o nieve, cada una con su semilla.
Escribe data/rally/<tramo>.stage.bin (cabecera JSON + arrays, comprimido) y el índice data/rally/tramos.json.
La malla la levanta el juego al cargar (track/stage.gd): aquí solo van los números, así que un tramo pesa unos cientos de kB.
Uso: python build_stage.py [id…]"""
import numpy as np, json, sys, os, gzip
from scipy.interpolate import CubicSpline
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter1d, minimum_filter1d, map_coordinates
from scipy.optimize import lsq_linear
import scipy.sparse as sp
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT=f'{ROOT}/data/rally'
ASF,TIE,NIE=0,6,7                                                  # los mismos números que vehicle/surfaces.gd
DS=2.0; SEA=-2.2
D=np.array([0,.35,.8,1.3,2.0,3.0,4.4,6.5,9.5])                     # columnas de la cuneta (m desde el borde)
NC=len(D)
# grado: radio, ángulo
G={'H':((11,14),(150,184)),1:((14.5,19),(80,128)),2:((20,30),(55,118)),3:((32,48),(45,105)),4:((52,75),(35,85)),5:((85,130),(24,66)),6:((150,260),(14,42))}
PROF=dict(llano=[0,-.02,-.05,-.06,-.04,.02,.08,.12,.15],cuneta=[0,-.05,-.27,-.33,-.12,.12,.34,.55,.8],talud=[0,0,.02,.22,.85,1.8,2.8,3.8,4.7],
          terraplen=[0,-.02,-.06,-.22,-.85,-1.8,-3.1,-4.9,-7.0],nieve=[0,.06,.34,.60,.66,.55,.45,.42,.45])
R={}
R['olivares']=dict(name='Rally de los Olivares',place='Comarca de Albarda',surf='tierra',cat=0,
  text='Pistas de tierra seca entre olivos y muros de piedra. Polvo, polvo y más polvo.',
  theme=dict(grass=[1.42,1.20,.72],dry=.95,sand=.42,rock=[1.25,.98,.72],broad=[.74,.84,.66],pine=[.9,.95,.75],pines=-1.2,mount=.55,trees=.55,relief=9.,dirt=[.60,.41,.25],dust=[.74,.60,.43],walls=.5,houses=5,rocks=1.),
  stages=[('cortijo','Cortijo Viejo',101,3700,dict(w={'H':.2,1:.6,2:1.2,3:2,4:2.4,5:2,6:1.2},st=(15,150),link=.28,climb=.012,rel=1.0,jumps=2)),
          ('loma','Loma Quemada',208,4500,dict(w={'H':.4,1:1,2:1.6,3:2,4:2,5:1.4,6:.8},st=(10,120),link=.36,climb=.03,rel=1.3,jumps=3)),
          ('rambla','Rambla Honda',304,4100,dict(w={'H':.3,1:.8,2:1.3,3:1.6,4:2.2,5:2.2,6:1.6},st=(20,190),link=.25,climb=-.02,rel=1.1,jumps=3))])
R['robledal']=dict(name='Rally del Robledal',place='Bosques de Tresfuentes',surf='tierra',cat=0,
  text='Tierra oscura bajo los árboles, rápida y con saltos. Si llueve, barro.',
  theme=dict(grass=[.82,1.0,.70],dry=.0,rock=[.9,.9,.85],broad=[.78,.98,.58],pine=[.82,1.0,.78],pines=.1,mount=.5,trees=2.6,relief=11.,dirt=[.34,.245,.165],dust=[.50,.41,.31],walls=.0,houses=2,rocks=.4),
  stages=[('umbria','Umbría Larga',412,4600,dict(w={'H':.1,1:.4,2:1,3:1.8,4:2.6,5:2.8,6:2.2},st=(20,200),link=.30,climb=.01,rel=1.2,jumps=4)),
          ('aserradero','El Aserradero',521,3900,dict(w={'H':.5,1:1.2,2:1.7,3:2,4:1.8,5:1.2,6:.7},st=(10,110),link=.40,climb=-.02,rel=1.3,jumps=2)),
          ('saltos','Los Saltos',633,4300,dict(w={'H':.1,1:.4,2:.9,3:1.4,4:2.2,5:3,6:3},st=(40,230),link=.18,climb=.0,rel=1.5,jumps=8))])
R['acantilados']=dict(name='Rally de los Acantilados',place='Costa de Arés',surf='asfalto',cat=1,
  text='Asfalto estrecho colgado sobre el mar. El guardarraíl está a medio metro.',
  theme=dict(grass=[1.12,1.10,.72],dry=.45,sand=.12,rock=[1.12,1.0,.86],broad=[.82,.92,.62],pine=[.86,1.0,.72],pines=.3,mount=.7,trees=.9,relief=12.,dirt=[.52,.42,.30],dust=[.7,.62,.5],walls=.35,houses=6,rocks=.8,sea=1),
  stages=[('cala','Cala Escondida',715,4200,dict(w={'H':.3,1:1,2:1.8,3:2.4,4:2.2,5:1.4,6:.8},st=(8,120),link=.42,climb=.006,rel=1.0,jumps=0)),
          ('faro','Faro Roto',822,4900,dict(w={'H':.2,1:.7,2:1.4,3:2.2,4:2.6,5:2.0,6:1.4},st=(15,170),link=.34,climb=-.004,rel=1.0,jumps=1)),
          ('cornisa','La Cornisa',931,4000,dict(w={'H':.6,1:1.4,2:2,3:2.2,4:1.6,5:1,6:.5},st=(6,90),link=.48,climb=.02,rel=1.1,jumps=0))])
R['sarran']=dict(name='Rally Altos de Sarrán',place='Cordillera de Sarrán',surf='asfalto',cat=1,
  text='Puertos de montaña con horquillas encadenadas. En la Garganta se acaba el asfalto a mitad de tramo.',
  theme=dict(grass=[.84,.96,.80],dry=.12,rock=[1.0,1.0,1.02],broad=[.84,.92,.66],pine=[.74,.96,.84],pines=.9,mount=1.8,snow=.55,trees=1.7,relief=20.,dirt=[.40,.33,.26],dust=[.56,.50,.43],walls=.45,houses=3,rocks=1.3),
  stages=[('revueltas','Las Veinte Revueltas',1040,5200,dict(w={'H':3.2,1:1.8,2:1.8,3:1.8,4:1.2,5:.8,6:.4},st=(35,190),link=.12,climb=.066,rel=.6,jumps=0,zig=1)),
          ('collado','Collado del Viento',1127,4800,dict(w={'H':.7,1:1.1,2:1.6,3:2.2,4:2.2,5:1.8,6:1.2},st=(12,180),link=.30,climb=-.045,rel=1.0,jumps=1)),
          ('garganta','Garganta Negra',1255,4700,dict(w={'H':.8,1:1.3,2:1.8,3:2,4:1.8,5:1.3,6:.8},st=(10,130),link=.36,climb=.03,rel=1.1,jumps=2,mix=(.42,.80)))])
R['korvanda']=dict(name='Rally Blanco de Korvanda',place='Norte de Korvanda',surf='nieve',cat=2,
  text='Nieve prensada entre muros de nieve. Sin clavos no hay nada que hacer.',
  theme=dict(grass=[.8,.9,.8],dry=.0,rock=[.9,.95,1.0],broad=[.9,.9,.95],pine=[.62,.80,.78],pines=1.6,mount=.9,snow=1.,trees=2.2,relief=9.,dirt=[.80,.84,.90],dust=[.93,.95,.99],walls=.0,houses=2,rocks=.2,white=1.),
  stages=[('lago','Lago Helado',1366,4400,dict(w={'H':.1,1:.4,2:1,3:1.8,4:2.6,5:2.8,6:2},st=(25,220),link=.24,climb=.0,rel=.7,jumps=1)),
          ('mudo','Bosque Mudo',1471,4600,dict(w={'H':.2,1:.7,2:1.3,3:2,4:2.4,5:2.2,6:1.5},st=(15,160),link=.34,climb=.012,rel=1.0,jumps=3)),
          ('lobo','Paso del Lobo',1583,4200,dict(w={'H':1.2,1:1.2,2:1.5,3:1.9,4:1.9,5:1.5,6:.9},st=(12,140),link=.28,climb=.04,rel=.9,jumps=1))])

g1=lambda a,s: gaussian_filter1d(a,s,mode='nearest',axis=0)
def noise1(n,lam,rng):                                             # ruido suave de longitud de onda lam (en puntos)
    a=g1(rng.normal(size=n+int(8*lam)),lam)[int(4*lam):int(4*lam)+n]; return (a-a.mean())/(a.std()+1e-9)

# ---------- eje: rectas y curvas al azar, sin cruzarse consigo mismo ----------
def path(rng,length,st):
    ks=list(st['w']); w=np.array([st['w'][q] for q in ks],float); w/=w.sum()
    P=[np.zeros((1,2))]; SS=[np.zeros(1)]; TH=[0.]; S=[0.]; feats=[]; fail=0; run=0
    def lay(th,p,kind):
        if kind[0]=='r': n=max(1,int(round(kind[1]/4))); t=np.full(n,th); return t,th,kind[1]
        ang,Rr=kind[1],kind[2]; L=abs(ang)*Rr; n=max(2,int(round(L/4))); t=th+ang*(np.arange(n)+.5)/n; return t,th+ang,L
    feats=[('r',95.)]; t,th,L=lay(0.,None,feats[0]); q=np.cumsum(np.c_[np.cos(t),np.sin(t)]*L/len(t),0); P.append(q); SS.append(np.linspace(0,L,len(t)+1)[1:]); TH.append(th); S.append(L)
    lastgrade=6
    while S[-1]<length+260:
        ok=False
        for _ in range(24):
            f=[]
            if feats[-1][0]=='c' and rng.random()>st['link']: f.append(('r',float(st['st'][0]+(st['st'][1]-st['st'][0])*rng.random()**1.7)))
            g=ks[rng.choice(len(ks),p=w)]; (r0,r1),(a0,a1)=G[g]; ang=np.radians(rng.uniform(a0,a1)); Rr=rng.uniform(r0,r1); sg=1 if rng.random()<.5 else -1
            th=TH[-1]
            if st.get('zig') and rng.random()<.8:                  # puerto en zigzag: ladera de lado a lado y horquilla
                far_=abs(th)>np.radians(62); g='H' if far_ else (2 if rng.random()<.5 else 3); (r0,r1),(a0,a1)=G[g]; ang=np.radians(rng.uniform(a0,a1)); Rr=rng.uniform(r0,r1); sg=-np.sign(th) if far_ else (np.sign(th) or 1)
                if f and far_: f=[('r',float(rng.uniform(*st['st'])))]
            if feats[-1][0]=='c' and not st.get('zig') and np.sign(feats[-1][1])==sg and rng.random()<.65: sg=-sg      # casi siempre se alternan
            if abs(th+sg*ang)>np.radians(112): sg=-sg
            if abs(th+sg*ang)>np.radians(112): continue
            f.append(('c',sg*ang,Rr,g))
            p=P[-1][-1]; ss=S[-1]; pts=[]; sss=[]; th2=th
            for k_ in f:
                t,th2,L=lay(th2,p,k_); q=p+np.cumsum(np.c_[np.cos(t),np.sin(t)]*L/len(t),0); pts.append(q); sss.append(ss+np.linspace(0,L,len(t)+1)[1:]); p=q[-1]; ss+=L
            A=np.concatenate(P); B=np.concatenate(pts); sa=np.concatenate(SS); sb=np.concatenate(sss)
            d=np.hypot(A[:,None,0]-B[None,:,0],A[:,None,1]-B[None,:,1]); ds=sb[None]-sa[:,None]
            if (d<np.where(ds<70,-1,np.where(ds<340,23.,64.))).any(): continue
            for q,s_ in zip(pts,sss): P.append(q); SS.append(s_); S.append(s_[-1])
            TH+= [th]*(len(f)-1)+[th2]; feats+=f; ok=True; break
        if not ok:
            fail+=1; n=min(len(feats)-1,2+rng.integers(1,7)); del P[-n:],SS[-n:],TH[-n:],S[-n:],feats[-n:]
            if fail>4000: raise RuntimeError('sin salida')
    k=[]
    for f in feats:
        if f[0]=='r': k.append(np.zeros(int(round(f[1]/.5))))
        else: n=int(round(abs(f[1])*f[2]/.5)); k.append(np.full(n,f[1]/n))
    k=np.concatenate(k); k=gaussian_filter1d(k,11,mode='nearest')
    th=np.cumsum(k)-k/2; return np.cumsum(np.cos(th)*.5),np.cumsum(np.sin(th)*.5),feats

from numpy.fft import fft2,ifft2
def noise2(n,scale,seed,beta=2.):
    g=np.random.default_rng(seed).normal(size=(n,n)); fx=np.fft.fftfreq(n)[:,None]; fy=np.fft.fftfreq(n)[None]; f_=np.hypot(fx,fy); f_[0,0]=1; o=np.real(ifft2(fft2(g)*f_**(-beta)*(f_>1/scale))); return (o-o.mean())/o.std()

def build(rid,ra,sid,name,seed,length,st):
    rng=np.random.default_rng(seed); TH=ra['theme']; kind=ra['surf']; white=kind=='nieve'
    x,z,feats=path(rng,length,st)
    x-=(x.max()+x.min())/2; z-=(z.max()+z.min())/2
    s0=np.arange(len(x))*.5; N=int(length+255)//2; S=np.arange(N)*DS; LEN=N*DS
    cx,cz=CubicSpline(s0,x),CubicSpline(s0,z); X,Z=cx(S),cz(S); tx,tz=cx(S,1),cz(S,1); q=np.hypot(tx,tz); tx/=q; tz/=q; rx,rz=-tz,tx
    curv=(cx(S,1)*cz(S,2)-cz(S,1)*cx(S,2))/q**3
    START=60.; FIN=float(round(length+START)); 
    # --- superficie de cada punto
    base={'asfalto':ASF,'tierra':TIE,'nieve':NIE}[kind]; surf=np.full(N,base)
    if 'mix' in st: a,b=st['mix']; surf[(S>START+a*length)&(S<START+b*length)]=TIE
    # --- altura
    H=st['climb']*S+noise1(N,75,rng)*4.2*st['rel']+noise1(N,26,rng)*1.15*st['rel']+noise1(N,11,rng)*.22
    flat=np.clip(np.minimum((S-START)/60,1),0,1); 
    H=g1(H,5)
    # saltos y rasantes: en recta o curva muy abierta
    jumps=[]; cand=np.where((g1(np.abs(curv),12)<1/140.)&(S>START+200)&(S<FIN-160))[0]
    for _ in range(400):
        if len(jumps)>=st['jumps'] or len(cand)==0: break
        i=int(rng.choice(cand)); s=S[i]
        if any(abs(s-j)<230 for j,_ in jumps): continue
        ahead=np.abs(curv[i:i+45]).max()
        if ahead>1/45.: continue
        big=rng.random()<.5; jumps.append((float(s),big)); u=S-s; hh=(1.05 if big else .62); ru,rd=(17,11) if big else (20,14)
        H+=np.where(u<0,hh*np.exp(-(u/ru)**2),hh*np.exp(-(u/rd)**2))
    H=g1(H,1.6); gr=np.gradient(H,DS)
    lim=.125; gr=np.clip(gr,-lim,lim); H=np.cumsum(gr)*DS; H-=H.min()
    H+=9. if TH.get('sea') else 4.
    # --- anchura y peralte
    W0={'asfalto':6.3,'tierra':6.4,'nieve':6.2}[kind]; W=W0+noise1(N,90,rng)*.45+np.clip(g1(np.abs(curv),6)*30,0,1.5)*1.0
    W=np.clip(g1(W,6),5.1,8.4); W=np.where(S<START+30,np.maximum(W,7.2),W); W=np.where(S>FIN-25,np.maximum(W,7.0),W); W=g1(W,6); HW=W/2
    bank=np.clip(g1(curv,4)*(1.6 if kind=='asfalto' else 1.0),-.05,.05)
    crown=.030 if kind=='asfalto' else .045
    # --- trazada de mínima curvatura (abierta)
    idx=np.arange(0,N,2); M=len(idx); h=2*DS
    D2=sp.diags([1.,-2.,1.],[0,1,2],shape=(M-2,M)).tocsr()/h**2
    A=sp.vstack([D2@sp.diags(rx[idx]),D2@sp.diags(rz[idx]),sp.eye(M)*4e-5]); b=-np.concatenate([D2@X[idx],D2@Z[idx],np.zeros(M)])
    lm=np.maximum(HW[idx]-1.45,.5); lm[S[idx]<START+8]=.05; lm[-4:]=.05
    r=lsq_linear(A.tocsr(),b,bounds=(-lm,lm),max_iter=60); LINE=g1(np.interp(S,S[idx],r.x),2.2)
    Lx,Lz=X+rx*LINE,Z+rz*LINE; a1x,a1z=np.gradient(Lx),np.gradient(Lz); a2x,a2z=np.gradient(a1x),np.gradient(a1z); lk=g1((a1x*a2z-a1z*a2x)/np.hypot(a1x,a1z)**3,2.4)
    # --- a los lados: ladera, taludes, cunetas
    tilt=noise1(N,60,rng)*(.75 if st['rel']*TH['relief']>12 else .55); 
    if TH.get('sea'): tilt=np.abs(tilt)*-1.-.25                    # el mar siempre a la derecha
    tilt=np.clip(tilt,-1.4,1.4); tree=cKDTree(np.c_[X,Z]); smp=np.arange(0,N,3); ts=cKDTree(np.c_[X[smp],Z[smp]])
    V={}; VS={}; kinds={}
    for side in (-1,1):
        room=np.full(N,99.)                                         # sitio hasta otra parte del mismo tramo
        for d in np.arange(3,16,1.):
            dd,_=tree.query(np.c_[X+side*rx*(HW+d),Z+side*rz*(HW+d)]); room=np.where((dd<HW+d-1.0)&(room>98),d,room)
        sc=np.minimum(1.,np.minimum(room*.62,99)/D[-1]); inner=np.where(np.sign(curv)==side,1/np.maximum(np.abs(curv),1e-6)-HW,99); sc=np.minimum(sc,np.maximum(inner*.72,1.6)/D[-1])
        VS[side]=g1(minimum_filter1d(sc,9),4)
        ty=np.empty(N,object); i=0; up=tilt*side                    # up>0: el monte sube por este lado
        while i<N:
            n=int(rng.integers(18,70)); u=up[min(N-1,i+n//2)]
            if white: t='nieve'
            elif u>.42: t='talud' if rng.random()<.8 else 'cuneta'
            elif u<-.42: t='terraplen' if rng.random()<.8 else 'llano'
            else: t=['llano','cuneta','cuneta','llano'][rng.integers(4)]
            ty[i:i+n]=t; i+=n
        ty[S<START+36]='llano'; ty[S>FIN-30]='llano'; kinds[side]=ty
        if white: ty[S<START+36]='llano'; ty[S>FIN-6]='llano'
        P=np.stack([np.array(PROF[t]) for t in ty]); amp=.75+.5*np.clip(np.abs(up),0,1.2)[:,None]
        P=P*np.where(P*np.sign(P)>1.,amp,1.)*np.minimum(1.,VS[side][:,None]*1.35); rg=np.stack([noise1(N,3.2,rng) for _ in range(NC)],1)
        P=g1(P,3.2)+rg*np.array([0,.008,.03,.04,.07,.10,.14,.18,.22])*(.6 if white else 1.); P[:,0]=0
        if TH.get('sea') and side==1: pass
        V[side]=P
    def road_h(i,d): return H[i]-bank[i]*d-crown*np.abs(d)**1.5/np.maximum(HW[i],1.)**.5
    edge={sd:road_h(np.arange(N),sd*HW) for sd in (-1,1)}
    # --- terreno
    NZ=noise2(512,300,seed); NF=noise2(256,60,seed+1)
    nz=lambda px,pz,c: map_coordinates(NZ,[(px/c)%512,(pz/c)%512],order=1,mode='wrap')
    nf=lambda px,pz,c: map_coordinates(NF,[(px/c)%256,(pz/c)%256],order=1,mode='wrap')
    far=np.arange(0,N,18)
    seaz=None
    if TH.get('sea'):                                              # la costa sigue a la carretera por su derecha (z creciente)
        gx=np.arange(X.min()-1500,X.max()+1500,20.); env=np.array([Z[np.abs(X-g_)<170].max() if (np.abs(X-g_)<170).any() else np.nan for g_ in gx]); ok=~np.isnan(env); env=np.interp(gx,gx[ok],env[ok]); env=gaussian_filter1d(env,7); seaz=lambda px:np.interp(px,gx,env)+46
    def terrain(q):                                                # altura del monte (sin cunetas), distancia al borde
        d,i=ts.query(q,k=26); ii=smp[i]; o=np.maximum(d-HW[ii],.2)
        lat=(q[:,None,0]-X[ii])*rx[ii]+(q[:,None,1]-Z[ii])*rz[ii]; sd=np.where(lat<0,-1,1)
        vw=np.where(sd<0,VS[-1][ii],VS[1][ii])*D[-1]; top=np.where(sd<0,edge[-1][ii]+V[-1][ii,-1],edge[1][ii]+V[1][ii,-1]); oo=np.maximum(o-vw,0)
        sl=tilt[ii]*sd; hh=top+sl*34.*(1-np.exp(-oo/46.)); w=1/(o+1.)**5; hr=(w*hh).sum(1)/w.sum(1)
        o0=o.min(1); vw0=np.take_along_axis(vw,o.argmin(1)[:,None],1)[:,0]
        df=((q[:,None,0]-X[far])**2+(q[:,None,1]-Z[far])**2); wf=1/(df+2500)**1.4; nat=(wf*H[far]).sum(1)/wf.sum(1)+nz(q[:,0],q[:,1],6.5)*TH['relief']*1.15+nf(q[:,0],q[:,1],5.)*.5
        t=np.clip((o0-vw0-4)/150,0,1); t=t*t*(3-2*t); hh=hr*(1-t)+nat*t+nf(q[:,0],q[:,1],3.)*.22*np.clip((o0-vw0)/8,0,1)
        if seaz is not None: k_=np.clip((q[:,1]-seaz(q[:,0]))/26,0,1); k_=k_*k_*(3-2*k_); hh=hh*(1-k_)-9*k_
        return hh,o0-vw0
    def terr(q):
        out=np.empty(len(q)); oo=np.empty(len(q))
        for a in range(0,len(q),12000): out[a:a+12000],oo[a:a+12000]=terrain(q[a:a+12000])
        return out,oo
    # dos columnas más que se meten bajo el monte
    VX={}
    for sd in (-1,1):
        cols=[]
        for ex,dy in ((2.6,.03),(6.5,-1.1)):
            dd=HW+VS[sd]*D[-1]+ex*np.maximum(VS[sd],.25); hh,_=terr(np.c_[X+sd*rx*dd,Z+sd*rz*dd]); cols.append(hh+dy-edge[sd])
        VX[sd]=np.concatenate([V[sd],np.stack(cols,1)],1)
    def ground(q):                                                  # altura de lo que se ve en cualquier punto
        hh,_=terr(q); d,i=tree.query(q); lat=(q[:,0]-X[i])*rx[i]+(q[:,1]-Z[i])*rz[i]; o=np.abs(lat)-HW[i]
        for sd in (-1,1):
            m=(np.sign(lat)==sd)&(o<VS[sd][i]*D[-1])&(np.abs(d-np.abs(lat))<2.5)
            if m.any():
                j=i[m]; u=np.clip(o[m]/VS[sd][j],0,D[-1]-1e-6); c=np.clip(np.searchsorted(D,u,side='right')-1,0,NC-2); f=(u-D[c])/(D[c+1]-D[c]); hh[m]=edge[sd][j]+V[sd][j,c]*(1-f)+V[sd][j,c+1]*f
        m=o<0; hh[m]=road_h(i[m],lat[m]); return hh,d-HW[i],i,lat
    # losetas: 96 m; cerca a 6 m, lejos a 24 m
    TS=96.; x0,x1,z0,z1=X.min()-720,X.max()+720,Z.min()-720,Z.max()+720; nx,nzn=int(np.ceil((x1-x0)/TS)),int(np.ceil((z1-z0)/TS)); near=[]; mid=[]
    for a in range(nx):
        for b_ in range(nzn):
            c=(x0+(a+.5)*TS,z0+(b_+.5)*TS); dd,_=tree.query(c)
            if dd<175: near.append((a,b_))
            elif dd<760: mid.append((a,b_))
    def tiles(L,step):
        n=int(TS/step)+1; g=np.arange(n)*step; o=np.array(L,float)*TS+[x0,z0]; gx=o[:,0][:,None,None]+g[None,:,None]; gz=o[:,1][:,None,None]+g[None,None,:]; gx,gz=np.broadcast_arrays(gx,gz); q=np.c_[gx.ravel(),gz.ravel()]
        hh,oo=terr(q); hh-=np.clip((2.8-oo)/4.,0,1)*1.15; hh=np.where(oo<-4,np.minimum(hh,ground(q)[0]-1.0),hh); return hh.reshape(len(L),n*n)
    HN=tiles(near,6.); HM=tiles(mid,24.)
    # El monte va en triángulos de 6 m: donde uno asome por encima del camino o de la cuneta, se bajan sus vértices
    ng=np.array(near,int); ii_,jj_=np.meshgrid(np.arange(17),np.arange(17),indexing='ij'); GI=(ng[:,0]*16)[:,None]+ii_.ravel()[None]; GJ=(ng[:,1]*16)[:,None]+jj_.ravel()[None]
    GW=nx*16+1; key=(GJ*GW+GI).ravel(); uk,inv=np.unique(key,return_inverse=True); inv=inv.ravel(); GH=np.zeros(len(uk)); GH[inv]=HN.ravel()
    def tri(px,pz):                                                 # vértices y pesos del triángulo de cada punto (-1 si no hay loseta)
        u=(px-x0)/6.; v=(pz-z0)/6.; i=np.floor(u).astype(int); j=np.floor(v).astype(int); u-=i; v-=j; a=u>=v
        i1=np.where(a,i+1,i); j1=np.where(a,j,j+1); K_=np.stack([j*GW+i,j1*GW+i1,(j+1)*GW+i+1],1); W_=np.stack([np.where(a,1-u,1-v),np.where(a,u-v,v-u),np.where(a,v,u)],1)
        p_=np.clip(np.searchsorted(uk,K_),0,len(uk)-1); return np.where(uk[p_]==K_,p_,-1),W_
    sam=[]
    for fi in (0.,.5):
        i=np.arange(0,N-1); X_,Z_=X[i]*(1-fi)+X[i+1]*fi,Z[i]*(1-fi)+Z[i+1]*fi
        for u in np.linspace(-1,1,9): h_=road_h(i,u*HW[i])*(1-fi)+road_h(i+1,u*HW[i+1])*fi; sam.append(np.c_[X_+rx[i]*u*HW[i],Z_+rz[i]*u*HW[i],h_-.35])
        for sd in (-1,1):
            for c in range(1,NC):
                d_=HW[i]+VS[sd][i]*D[c]; h_=(edge[sd][i]+V[sd][i,c])*(1-fi)+(edge[sd][i+1]+V[sd][i+1,c])*fi; sam.append(np.c_[X_+rx[i]*sd*d_,Z_+rz[i]*sd*d_,h_-(.30 if c<5 else .16 if c<NC-1 else .02)])
    sam=np.concatenate(sam); P_,W_=tri(sam[:,0],sam[:,1]); ok_=(P_>=0).all(1); P_,W_,T_=P_[ok_],W_[ok_],sam[ok_,2]
    for it in range(30):
        ex_=(GH[P_]*W_).sum(1)-T_; m_=ex_>.003
        if not m_.any(): break
        low=np.zeros(len(uk)); w2=(W_[m_]**2).sum(1)
        for k_ in range(3): np.maximum.at(low,P_[m_,k_],ex_[m_]*(W_[m_,k_]/w2 if it<22 else 1.))
        GH-=low
    HN=GH[inv].reshape(HN.shape)
    ground0=ground
    def ground(q):                                                  # fuera de la cuneta manda el triángulo que se dibuja
        hh,o,i,lat=ground0(q); p_,w_=tri(q[:,0],q[:,1]); vw=np.where(lat<0,VS[-1][i],VS[1][i])*D[-1]; m=(p_>=0).all(1)&(o>vw+.3); g_=(GH[p_]*w_).sum(1); hh=np.where(m,g_,hh); return hh,o,i,lat
    # montañas del fondo
    cxm,czm=(x0+x1)/2,(z0+z1)/2; aa=np.linspace(0,2*np.pi,145); rr=np.array([0,60,250,600,1100,1700,2500,3400,4600.]); br=np.array([min((x1-x0)/2/max(abs(np.cos(t)),1e-6),(z1-z0)/2/max(abs(np.sin(t)),1e-6)) for t in aa]); R_=br[:,None]+rr[None]-10
    mx,mz=cxm+np.cos(aa)[:,None]*R_,czm+np.sin(aa)[:,None]*R_; amp=np.interp(rr,[0,250,1100,2500,3400,4600],[0,8,60,190,320,120]); q=np.c_[mx.ravel(),mz.ravel()]; rid_=1-np.abs(nz(mx.ravel(),mz.ravel(),38.).reshape(mx.shape)*.5)
    mh=terr(q)[0].reshape(mx.shape)*np.clip(1-rr/1400,0,1)+H.mean()*(1-np.clip(1-rr/1400,0,1))+amp*(np.clip(rid_,0,1)**1.6+.25*nz(mx.ravel(),mz.ravel(),14.).reshape(mx.shape))*TH['mount']
    if seaz is not None: k_=np.clip((mz-seaz(mx))/420,0,1); mh=mh*(1-k_)-34*k_
    mh[-1]=mh[0]
    # --- cosas a los lados ------------------------------------------------------------------------------------------
    corn=[]                                                        # curvas: principio, fin, lado, radio mínimo, ángulo
    ck=np.abs(curv)>1/300.; i=0
    while i<N:
        if not ck[i]: i+=1; continue
        j=i; sg=np.sign(curv[i])
        while j+1<N and ck[j+1] and np.sign(curv[j+1])==sg: j+=1
        ang=np.degrees(np.abs(curv[i:j+1]).sum()*DS); rmin=1/g1(np.abs(curv),1.5)[i:j+1].max()
        if ang>11: corn.append([i,j,int(sg),float(rmin),float(ang)])
        i=j+1
    runs=[]                                                        # [clase, desde, hasta, lado, distancia al borde]
    def run(k_,a,b,sd,off):
        a,b=max(a,int((START+34)/DS)),min(b,int((FIN+120)/DS))
        if b-a<5 or any(q_[3]==sd and a<=q_[2] and b>=q_[1] for q_ in runs): return
        runs.append([k_,int(a),int(b),int(sd),float(off)])
    for a,b,sg,rm,ang in corn:
        sd=-sg; drop=(kinds[sd][a:b+1]=='terraplen').mean()
        if white: continue
        p=(.95 if drop>.3 else .35) if kind=='asfalto' else (.45 if drop>.3 else .10)
        if rm<120 and rng.random()<p: run('rail' if rng.random()>TH['walls'] else 'muro',a-5,b+8,sd,1.05 if kind=='asfalto' else 1.25)
    if not white:
        for sd in (-1,1):
            i=30
            while i<N-60:
                n=int(rng.integers(20,85)); t=kinds[sd][min(N-1,i+n//2)]
                if TH['walls']>0 and t in ('llano','cuneta') and rng.random()<TH['walls']*.75: run('muro',i,i+n,sd,float(rng.uniform(1.6,3.4)) if t=='llano' else 2.9)
                elif kind=='asfalto' and t=='terraplen' and rng.random()<.8: run('rail',i,i+n,sd,1.0)
                i+=n+int(rng.integers(10,60))
    def free(q,m=2.4): return tree.query(q)[0]-HW[tree.query(q)[1]]>m
    def at(s,sd,o): i=np.clip((np.asarray(s)/DS).astype(int),0,N-1); return np.c_[X[i]+rx[i]*sd*(HW[i]+o),Z[i]+rz[i]*sd*(HW[i]+o)]
    def taken(s,sd,o,pad=.7):                                      # no poner nada encima de un muro o guardarraíl
        return any(q_[3]==sd and q_[1]*DS-2<=s<=q_[2]*DS+2 and o<q_[4]+pad for q_ in runs)
    # público: en curvas y saltos, por dentro y con sitio
    crowd=[]; tape=[]; spots=[(START+4,-1,26,5.),(START+10,1,14,5.5),(FIN-4,1,24,5.),(FIN+14,-1,18,5.)]; lst=[c_ for c_ in corn if c_[3]<60 and START+150<S[c_[0]]<FIN-120]; rng.shuffle(lst)
    for c_ in lst[:5]: m=(c_[0]+c_[1])//2; spots.append((S[m],-c_[2] if kinds[-c_[2]][m]=='talud' else c_[2],int(rng.integers(12,30)),6.5))
    for s,_ in jumps[:3]: spots.append((s+14,1 if rng.random()<.5 else -1,int(rng.integers(12,26)),6.5))
    for s,sd,n,o0 in spots:
        ss=s+rng.uniform(-1,1,n)*(5+n*.32); oo=o0+rng.random(n)**1.4*5; q=at(ss,sd,oo); hh,o,i,_=ground(q); ok=(o>o0-1.3)
        if seaz is not None: ok&=q[:,1]<seaz(q[:,0])-4
        yaw=np.arctan2(X[i]-q[:,0],Z[i]-q[:,1]); crowd+= [[*a_,b_] for a_,b_ in zip(np.c_[q[:,0],hh,q[:,1]][ok],yaw[ok])]
        if ok.sum()>5: tape.append([round(float(ss.min()-2),1),round(float(ss.max()+2),1),int(sd),float(o0-.9)])
    # carteles de curva y pacas de paja
    signs=[]; bales=[]
    for a,b,sg,rm,ang in corn:
        if S[a]<START+60 or S[b]>FIN: continue
        if rm<26 and ang>50 and kind=='asfalto':
            m=(a+b)//2
            for k_ in (-1,0,1):
                j=int(np.clip(m+k_*max(3,(b-a)//4),0,N-1)); q=at(S[j],-sg,1.7); hh=ground(q)[0][0]; signs.append([float(q[0,0]),float(hh),float(q[0,1]),float(np.arctan2(X[j]-tx[j]*8-q[0,0],Z[j]-tz[j]*8-q[0,1])),int(sg)])
        elif rm<60 and rng.random()<(.30 if not white else .12):
            m=(a+b)//2+int((b-a)*.2)
            for k_ in range(int(rng.integers(3,7))):
                j=min(N-1,m+k_); 
                if taken(S[j],-sg,1.6): continue
                q=at(S[j],-sg,1.5); bales.append([float(q[0,0]),float(ground(q)[0][0]),float(q[0,1]),float(np.arctan2(tx[j],tz[j]))])
    # casas, postes de la luz, piedras
    houses=[]
    for _ in range(300):
        if len(houses)>=TH['houses']: break
        s=rng.uniform(START+120,FIN-80); sd=1 if rng.random()<.5 else -1; i=int(s/DS); o=rng.uniform(9,24); w_,l_=rng.uniform(5.5,7.5),rng.uniform(7,13); q=at(s,sd,o+l_*.3)
        yaw=float(np.arctan2(tx[i],tz[i])+rng.choice([0,np.pi/2])); crn=q+np.array([[np.cos(yaw)*a_+np.sin(yaw)*b_,-np.sin(yaw)*a_+np.cos(yaw)*b_] for a_ in (-w_/2,w_/2) for b_ in (-l_/2,l_/2)]); hh,oo,_,_=ground(crn)
        if oo.min()<4.5 or hh.max()-hh.min()>2.4 or any(np.hypot(q[0,0]-h_[0],q[0,1]-h_[2])<16 for h_ in houses): continue
        if seaz is not None and q[0,1]>seaz(q[0,0])-8: continue
        houses.append([float(q[0,0]),float(hh.min()),float(q[0,1]),yaw,float(w_),float(l_),float(rng.uniform(2.7,3.4) if rng.random()<.6 else 5.4),float(hh.max()-hh.min()),int(rng.integers(3))])
    poles=[]; i=int(START/DS)+40
    while i<int(FIN/DS)-30 and not white:
        n=int(rng.integers(3,9)); sd=1 if rng.random()<.5 else -1
        for k_ in range(n):
            j=i+k_*17
            if j>=N: break
            q=at(S[j],sd,4.8); hh,o,_,_=ground(q)
            if o[0]>3.5 and np.abs(hh[0]-H[j])<4: poles.append([float(q[0,0]),float(hh[0]),float(q[0,1])])
        i+=n*17+int(rng.integers(60,260))
    if white:                                                      # balizas rojas para no perder la carretera
        for j in range(int(START/DS)+12,int(FIN/DS),12):
            for sd in (-1,1): q=at(S[j],sd,.95); poles.append([float(q[0,0]),float(ground(q)[0][0]),float(q[0,1])])
    n=int(900*TH['rocks']); s=rng.uniform(START+20,FIN+100,n); sd=rng.choice([-1,1],n); o=1.1+rng.random(n)**2*11; q=np.array([at(a_,b_,c_)[0] for a_,b_,c_ in zip(s,sd,o)]).reshape(-1,2); rocks=np.zeros((0,6))
    if n:
        t=np.array([kinds[b_][int(a_/DS)] for a_,b_ in zip(s,sd)]); keep=np.where(t=='talud',1.,np.where(t=='llano',.45,.25))>rng.random(n); keep&=free(q,.95); keep&=~np.array([taken(a_,b_,c_,1.4) for a_,b_,c_ in zip(s,sd,o)])
        q=q[keep]; o=o[keep]; hh=ground(q)[0]; sc=.16+rng.random(len(q))**3*np.minimum(.25+o*.12,1.35); rocks=np.c_[q[:,0],hh-.12*sc,q[:,1],sc,rng.uniform(0,6.28,len(q)),rng.integers(0,3,len(q))]
    # árboles
    n=int(5200*TH['trees']); s=rng.uniform(0,LEN,n); sd=rng.choice([-1,1],n); o=np.where(rng.random(n)<.42,2.2+rng.random(n)**1.3*18,8+rng.random(n)**1.6*230)
    i=np.clip((s/DS).astype(int),0,N-1); q=np.c_[X[i]+rx[i]*sd*(HW[i]+o),Z[i]+rz[i]*sd*(HW[i]+o)]
    clump=nz(q[:,0]+400,q[:,1],2.2)+.6*nf(q[:,0],q[:,1],9.); keep=clump>(-1.1 if TH['trees']>1.5 else -.25); keep&=free(q,2.3 if not white else 3.2)
    if seaz is not None: keep&=q[:,1]<seaz(q[:,0])-3
    keep&=~np.array([taken(a_,b_,c_,1.6) for a_,b_,c_ in zip(s,sd,o)]); keep&=(s>START+30)|(o>14); keep&=(s<FIN-20)|(s>FIN+40)|(o>14)
    for h_ in houses: keep&=np.hypot(q[:,0]-h_[0],q[:,1]-h_[2])>max(h_[4],h_[5])*.62+2.5
    if crowd: keep&=cKDTree(np.array(crowd)[:,[0,2]]).query(q)[0]>2.2
    q=q[keep]; gp=cKDTree(q); drop=set()                           # ni dos troncos juntos
    for a_,b_ in gp.query_pairs(2.1 if TH['trees']>1.5 else 3.4):
        if a_ not in drop: drop.add(b_)
    q=np.delete(q,list(drop),0); hh,oo,_,_=ground(q); pine=(nz(q[:,0],q[:,1]+700,3.)*.8+TH['pines']+rng.normal(size=len(q))*.35)>0
    sc=(.62+rng.random(len(q))*.62)*np.where(oo<4,.85,1.)*(.62 if rid=='olivares' else 1.); trees=np.c_[q[:,0],hh-.12,q[:,1],sc,rng.uniform(0,6.28,len(q)),pine.astype(int)+2*(oo<17)]
    # --- notas del copiloto
    notes=[]; kc=g1(curv,1.5)
    def grade(rm,ang):
        if ang>132 and rm<21: return 0                              # horquilla
        for g_,r_ in ((1,20),(2,31),(3,50),(4,80),(5,140)):
            if rm<r_: return g_
        return 6
    ev=[]
    for a,b,sg,rm,ang in corn:
        seg=np.abs(kc[a:b+1]); n=len(seg); g_=grade(rm,ang); L=n*DS; mods=[]
        k1,k2=seg[:max(1,n//2)].max(),seg[n//2:].max()
        if g_>0 and n>14 and k2>1.42*k1: mods.append('cierra')
        elif g_>0 and n>14 and k1>1.42*k2: mods.append('abre')
        if g_>0 and (ang>105 or (L>95 and g_>=4)): mods.append('larga')
        elif g_>0 and ang<28 and g_<5: mods.append('corta')
        ins=any(q_[3]==sg and q_[1]<=b and q_[2]>=a and q_[4]<1.3 for q_ in runs); out=kinds[-sg][a:b+1]
        if (rm<50 and (out=='terraplen').mean()>.5 and not any(q_[3]==-sg and q_[1]<=b and q_[2]>=a for q_ in runs)): mods.append('cuidado')
        if ins: mods.append('nocortes')
        ev.append([float(S[a]),float(S[b]),'c',sg,g_,mods])
    for s,big in jumps: ev.append([s-3,s+3,'salto' if big else 'rasante',0,0,[]])
    ch=np.where(np.diff(surf)!=0)[0]
    for i in ch: ev.append([float(S[i]),float(S[i])+1,'a_tierra' if surf[i+1]==TIE else 'a_asfalto',0,0,[]])
    ev.append([FIN,FIN+1,'meta',0,0,[]]); ev=[e for e in ev if START+8<e[0]<=FIN]; ev.sort(key=lambda e:e[0])
    for i,e in enumerate(ev):
        gap=(ev[i+1][0]-e[1]) if i+1<len(ev) else 0; notes.append([round(e[0],1),round(e[1],1),e[2],e[3],e[4],e[5],int(max(0,gap))])
    # --- resumen y archivo
    sp_=[round(START+(FIN-START)*f_,1) for f_ in (.34,.67)]
    c4=lambda a,n=3:[[round(float(v),n) if not isinstance(v,(int,np.integer,str)) else (int(v) if not isinstance(v,str) else v) for v in r_] for r_ in a]
    blobs={}; body=bytearray()
    def put(k,a,t):
        a=np.asarray(a); 
        while len(body)%4: body.append(0)
        a=a.astype(t); blobs[k]=[len(body),int(a.size),t]; body.extend(a.tobytes())
    f4=lambda a,n: np.round(np.asarray(a,float)*n)/n
    for k_,a,n_ in (('x',X,256),('y',H,256),('z',Z,256),('half_width',HW,128),('bank',bank,4096),('curv',curv,65536),('line',LINE,128),('line_curv',lk,65536),('vs_l',VS[-1],256),('vs_r',VS[1],256)): put(k_,f4(a,n_),'<f4')
    put('surf',surf,'u1'); put('edge_l',f4(VX[-1]*100,1),'<i2'); put('edge_r',f4(VX[1]*100,1),'<i2'); put('near',np.array(near).ravel(),'<i2'); put('near_h',f4((HN)*20,1),'<i2'); put('mid',np.array(mid).ravel(),'<i2'); put('mid_h',f4(HM*20,1),'<i2'); put('mount',f4(mh*20,1),'<i2')
    pk=lambda a,m: np.round(np.asarray(a,float)*np.array(m)).ravel()
    put('trees',pk(trees,[10,20,10,1000,1000,1]),'<i2'); put('rocks',pk(rocks,[10,50,10,1000,1000,1]),'<i2'); put('crowd',pk(np.array(crowd).reshape(-1,4),[10,50,10,1000]),'<i2'); put('poles',pk(np.array(poles).reshape(-1,3),[10,20,10]),'<i2')
    head=dict(id=sid,rally=rid,name=name,n=N,step=DS,length=LEN,start_s=START,finish=FIN,splits=sp_,crown=crown,cols=[float(v) for v in D]+[2.6,6.5],origin=[round(x0,2),round(z0,2)],tile=TS,mount=dict(c=[round(cxm,2),round(czm,2)],r=[float(v) for v in rr],b=[round(float(v),1) for v in br]),
      theme=TH,surface=kind,notes=notes,runs=runs,signs=c4(signs),bales=c4(bales),houses=c4(houses),tape=tape,jumps=[[round(a_,1),int(b_)] for a_,b_ in jumps],sea=bool(TH.get('sea')),blobs=blobs)
    h_=json.dumps(head,ensure_ascii=False,separators=(',',':')).encode(); h_+=b' '*((-len(h_)-4)%4); raw=len(h_).to_bytes(4,'little')+h_+bytes(body)
    os.makedirs(OUT,exist_ok=True); z_=gzip.compress(raw,9,mtime=0); open(f'{OUT}/{sid}.stage.bin','wb').write(z_)
    drv=(S>=START)&(S<=FIN); up=float(np.maximum(np.diff(H[drv]),0).sum()); dn=float(np.maximum(-np.diff(H[drv]),0).sum()); asf=float((surf[drv]==ASF).mean())
    nc=sum(1 for e in notes if e[2]=='c'); hp=sum(1 for e in notes if e[2]=='c' and e[4]==0); sm=np.arange(int(START/DS),int(FIN/DS),14)
    print(f'{sid:11s} {name:22s} {(FIN-START)/1000:.2f} km  +{up:.0f}/-{dn:.0f} m  curvas {nc} (horq. {hp})  saltos {len(jumps)}  árboles {len(trees)}  rocas {len(rocks)}  público {len(crowd)}  muros/raíles {len(runs)}  {len(z_)//1024} kB  pend.máx {np.abs(np.gradient(H,DS)).max()*100:.1f}%  Rmín {1/np.abs(curv).max():.1f}')
    return dict(id=sid,name=name,km=round((FIN-START)/1000,2),up=round(up),down=round(dn),corners=nc,hairpins=hp,jumps=len(jumps),asphalt=round(asf,2),surface=kind,map=[[int(X[i]),int(Z[i])] for i in sm],prof=[round(float(H[i]),1) for i in sm])
if __name__=='__main__':
    only=sys.argv[1:]; idxf=f'{OUT}/tramos.json'; old={}
    if os.path.exists(idxf): old={s['id']:s for r in json.load(open(idxf)) for s in r['stages']}
    from multiprocessing import Pool
    todo=[(rid,ra,*q) for rid,ra in R.items() for q in ra['stages'] if not only or q[0] in only or rid in only]
    with Pool(4) as po: new={r['id']:r for r in po.starmap(build,todo,chunksize=1)}
    out=[]
    for rid,ra in R.items():
        L=[(new.get(q[0]) or old.get(q[0])) for q in ra['stages']]; L=[l_ for l_ in L if l_]
        out.append(dict(id=rid,name=ra['name'],place=ra['place'],surface=ra['surf'],cat=ra['cat'],text=ra['text'],stages=L))
    os.makedirs(OUT,exist_ok=True); json.dump(out,open(idxf,'w'),ensure_ascii=False,separators=(',',':'))
