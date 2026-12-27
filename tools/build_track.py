"""Generador de circuitos: lee data/tracks/<id>.def.json y escribe la geometría visible, la de colisión y los datos de carrera.
Uso: python build_track.py valdoria"""
import numpy as np, json, sys, os
from scipy.interpolate import CubicSpline
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter1d, minimum_filter1d, gaussian_filter
from scipy.optimize import lsq_linear
import scipy.sparse as sp
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from meshlib import Mesh, write_glb, gridnormals
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); ID=sys.argv[1]
T=json.load(open(f'{ROOT}/data/tracks/{ID}.def.json')); rng=np.random.default_rng(T['seed']); DS=2.0
TH=T.get('theme',{}); BASE=T.get('base',13.); CITY=T.get('city'); CONC=T.get('wall')=='concrete'; BK,BMAX=T.get('bank',(4.6,.085)); VERGE='pavement' if CITY else 'grass'; SEA=-2.2
wrapf=lambda a,s: gaussian_filter1d(a,s,mode='wrap',axis=0)

# ---------- eje ----------
k=[]
for ang,R,st in T['corners']:
    k.append(np.zeros(int(round(st/.5)))); L=abs(np.radians(ang))*R; n=int(round(L/.5)); k.append(np.full(n,np.radians(ang)/n))
k=np.concatenate(k); k=gaussian_filter1d(k,22,mode='wrap')        # transiciones tipo clotoide
k*=2*np.pi/k.sum()
th=np.cumsum(k)-k/2; x=np.cumsum(np.sin(th)*.5); z=np.cumsum(-np.cos(th)*.5); f=np.arange(1,len(x)+1)/len(x)
print('error de cierre repartido: %.2f m'%np.hypot(x[-1],z[-1])); x-=f*x[-1]; z-=f*z[-1]
seg=np.hypot(np.diff(x,append=x[0]),np.diff(z,append=z[0])); s0=np.concatenate([[0],np.cumsum(seg)]); LEN=s0[-1]; N=int(round(LEN/DS)); S=np.arange(N)*LEN/N; DSr=LEN/N
cx=CubicSpline(s0,np.append(x,x[0]),bc_type='periodic'); cz=CubicSpline(s0,np.append(z,z[0]),bc_type='periodic')
X,Z=cx(S),cz(S); tx,tz=cx(S,1),cz(S,1); q=np.hypot(tx,tz); tx/=q; tz/=q; rx,rz=-tz,tx                 # derecha = (-tz, tx)
curv=(cx(S,1)*cz(S,2)-cz(S,1)*cx(S,2))/q**3                                                              # + derecha
def per(ctrl):
    a=np.array(ctrl,float); a=a[a[:,0].argsort()]; return CubicSpline(np.append(a[:,0],a[0,0]+LEN),np.append(a[:,1],a[0,1]),bc_type='periodic')
H=wrapf(per(T['height'])((S-T['height'][0][0])%LEN+T['height'][0][0]),12)
wc=np.array(T['width'],float); W=wrapf(np.interp(S,wc[:,0],wc[:,1],period=LEN),10); HW=W/2
bank=np.clip(wrapf(curv,9 if BMAX<.2 else 26)*BK,-BMAX,BMAX)                    # peralte: pendiente transversal (derecha baja en curva a derechas)
def road_h(i,d): return H[i]-bank[i]*d-0.0012*np.abs(d)**1.35*(1-np.minimum(1,np.abs(bank[i])/.03))
print(f'longitud {LEN:.0f} m, desnivel {H.max()-H.min():.1f} m, pendiente máx {np.abs(np.gradient(H,DSr)).max()*100:.1f} %')

# ---------- trazada de mínima curvatura + perfil de velocidad ----------
M=N//2; idx=np.arange(M)*2; h=LEN/M
D2=sp.diags([1,-2,1],[-1,0,1],shape=(M,M)).tolil(); D2[0,-1]=1; D2[-1,0]=1; D2=D2.tocsr()/h**2
A=sp.vstack([D2@sp.diags(rx[idx]),D2@sp.diags(rz[idx]),sp.eye(M)*2e-5]); b=-np.concatenate([D2@X[idx],D2@Z[idx],np.zeros(M)])
lim=HW[idx]-1.35; r=lsq_linear(A.tocsr(),b,bounds=(-lim,lim),lsmr_tol='auto',max_iter=60)
e=np.interp(S,S[idx],r.x,period=LEN); LINE=wrapf(e,3)
Lx,Lz=X+rx*LINE,Z+rz*LINE
def cd(a): return (np.roll(a,-1)-np.roll(a,1))/2
lds=np.hypot(cd(Lx),cd(Lz)); a1x,a1z=cd(Lx),cd(Lz); a2x=np.roll(Lx,-1)-2*Lx+np.roll(Lx,1); a2z=np.roll(Lz,-1)-2*Lz+np.roll(Lz,1)
lk=wrapf((a1x*a2z-a1z*a2x)/lds**3,3)
grade=wrapf(np.gradient(H,DSr),3); vcurv=wrapf(np.gradient(grade,DSr),4)
def speed_profile(mu=1.13,m=1505.,cla=.90,cda=.70,P=365e3,bk=1.04,tr=.80):
    g=9.81; v=np.full(N,95.)
    for _ in range(6):
        gn=g+v**2*vcurv+.5*1.2*cla*v**2/m; gn=np.maximum(gn,3.)
        v=np.minimum(95.,np.sqrt((mu*gn+g*np.abs(bank)*np.sign(bank*lk))/np.maximum(np.abs(lk),1e-5)))
    for _ in range(2):
        for i in range(2*N-1,-1,-1):
            a,j=i%N,(i+1)%N; gn=g+.6*cla*v[j]**2/m; ay=min(1,v[j]**2*abs(lk[j])/(mu*gn)); ax=bk*mu*gn*np.sqrt(1-ay*ay)*.93+.6*cda*v[j]**2/m+g*grade[a]
            v[a]=min(v[a],np.sqrt(v[j]**2+2*max(ax,1.)*lds[a]))
        for i in range(2*N):
            a,j=i%N,(i+1)%N; gn=g+.6*cla*v[a]**2/m; ay=min(1,v[a]**2*abs(lk[a])/(mu*gn)); ax=min(tr*mu*gn*np.sqrt(1-ay*ay),P/m/max(v[a],8))-.6*cda*v[a]**2/m-g*grade[a]-.12
            v[j]=min(v[j],np.sqrt(max(v[a]**2+2*ax*lds[a],25.)))
    return v
V=speed_profile(); print(f'vuelta teórica {np.sum(lds/V):.1f} s, vmáx {V.max()*3.6:.0f} km/h, vmín {V.min()*3.6:.0f} km/h')
dv=wrapf(np.gradient(V,DSr)*V,4); braking=np.clip(-dv/11,0,1)

# ---------- límites laterales ----------
tree=cKDTree(np.c_[X,Z]); LIM={}
runoffs=[(r['s'][0],r['s'][1],r['side'],r['type']) for r in T['runoff']]
def inrange(s,a,b): return (s>=a)&(s<=b) if a<=b else (s>=a)|(s<=b)
def ramp(a,b,soft):                                             # 1 dentro de [a,b], con entrada/salida suave
    d=np.minimum((S-a)%LEN,(b-S)%LEN); return np.where(((S-a)%LEN)<=((b-a)%LEN),np.clip(d/soft,0,1),0)
P=T['pit']; p0,p1=P['entry'][0],P['exit'][1]
for side in (-1,1):
    want=np.full(N,BASE if side<0 else T.get('inner',BASE))
    for a,b_,sd,ty in runoffs:
        if sd==side: want=np.maximum(want,BASE+ramp(a-30,b_+30,45)*((24 if ty=='gravel' else 26) if BASE>10 else 11))
    if side==-1: want=np.where(inrange(S,60,560),7.,want)       # recta de meta: muro cercano y tribunas
    if side==P['side']: want=np.maximum(want,ramp(p0-10,p1+10,30)*34)
    med=np.full(N,80.)
    for d in np.arange(6,80,1.5):
        dd,_=tree.query(np.c_[X+side*rx*(HW+d),Z+side*rz*(HW+d)]); med=np.where((dd<HW+d-1.2)&(med>79),d,med)
    lim_=np.minimum(want,med*.74); lim_=minimum_filter1d(lim_,15,mode='wrap'); LIM[side]=wrapf(lim_,8)
nodes={}
def M_(node,mat): return nodes.setdefault(node,{}).setdefault(mat,Mesh())
CH=60                                                            # segmentos por bloque
def chunks():
    for c in range(0,N,CH): yield c//CH,np.arange(c,min(c+CH,N)+1)%N,np.arange(c,min(c+CH,N)+1)
def at(i,d,hh): return np.stack([X[i]+rx[i]*d,hh,Z[i]+rz[i]*d],-1)

# ---------- calzada ----------
col=8+1
u=np.linspace(-1,1,col); I=np.arange(N)
RP=np.stack([at(I,uu*HW,road_h(I,uu*HW)) for uu in u],1)
RPw=np.concatenate([RP[-2:],RP,RP[:3]]); RN=gridnormals(RPw)[2:-3]; RN*=np.sign(RN[...,1:2])
brk=np.clip(braking*1.2,0,1)
for c,i,raw in chunks():
    U=np.stack([np.stack([uu*HW[i],raw*DSr],-1) for uu in u],1)
    U2=np.stack([np.stack([LINE[i],HW[i]],-1)]*col,1)
    C=np.stack([np.stack([HW[i]/16,brk[i],np.clip(np.abs(curv[i])*30,0,1),np.ones(len(i))],-1)]*col,1)
    M_(f'road_{c:02d}','asphalt').grid(RP[i],U,U2,C,RN[i],flip=True)

# ---------- arcenes, grava y escapatorias ----------
def verge_h(i,side,d):
    e=HW[i]; base=road_h(i,side*e); sl=-side*bank[i]
    L=LIM[side][i]; t=np.clip(d/np.maximum(L,1),0,1)
    und=.10*np.sin(S[i]*.045+side)+.08*np.sin(S[i]*.11+2*side)
    fall=-.02*d*(1-ramp_pit[i]*(side==P['side']))
    return base+np.where(d<0,0,sl*np.minimum(d,6)*(1-t*.5)*(1 if BMAX<.2 else .5)+fall+und*np.clip((d-3)/8,0,1)*(1-ramp_pit[i]*(side==P['side'])))
ramp_pit=ramp(p0-10,p1+10,30)
def zone(side):
    z=np.zeros(N,int)
    for a,b_,sd,ty in runoffs:
        if sd==side: z[inrange(S,a%LEN,b_%LEN)]=1 if ty=='gravel' else 2
    return z
VP={}
for side in (-1,1):
    L=LIM[side]; fr=[0,.35,.8,1.6,3,5,7.5]; zz=zone(side); pit=(side==P['side'])
    cols=[np.full(N,f_) for f_ in fr]; cols=[np.minimum(c_,L*.93*(j/7)) if False else np.minimum(c_,L*(.1+.8*j/7)) for j,c_ in enumerate(cols)]
    for t in (.35,.55,.75,.9,1.): cols.append(np.maximum(cols[-1]+.2,cols[6]+(L-cols[6])*(t-.2)/.8))
    ext=cols[-1]; cols+= [ext+1.6,ext+4.2]
    Pv=np.stack([at(I,side*(HW+d),verge_h(I,side,np.minimum(d,ext))-(0 if j<len(cols)-2 else (.12 if j==len(cols)-2 else 1.3))) for j,d in enumerate(cols)],1)
    VP[side]=(cols,Pv); Nv=gridnormals(np.concatenate([Pv[-2:],Pv,Pv[:3]]))[2:-3]; Nv*=np.sign(Nv[...,1:2])
    for c,i,raw in chunks():
        for j in range(len(cols)-1):
            typ=np.zeros(len(i)-1,int); ii=i[:-1]
            if 3<=j<=len(cols)-4: typ=np.where(zz[ii]==1,1,typ)
            if j<=len(cols)-4: typ=np.where(zz[ii]==2,2,typ)
            if pit: typ=np.where((ramp_pit[ii]>.99)&(j<=len(cols)-4),3,typ)
            for t,mat in ((0,VERGE),(1,'gravel'),(2,'runoff'),(3,'pitlane')):
                sel=np.where(typ==t)[0]
                if len(sel)==0: continue
                for run in np.split(sel,np.where(np.diff(sel)>1)[0]+1):
                    rr=np.arange(run[0],run[-1]+2); a=i[rr]; Pq=np.stack([Pv[a,j],Pv[a,j+1]],1); Nq=np.stack([Nv[a,j],Nv[a,j+1]],1)
                    Uq=np.stack([np.stack([side*(HW[a]+cols[jj][a]),raw[rr]*DSr],-1) for jj in (j,j+1)],1)
                    U2=np.stack([np.stack([cols[jj][a],np.full(len(a),float(side))],-1) for jj in (j,j+1)],1)
                    M_(f'verge_{"l" if side<0 else "r"}_{c:02d}',mat).grid(Pq,Uq,U2,None,Nq,flip=side>0)

# ---------- pianos ----------
kerbs=[]
def kerb(a,b_,side,w=1.15,hh=.052):
    n=int(((b_-a)%LEN)/DSr); i0=int(a%LEN/DSr); raw=np.arange(i0,i0+n+1); i=raw%N; t=np.clip(np.minimum(np.arange(n+1),np.arange(n+1)[::-1])*DSr/5,0,1)
    prof=[(-.02,.006),(.12,.02),(.55,hh*.8),(w*.88,hh),(w,-.06)]
    Pq=np.stack([at(i,side*(HW[i]+d),verge_h(i,side,np.full(len(i),max(d,0.)))+ (hz*t if hz>0 else hz)) for d,hz in prof],1)
    Uq=np.stack([np.stack([np.full(len(i),d),raw*DSr],-1) for d,_ in prof],1)
    M_(f'kerb_{len(kerbs):02d}','kerb').grid(Pq,Uq,None,None,None,flip=side>0)
    kerbs.append([a%LEN,b_%LEN,side])
ck=np.abs(curv)>1/260.; st=np.where(ck&~np.roll(ck,1))[0]; en=np.where(ck&~np.roll(ck,-1))[0]
if en[0]<st[0]: en=np.roll(en,-1)
CORN=[]
for q_,(a,b_) in enumerate(zip(st,en)):
    sd=1 if curv[(a+((b_-a)%N)//2)%N]>0 else -1; L=((b_-a)%N)*DSr
    if L<14: continue
    sa,sb=S[a],S[b_]; CORN.append([sa,sb,sd])
    kerb(sa+L*.22,sa+L*.92,sd)                                   # interior
    kerb(sb-min(16,L*.2),sb+34,-sd)                              # exterior a la salida
    if L>40: kerb(sa-20,sa+8,-sd,1.0,.035)                       # exterior a la entrada
print(len(CORN),'curvas,',len(kerbs),'pianos')

# ---------- barreras ----------
bar=[]; POSTS=[]; TYRES=[]                                     # postes y neumáticos se repiten miles de veces: van como copias, no como malla
def wall_line(side): L=LIM[side]; return L
for side in (-1,1):
    B=np.stack([at(I,side*(HW+LIM[side]),0*S)[:,0],verge_h(I,side,LIM[side]),at(I,side*(HW+LIM[side]),0*S)[:,2]],-1)
    straight=(side==-1)&inrange(S,60,560)
    for c,i,raw in chunks():
        nd=f'barrier_{"l" if side<0 else "r"}_{c:02d}'; b0=B[i]; inn=-side*np.stack([rx[i],0*i,rz[i]],-1)
        conc=CONC or straight[i[len(i)//2]]; wire=straight[i[len(i)//2]] or np.abs(curv[i]).max()>1/140. or not CITY
        up=np.array([0,1.,0])
        if conc:
            pf=[(0.0,0.),(0.0,.0),(.10,.32),(.18,1.05),(.36,1.05),(.52,0.)]
            Pq=np.stack([b0-inn*d+up*hh for d,hh in pf[1:]],1); Uq=np.stack([np.stack([raw*DSr*.5,np.full(len(i),hh*.5+d)],-1) for d,hh in pf[1:]],1)
            M_(nd,'concrete').grid(Pq,Uq,None,None,None,flip=side>0)
            if not wire: continue
            f0=b0-inn*.27+up*1.05; Pq=np.stack([f0,f0+up*2.6,f0+up*3.2+inn*.55],1); Uq=np.stack([np.stack([raw*DSr,np.full(len(i),v)],-1) for v in (0,2.6,3.4)],1); M_(nd,'fence').grid(Pq,Uq,None,None,None,flip=side>0)
            for j in range(0,len(i)-1,2): M_(nd,'metal').tube(f0[j]-inn[j]*.05,f0[j]-inn[j]*.05+up*2.7,.045,n=6)
        else:
            for y0 in (.12,.44,.76):                             # guardarraíl de tres bandas
                pf=[(0,0),(-.045,.05),(-.045,.10),(0,.145),(-.045,.19),(-.045,.24),(0,.29)]
                Pq=np.stack([b0+inn*(-d-.0)+up*(y0+hh) for d,hh in pf],1); Uq=np.stack([np.stack([raw*DSr*.5,np.full(len(i),hh)],-1) for d,hh in pf],1)
                M_(nd,'armco').grid(Pq,Uq,None,None,None,flip=side>0)
            for j in range(0,len(i)-1): q_=b0[j]-inn[j]*.09; POSTS.append([*q_,np.arctan2(inn[j][0],inn[j][2])])
        # neumáticos apilados en las zonas de impacto
        zz=zone(side)[i]
        if (zz>0).any():
            for j in np.where(zz[:-1]>0)[0]:
                for sub in (0.,.33,.66):
                    p=b0[j]*(1-sub)+b0[j+1]*sub+inn[j]*.42
                    TYRES.append([*p,float(int(raw[j]//3)%2)])
    # pared de colisión, más alta que la visible para que nada salga del circuito
    Pq=np.stack([B-np.array([0,1.,0]),B+np.array([0,4.,0])],1); Pq=np.concatenate([Pq,Pq[:1]])
    zc=np.zeros((N+1,2,2)); M_('col_wall_'+('l' if side<0 else 'r'),'col').grid(Pq,zc,None,None,None,flip=side>0)
    bar.append(B)

# ---------- terreno ----------
from numpy.fft import fft2,ifft2
def noise2(n,scale,seed,beta=2.2):
    g=np.random.default_rng(seed).normal(size=(n,n)); fx=np.fft.fftfreq(n)[:,None]; fy=np.fft.fftfreq(n)[None]; f_=np.hypot(fx,fy); f_[0,0]=1; A_=f_**(-beta/1.0)*(f_>1/scale); o=np.real(ifft2(fft2(g)*A_)); return (o-o.mean())/o.std()
NZ=noise2(512,300,T['seed'],2.0)
from scipy.ndimage import map_coordinates
def nz(px,pz,cell): return map_coordinates(NZ,[(px/cell)%512,(pz/cell)%512],order=1,mode='wrap')
sm=np.arange(0,N,12); Pc=np.c_[X,Z]
def natural(px,pz):
    d2=((px[...,None]-X[sm])**2+(pz[...,None]-Z[sm])**2); w=1/(d2+900)**1.5; base=(w*H[sm]).sum(-1)/w.sum(-1)
    return base+nz(px,pz,6.)*TH.get('relief',5.5)+nz(px+999,pz,1.7)*.35
def coast(px,pz):                                                # 0 tierra adentro, crece mar adentro (m)
    c=TH.get('coast')
    if not c: return np.zeros_like(px)
    return np.maximum(0,px*c[0]+pz*c[1]-(X*c[0]+Z*c[1]).max()-c[2])
def terrain_h(px,pz):
    sh=px.shape; q=np.c_[px.ravel(),pz.ravel()]; d,i=tree.query(q); lat=(q[:,0]-X[i])*rx[i]+(q[:,1]-Z[i])*rz[i]; side=np.where(lat<0,-1,1)
    Ls=np.where(side<0,LIM[-1][i],LIM[1][i]); edge=np.where(side<0,verge_h(i,-1,LIM[-1][i]),verge_h(i,1,LIM[1][i])); o=d-HW[i]-Ls
    out=np.empty(len(q))
    for a in range(0,len(q),40000): out[a:a+40000]=natural(q[a:a+40000,0],q[a:a+40000,1])
    flat=np.where((side==P['side'])&inrange(S[i],p0-20,p1+20),55.,2.)      # paddock llano
    flat=np.where((side==-1)&inrange(S[i],100,560),40.,flat)
    t=np.clip((o-flat)/110,0,1); t=t*t*(3-2*t); hh=edge*(1-t)+out*t
    ins=o<0; hh=np.where(ins,np.where(d<HW[i],road_h(i,np.clip(lat,-HW[i],HW[i])),np.where(side<0,verge_h(i,-1,np.clip(d-HW[i],0,Ls)),verge_h(i,1,np.clip(d-HW[i],0,Ls)))),hh)      # bajo la pista sigue el peralte
    sink=np.clip((3.5-o)/5,0,1)*.9; k_=np.clip(coast(q[:,0],q[:,1])/16,0,1); hh=hh*(1-k_)-9*k_
    return (hh-sink).reshape(sh),d.reshape(sh),o.reshape(sh)
x0,x1,z0,z1=X.min()-420,X.max()+420,Z.min()-420,Z.max()+420; TS=128.
nx,nzn=int(np.ceil((x1-x0)/TS)),int(np.ceil((z1-z0)/TS)); cnt=0
for a in range(nx):
    for b_ in range(nzn):
        ox,oz=x0+a*TS,z0+b_*TS; dd,_=tree.query([ox+TS/2,oz+TS/2]); st_=8. if dd<230 else 32.
        g=np.arange(-1,int(TS/st_)+2)*st_; gx,gz=np.meshgrid(ox+g,oz+g,indexing='ij'); hh,_,_=terrain_h(gx,gz); Pq=np.stack([gx,hh,gz],-1); Nq=gridnormals(Pq); Nq*=np.sign(Nq[...,1:2]); Pq=Pq[1:-1,1:-1]; Nq=Nq[1:-1,1:-1]
        if st_>8 or True:                                        # faldón contra grietas entre resoluciones
            Pq=np.pad(Pq,((1,1),(1,1),(0,0)),'edge'); Nq=np.pad(Nq,((1,1),(1,1),(0,0)),'edge'); Pq[0,:,1]-=3;Pq[-1,:,1]-=3;Pq[:,0,1]-=3;Pq[:,-1,1]-=3
        U=Pq[...,[0,2]]; M_(f'terrain_{a:02d}_{b_:02d}','plaza' if CITY and dd<CITY['deep']+80 and coast(np.array([ox+TS/2]),np.array([oz+TS/2]))[0]<60 else 'terrain').grid(Pq,U,np.stack([np.full(Pq.shape[:2],30.),0*U[...,0]],-1),None,Nq,flip=True); cnt+=1
# montañas lejanas
cxm,czm=(x0+x1)/2,(z0+z1)/2; aa=np.linspace(0,2*np.pi,193); rr=np.array([0,60,250,600,1100,1700,2500,3400,4400,5600.])
base_r=np.array([[min((x1-x0)/2/max(abs(np.cos(t)),1e-6),(z1-z0)/2/max(abs(np.sin(t)),1e-6))] for t in aa]); R_=base_r+rr[None]-8
mx,mz=cxm+np.cos(aa)[:,None]*R_,czm+np.sin(aa)[:,None]*R_; amp=np.interp(rr,[0,250,1100,2500,4400,5600],[0,8,60,190,330,120])
ridge=1-np.abs(nz(mx,mz,38.)*.5); hh=terrain_h(mx,mz)[0]*np.clip(1-rr/900,0,1)+amp*(np.clip(ridge,0,1)**1.6+.25*nz(mx,mz,14.))*TH.get('mount',1.); k_=np.clip(coast(mx,mz)/500,0,1); hh=hh*(1-k_)-30*k_; hh[:,0]-=2; hh[-1]=hh[0]
M_('mountains','mountain').grid(np.stack([mx,hh,mz],-1),np.stack([mx,mz],-1),None,None,None,flip=False)

if TH.get('coast'):                                              # el mar, hasta el horizonte
    c=TH['coast']; ex=(X*c[0]+Z*c[1]).max()+c[2]-2; ax_=np.array([c[0],0,c[1]],float); pr=np.array([-c[1],0,c[0]],float); mid_=(X*-c[1]+Z*c[0]).mean()
    u_=np.array([0,60,200,600,1500,5200.]); v_=np.array([-5200,-1500,-500,-150,0,150,500,1500,5200.]); Pq=ax_*(ex+u_[:,None,None])+pr*(mid_+v_[None,:,None])+np.array([0,SEA,0]); Nq=np.zeros_like(Pq); Nq[...,1]=1; fl_s=np.cross(ax_,pr)[1]<0
    M_('sea','water').grid(Pq,Pq[...,[0,2]],None,None,Nq,flip=bool(fl_s))

# ---------- edificios ----------
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'track_buildings.py')).read())

# ---------- colisión ----------
for side in (-1,1):
    for n_,ms in list(nodes.items()):
        if n_.startswith('verge_'+('l' if side<0 else 'r')):
            for mat,m in ms.items():
                p,nn,uu,u2_,cc,ii=m.arrays(); M_('col_'+mat,'col').add(p,nn,uu,ii)
for n_,ms in list(nodes.items()):
    if n_.startswith('road_') or n_.startswith('kerb_') or n_.startswith('terrain_'):
        for mat,m in ms.items():
            p,nn,uu,u2_,cc,ii=m.arrays(); M_('col_'+('asphalt' if mat=='asphalt' else 'kerb' if mat=='kerb' else 'terrain'),'col').add(p,nn,uu,ii)
os.makedirs(f'{ROOT}/assets/track/{ID}',exist_ok=True)
write_glb(f'{ROOT}/assets/track/{ID}/{ID}.glb',{k_:v for k_,v in nodes.items() if not k_.startswith('col_')})
# colisión en binario propio: [n, 9 floats por triángulo], indexado por superficie
SURF=dict(col_asphalt=0,col_kerb=1,col_grass=2,col_terrain=2,col_gravel=3,col_runoff=4,col_pitlane=5,col_pavement=5,col_wall_l=100,col_wall_r=100,col_solid=100)
import gzip,io
with io.BytesIO() as f:
    grp={}
    for n_,ms in nodes.items():
        if n_.startswith('col_'):
            for m in ms.values():
                p,_,_,_,_,ii=m.arrays(); grp.setdefault((SURF[n_],n_),[]).append(p[ii])
    f.write(np.array([len(grp)],np.int32).tobytes())
    for (sf,_),l in grp.items():
        v=np.concatenate(l).astype(np.float32); t=v.reshape(-1,3,3); a_=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1); v=t[a_>1e-6][:,::-1].reshape(-1,3)  # Godot: cara frontal en sentido horario
        v=np.round(v*256)/256; w_,ix_=np.unique(v,axis=0,return_inverse=True); f.write(np.array([sf,len(w_),len(v)],np.int32).tobytes()); f.write(w_.astype(np.float32).tobytes()); f.write(ix_.astype(np.int32).tobytes()); print('colisión',_,len(v)//3)
    open(f'{ROOT}/assets/track/{ID}/{ID}.col.bin','wb').write(gzip.compress(f.getvalue(),6,mtime=0))
fl=lambda a,n=3:[round(float(v),n) for v in np.asarray(a).ravel()]
sect=[0.,LEN*.335,LEN*.69]
data=dict(id=ID,name=T['name'],country=T['country'],type=T['type'],length=round(LEN,1),step=DSr,start_s=T['start_s'],
 x=fl(X),y=fl(H),z=fl(Z),half_width=fl(HW,2),bank=fl(bank,4),curv=fl(curv,5),lim_l=fl(LIM[-1],2),lim_r=fl(LIM[1],2),line=fl(LINE,2),line_curv=fl(lk,5),line_speed=fl(V,2),
 corners=[[round(a,1),round(b_,1),c_] for a,b_,c_ in CORN],sectors=[round((T['start_s']+v)%LEN,1) for v in sect],pit=P,kerbs=[[round(a,1),round(b_,1),c_] for a,b_,c_ in kerbs],
 theoretical=round(float(np.sum(lds/V)),2),climb=round(float(H.max()-H.min()),1),desc=T.get('desc',''),pace=T.get('pace',1.),theme=TH,objects=OBJ)
json.dump(data,open(f'{ROOT}/data/tracks/{ID}.json','w'),ensure_ascii=False,separators=(',',':'))
print('datos',os.path.getsize(f'{ROOT}/data/tracks/{ID}.json')//1024,'KB')
