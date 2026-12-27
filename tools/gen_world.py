"""Genera la región del modo libre: tools/gen_world.py [--mapa salida.png]
Escribe assets/world/aldamar/*.bin (losetas de 320 m que el juego carga alrededor del coche, edificios y vista lejana) y data/world/aldamar.json (red de carreteras, retos y puntos de viaje).
Ejes: x al este, z al sur, y hacia arriba; se circula por la derecha."""
import numpy as np, json, gzip, struct, os, sys, collections
from scipy.ndimage import map_coordinates, minimum_filter, distance_transform_edt
from scipy.spatial import cKDTree
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from meshlib import Mesh
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'); OUT=f'{ROOT}/assets/world/aldamar'; os.makedirs(OUT,exist_ok=True)
rng=np.random.default_rng(77); HALF=3200; CH=320; G=10; NG=2*HALF//G+1; UP=np.array([0,1.,0])
sm=lambda a,b,x: (lambda t:t*t*(3-2*t))(np.clip((np.asarray(x,float)-a)/(b-a),0,1))
# ---- ruido suave ----
_R=[rng.uniform(-1,1,(64,64)) for _ in range(8)]
def noise(x,z,scale,k=0): u=np.asarray(x,float)/scale+200; v=np.asarray(z,float)/scale+200; return map_coordinates(_R[k%8],[(u%64).ravel(),(v%64).ravel()],order=3,mode='grid-wrap').reshape(np.shape(u))
def fbm(x,z,scale,k=0,o=4): return sum(noise(x,z,scale/2**i,k+i)*.55**i for i in range(o))
# ---- relieve natural ----
CITY=(-720.,720.,560.,1480.); city_y=lambda z: 6.+(1480.-np.asarray(z,float))*.022
EST=(-1212.,-728.,1058.,1335.); plane=lambda x,z: city_y(z)+.035*np.maximum(0.,-732.-np.asarray(x,float))      # polígono industrial: el plano de la ciudad, que sube hacia el oeste
# ría: brazo de mar que entra bajo el puente de la carretera del Faro
ria=lambda x,z: np.abs(np.asarray(x,float)-1096.-13*np.sin(np.asarray(z,float)/62))-np.interp(z,[1000,1345,1400,1470,1560,1700,6400],[-330,0,40,60,74,98,98])
_cx=[-6400,-3600,-3000,-2600,-1700,-1100,-760,760,1300,2000,2600,2900,3300,6400]; _cz=[900,600,900,1290,1440,1530,1503,1503,1600,1640,1850,1800,1300,1100]
def coast(x,z):                                                   # metros tierra adentro (negativo = mar)
    c=np.interp(x,_cx,_cz)+np.where(np.abs(x)>800,24*noise(x,x*0,170,3)+10*noise(x,x*0,60,4),0)*sm(780,1000,np.abs(x)); w=np.interp(z,[-6400,-1500,-600,900,6400],[-5200,-3700,-3050,-3000,-3000])
    return np.minimum(np.minimum(c-z,(x-w)*.8),np.where(z>700,ria(x,z)*.9,1e4))
def natural(x,z):
    x=np.asarray(x,float); z=np.asarray(z,float); n=fbm(x,z,760,0); d=coast(x,z)
    h=20+11*n+22*sm(500,-900,z); m=sm(-1250,-2750,z-140*noise(x,z,900,5)); rid=1-np.abs(fbm(x,z,620,2,3))
    h=h+m*(330+150*rid*m+70*n)+sm(1750,3000,x)*(95+60*rid+40*n)*sm(1500,400,z)+sm(-1900,-3000,x)*(70+80*rid)*sm(1300,300,z)+sm(2100,2700,x)*sm(900,1700,z)*34
    w=np.exp(-(np.hypot(x-1000,z+1700)/310)**2); h=h*(1-w)+(118+9*n)*w                     # hondonada del pueblo
    far=np.maximum(np.abs(x),np.abs(z)); h=h+sm(3000,5200,far)*(120+190*rid)*np.where(z>800,.25,1)
    return np.where(d>0,h*(1-np.exp(-d/(55+45*(noise(x,z,500,6)+1))))+1.2*sm(0,25,d),-16*(1-np.exp(d/70)))
# ---- trazados ----
def fillet(P,R,ds=2.):
    """Poligonal con curvas de radio R en cada vértice interior."""
    P=np.asarray(P,float); out=[P[0]]
    for i in range(1,len(P)-1):
        a,b,c=P[i-1],P[i],P[i+1]; u=(a-b)/np.linalg.norm(a-b); v=(c-b)/np.linalg.norm(c-b); th=np.arccos(np.clip(u@v,-1,1))
        if th>3.12: out.append(b); continue
        r=R[i-1] if np.iterable(R) else R
        t=min(r/np.tan(th/2),.485*np.linalg.norm(a-b),.485*np.linalg.norm(c-b)); r=t*np.tan(th/2); o=b+(u+v)/np.linalg.norm(u+v)*r/np.sin(th/2); p0=b+u*t; p1=b+v*t
        a0=np.arctan2(*(p0-o)[::-1]); a1=np.arctan2(*(p1-o)[::-1]); da=(a1-a0+np.pi)%(2*np.pi)-np.pi
        out+=[o+r*np.array([np.cos(a0+da*k),np.sin(a0+da*k)]) for k in np.linspace(0,1,max(3,int(abs(da)*r/ds)))]
    out.append(P[-1]); return np.array(out)
def resample(P,ds):
    d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; n=max(2,round(d[-1]/ds)); s=np.linspace(0,d[-1],n+1); return np.stack([np.interp(s,d,P[:,k]) for k in range(P.shape[1])],-1)
def smooth(P,sig,ds):
    k=np.arange(-int(4*sig/ds),int(4*sig/ds)+1)*ds; w=np.exp(-.5*(k/sig)**2); w/=w.sum(); h=len(k)//2; A=P.reshape(len(P),-1); pad=np.vstack([2*A[0]-A[h:0:-1],A,2*A[-1]-A[-2:-h-2:-1]]); return np.stack([np.convolve(pad[:,j],w,'valid') for j in range(A.shape[1])],-1).reshape(P.shape)
STREET,AVENUE,HIGH,RURAL,PASS,RUNWAY=1,2,3,4,5,8
HWID={STREET:5.,AVENUE:8.,HIGH:10.5,RURAL:4.3,PASS:4.0,RUNWAY:20.}; LANES={STREET:[2.4],AVENUE:[2.0,5.4],HIGH:[3.1,6.8],RURAL:[2.05],PASS:[1.9],RUNWAY:[]}; LIMIT={STREET:50,AVENUE:60,HIGH:120,RURAL:80,PASS:60,RUNWAY:0}
RO,RI=30.,14.
RB={'E':(2100,200),'N':(300,-900),'W':(-2000,-150),'V':(1000,-1700)}; RBN={'E':'Glorieta de Levante','N':'Glorieta del Molino','W':'Glorieta de Poniente','V':'Glorieta de Peñalta'}
def leg(a,first): a=np.array(RB[a],float); d=np.array(first,float)-a; return a+d/np.linalg.norm(d)*(RO-2.5)
ROADS=[]        # nombre, tipo, extremo a, extremo b, puntos, radios
def road(name,typ,a,b,pts,R):
    P=[np.array(p,float) for p in pts]
    assert len(R)==len(P)-(a not in RB)-(b not in RB),(name,len(P),len(R))
    if a in RB: P=[leg(a,P[0])]+P
    if b in RB: P=P+[leg(b,P[-1])]
    ROADS.append(dict(name=name,type=typ,a=a,b=b,P=np.array(P),R=R))
road('Autovía de la Costa',HIGH,'c12_4','E',[(720,1010),(960,1010),(1420,960),(1960,650)],[300,420,260])
road('Autovía del Norte',HIGH,'E','N',[(1880,-150),(1500,-560),(950,-820)],[260,420,420])
road('Autovía del Norte',HIGH,'N','W',[(-60,-820),(-600,-560),(-1200,-640),(-1650,-330)],[300,380,360,260])
road('Autovía de la Costa',HIGH,'W','c0_4',[(-1960,180),(-1800,640),(-1330,1010),(-960,1010),(-720,1010)],[300,380,300,300])
road('Avenida del Molino',RURAL,'c6_0','N',[(0,560),(0,400),(-130,160),(60,-120),(-40,-420),(220,-640)],[140,110,120,110,120])
road('Carretera de Peñalta',RURAL,'N','V',[(420,-1040),(330,-1230),(640,-1330),(700,-1560),(880,-1600)],[70,75,70,60,50])
road('Puerto de las Águilas',PASS,'V','W',[(840,-1800),(560,-1770),(100,-1700),(560,-1900),(40,-1980),(-420,-1920),(80,-2150),(-300,-2240),(-560,-2340),(-900,-2300),(-1330,-2330),(-940,-2130),(-1560,-2090),(-1130,-1880),(-1720,-1800),(-1420,-1600),(-1800,-1420),(-1640,-1080),(-1900,-760),(-1960,-420)],
     [50,110,17,17,90,17,17,70,90,70,17,17,17,17,18,50,70,100,110,120])
road('Carretera del Bosque',RURAL,'E','V',[(2330,40),(2640,-260),(2470,-640),(2700,-1040),(2480,-1440),(2130,-1500),(1960,-1900),(1560,-1840),(1300,-1980),(1120,-1800)],[80,110,90,120,100,90,95,70,60,60])
road('Carretera del Faro',RURAL,'c12_8','E',[(720,1480),(900,1480),(1260,1510),(1640,1470),(2060,1560),(2480,1690),(2720,1520),(2560,1180),(2740,800),(2420,520)],[200,160,170,170,70,80,110,90,90])
road('Carretera de los Acantilados',RURAL,'W','c0_8',[(-2280,-60),(-2620,60),(-2560,420),(-2790,760),(-2520,1060),(-2120,1120),(-1780,1310),(-1360,1290),(-1060,1470),(-900,1480),(-720,1480)],[70,90,90,80,100,110,100,110,90,200])
road('Camino del Aeródromo',RURAL,'c2_0','apron',[(-470,560),(-470,430),(-560,330),(-560,238)],[60,60])
road('Acceso oeste al Aeródromo',RURAL,'W','rw_w',[(-1900,60),(-1790,150),(-1690,150)],[50,60])
RW=dict(x0=-1690.,x1=-330.,z=150.,y=24.)                          # pista y plataforma del aeródromo
# ---- cuadrícula de la ciudad ----
CX=[-720.,-600.,-470.,-350.,-230.,-110.,0.,110.,230.,350.,480.,600.,720.]; CZ=[560.,680.,790.,900.,1010.,1130.,1250.,1370.,1480.]
CX+=[-860.,-1000.,-1140.]                                            # columnas 13-15: el polígono, a poniente
hv=lambda i: HWID[AVENUE] if i in (0,6,12) else HWID[STREET]
hh=lambda j: HWID[AVENUE] if j in (4,8) else HWID[STREET]
PARK=(7,9,1,3)                                                    # parque: columnas 7-9, filas 1-3
def cut_v(i,j): return i==8 and j in (1,2)
def cut_h(i,j): return j==2 and i in (7,8)
VN=['Ronda de Poniente','Calle del Ancla','Calle del Aeródromo','Calle de los Faroles','Calle del Trinquete','Calle del Olivar','Gran Vía','Calle del Reloj','Calle del Parque','Calle de la Lonja','Calle del Arenal','Calle de la Brújula','Ronda de Levante','Calle del Yunque','Calle de la Grúa','Calle de los Hornos']
HN=['Calle de la Sierra','Calle del Mercado','Calle de los Jardines','Calle del Teatro','Avenida de la Costa','Calle de la Seda','Calle de los Pilotos','Calle del Muelle','Paseo Marítimo']
NODES={f'c{i}_{j}':(CX[i],CZ[j]) for i in range(13) for j in range(9) if not (i==8 and j==2)}
NODES.update({f'c{i}_{j}':(CX[i],CZ[j]) for i in (13,14,15) for j in (5,6)}); NODES.update({k:v for k,v in RB.items()}); NODES['apron']=(-560.,200.); NODES['rw_w']=(RW['x0'],RW['z'])
# ---- muestreo y rasantes ----
DS=5.
def grade(h,ds,g,Y0,Y1):                                          # media de las envolventes con pendiente máxima g, clavada en los extremos
    n=len(h); s=np.arange(n)*ds; L=s[-1]; h=np.clip(h,np.maximum(Y0-g*s,Y1-g*(L-s)),np.minimum(Y0+g*s,Y1+g*(L-s))); lo,up=h.copy(),h.copy()
    for A,sg in ((lo,1),(up,-1)):
        f=np.minimum if sg>0 else np.maximum
        for q in (s,-s): v=A-sg*g*q; v=f.accumulate(v if q is s else v[::-1]); A[:]=(v if q is s else v[::-1])+sg*g*q
    return (lo+up)/2
rb_y={k:float(np.mean([natural(p[0]+dx,p[1]+dz) for dx in (-60,0,60) for dz in (-60,0,60)])) for k,p in RB.items()}
rb_y['V']=min(rb_y['V'],rb_y['N']+72)
for r in ROADS:
    P=smooth(resample(fillet(r['P'],r['R']),DS),6. if r['type']==PASS else 12.,DS); P=resample(P,DS); P[0],P[-1]=r['P'][0],r['P'][-1]; n=len(P); ds=np.linalg.norm(np.diff(P,axis=0),axis=1).mean()
    def endy(k,p): return rb_y[k] if k in RB else (RW['y'] if k in ('apron','rw_w') else float(city_y(p[1])))
    Y0,Y1=endy(r['a'],P[0]),endy(r['b'],P[-1]); g={HIGH:.055,RURAL:.085,PASS:.105}[r['type']]; h=natural(P[:,0],P[:,1]); h=np.maximum(h,5.5); s=np.arange(n)*ds
    if r['name']=='Carretera del Faro':
        q=ria(P[:,0],P[:,1])<9; q&=s<900; r['bridge']=(float(s[q].min())-4,float(s[q].max())+4); h=np.maximum(h,np.interp(s,[r['bridge'][0]-90,r['bridge'][0]-10,r['bridge'][1]+10,r['bridge'][1]+90],[0,15.5,15.5,0]))
    h=smooth(h,70. if r['type']==HIGH else 38.,ds); e=lambda d0: np.exp(-(d0/130.)**2)
    for _ in range(4): h=h+(Y0-h[0])*e(s)+(Y1-h[-1])*e(s[-1]-s); f=np.minimum(sm(8,60,s),1); b=np.minimum(sm(8,60,s[-1]-s),1); h=Y0+(h-Y0)*f; h=Y1+(h-Y1)*b; h=grade(h,ds,g,Y0,Y1); h=smooth(h,16.,ds); h[0],h[-1]=Y0,Y1
    w=np.zeros(n)                                                 # al entrar en la ciudad el firme toma la inclinación de sus cruces
    for key,ss in ((r['a'],s),(r['b'],s[-1]-s)):
        if key[0]=='c' and key not in RB: w=np.maximum(w,1-sm(16,56,ss))
    h=h*(1-w)+city_y(P[:,1])*w; r.update(p=np.stack([P[:,0],h,P[:,1]],-1),s=s,ds=ds,tilt=w)
    t=np.gradient(P,axis=0); t/=np.linalg.norm(t,axis=1)[:,None]; r['t']=t; r['r']=np.stack([-t[:,1],t[:,0]],-1); k=(np.gradient(np.unwrap(np.arctan2(t[:,1],t[:,0])))/ds); r['k']=k
    hw=np.full(n,HWID[r['type']]); 
    for key,ss in ((r['a'],s),(r['b'],s[-1]-s)):
        if key in RB: hw=hw+3.5*(1-sm(0,16,ss))
        elif key[0]=='c' : q=[int(v) for v in key[1:].split('_')]; w0=hh(q[1]) if q[0] in (0,12) else hv(q[0]); hw=w0+(hw-w0)*sm(10,70,ss)
    r['hw']=hw; gr=np.abs(np.diff(h)/ds).max(); print(f"{r['name']:32s} {s[-1]/1000:5.2f} km · radio mín {1/np.abs(k[3:-3]).max():5.0f} m · pendiente máx {gr*100:4.1f} % · y {h.min():.0f}-{h.max():.0f}")
# cruces indebidos entre carreteras (o consigo mismas)
allp=np.concatenate([r['p'] for r in ROADS]); rid=np.concatenate([np.full(len(r['p']),i) for i,r in enumerate(ROADS)]); idx=np.concatenate([np.arange(len(r['p'])) for r in ROADS]); ahw=np.concatenate([r['hw'] for r in ROADS])
tree=cKDTree(allp[:,[0,2]])
for a,b in tree.query_pairs(24.):
    if rid[a]==rid[b] and abs(idx[a]-idx[b])*DS<70: continue
    near=min(np.hypot(allp[a][0]-c[0],allp[a][2]-c[1]) for c in RB.values())
    if near>75 and not (allp[a][2]>535 and abs(allp[a][0])<790): print('  ¡demasiado cerca!',ROADS[rid[a]]['name'],ROADS[rid[b]]['name'],allp[a].round(),allp[b].round()); break
# ---- terreno: lo natural, deformado para abrazar carreteras, ciudad y aeródromo ----
gx=np.arange(-HALF,HALF+1,G,dtype=float); GX,GZ=np.meshgrid(gx,gx,indexing='ij'); H0=natural(GX,GZ)
tr=next(r for r in ROADS if r['name']=='Autovía del Norte' and r['a']=='N'); j=int(np.argmin(np.abs(tr['s']-1230))); tc,tt=tr['P'][0]*0+tr['p'][j,[0,2]],tr['t'][j]
hx,hz=GX-tc[0],GZ-tc[1]; al,ac=hx*tt[0]+hz*tt[1],-hx*tt[1]+hz*tt[0]; H0=H0+(50+9*noise(GX,GZ,90,2))*np.exp(-(al/98)**2-((ac+20)/235)**2)      # Cerro del Cuervo
ob=map_coordinates(H0,[(tr['p'][:,0]+HALF)/G,(tr['p'][:,2]+HALF)/G],order=1)-tr['p'][:,1]; q=(ob>10.5)&(np.abs(tr['s']-1230)<260); tr['tunnel']=(float(tr['s'][q].min()),float(tr['s'][q].max())); print('túnel',tr['tunnel'],'cobertura',ob.max().round(1),'· puente',next(r['bridge'] for r in ROADS if 'bridge' in r))
fix=np.zeros_like(H0,bool); val=np.zeros_like(H0)
d_,i_=tree.query(np.c_[GX.ravel(),GZ.ravel()],distance_upper_bound=60); ok=np.isfinite(d_); i2=np.where(ok,i_,0)
D=np.where(ok,d_-ahw[i2],1e3).reshape(GX.shape); on_bridge=np.concatenate([(r['s']>r.get('bridge',(1e9,0))[0]+3)&(r['s']<r.get('bridge',(1e9,0))[1]-3) for r in ROADS]); in_tunnel=np.concatenate([(r['s']>r.get('tunnel',(1e9,0))[0]+4)&(r['s']<r.get('tunnel',(1e9,0))[1]-4) for r in ROADS])
m=(D<7.5)&~on_bridge[i2.reshape(GX.shape)]; tun_=m&in_tunnel[i2.reshape(GX.shape)]; fix|=m; val[m]=allp[i2.reshape(GX.shape)[m],1]-.3
def flat(mask,h): fix[mask]=True; val[mask]=np.broadcast_to(h,GX.shape)[mask]
for k,c in RB.items(): flat(np.hypot(GX-c[0],GZ-c[1])<RO+9,rb_y[k]-.3)
flat((GX>RW['x0']-30)&(GX<RW['x1']+30)&(np.abs(GZ-RW['z'])<34),RW['y']-.3); flat((GX>-900)&(GX<-440)&(GZ>150)&(GZ<330),RW['y']-.3)
flat((GX>=EST[0])&(GX<=EST[1])&(GZ>=EST[2])&(GZ<=EST[3]),plane(GX,GZ)-.3); cm=(GX>=CITY[0]-30)&(GX<=CITY[1]+30)&(GZ>=CITY[2]-24)&(GZ<=1500); flat(cm,city_y(GZ)-.3); flat((np.abs(GX)<=750)&(GZ>=1510)&(GZ<1560),-7.)
def relax(fix):
    """Terreno que pasa por los puntos fijados y vuelve poco a poco a su relieve natural"""
    dist=distance_transform_edt(~fix)*G; Lk=np.clip(14+dist*.35,14,60); kk=(G/Lk)**2; Df=np.where(fix,val-H0,0.)
    for step in (8,4,2,1):                                        # de grueso a fino: converge en pocas pasadas
        for _ in range(90):
            q=np.pad(Df,step,'edge'); av=(q[:-2*step,step:-step]+q[2*step:,step:-step]+q[step:-step,:-2*step]+q[step:-step,2*step:])/4; Df=np.where(fix,val-H0,av/(1+kk*step*step/4))
    return H0+Df
T=relax(fix); U=relax(fix&~tun_)                                  # con la zanja del túnel y con el cerro entero
def tri_h(x,z,A=None):                                            # altura exacta de los triángulos que se dibujan (diagonal i,j → i+1,j+1)
    A=T if A is None else A; u=(np.asarray(x,float)+HALF)/G; v=(np.asarray(z,float)+HALF)/G; i=np.clip(u.astype(int),0,NG-2); j=np.clip(v.astype(int),0,NG-2); a=u-i; b=v-j
    h00,h10,h01,h11=A[i,j],A[i+1,j],A[i,j+1],A[i+1,j+1]; return np.where(a>=b,h00+(h10-h00)*a+(h11-h10)*b,h00+(h01-h00)*b+(h11-h01)*a),i,j,a,b
RSH=2.4                                                           # arcén de tierra
for it in range(30):                                              # ningún triángulo asoma por encima del firme
    worst=0
    for r in ROADS:
        for f in np.linspace(-1,1,9):
            o=f*(r['hw']+RSH)[:,None]; q=r['p'][:,[0,2]]+r['r']*o; h,i,j,a,b=tri_h(q[:,0],q[:,1]); ex=h-(r['p'][:,1]-.16); w=np.where(ex>0)[0]
            w=w[~((r['s'][w]>r.get('bridge',(1e9,0))[0])&(r['s'][w]<r.get('bridge',(1e9,0))[1]))]
            if len(w)==0: continue
            worst=max(worst,ex.max())
            for c in w: T[i[c]:i[c]+2,j[c]:j[c]+2]-=ex[c]*.8
    if worst<.01: break
t0,t1=tr['tunnel']; dt,it_=cKDTree(tr['p'][(tr['s']>t0+3)&(tr['s']<t1-3)][:,[0,2]]).query(np.c_[GX.ravel(),GZ.ravel()]); T2=np.where(dt.reshape(GX.shape)<80,np.maximum(T,U),T)      # el relieve que se ve: con el cerro cerrado
print('terreno ajustado en',it,'pasadas; resto',round(float(worst),3))
# ---- acumuladores por loseta ----
NEAR=collections.defaultdict(lambda:collections.defaultdict(Mesh)); RES=collections.defaultdict(lambda:collections.defaultdict(Mesh)); FAR=collections.defaultdict(Mesh)
COL=collections.defaultdict(lambda:collections.defaultdict(list)); INS=collections.defaultdict(lambda:collections.defaultdict(list))
ck=lambda x,z: (int(np.clip((x+HALF)//CH,0,19)),int(np.clip((z+HALF)//CH,0,19)))
ASPH,GRASS,GRAVEL,CONC,WALL=0,2,3,5,100
def put(where,key,mat,P,N,U,I,U2=None,C=None): where[key][mat].add(P,N,U,I,U2,C)
def faces(key,surf,P,I): COL[key][surf].append(np.asarray(P,float).reshape(-1,3)[np.asarray(I).reshape(-1)])
def orient(P,I,up=True):
    P=np.asarray(P,float); I=np.asarray(I).reshape(-1,3).copy(); n=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]); f=n[:,1]<0; I[f]=I[f][:,[0,2,1]]; return I
def ribbon(key,mat,A,B,uA,uB,s,U2=None,surf=None,near=True,C=None):
    """Tira entre las líneas A y B (n,3) vista desde arriba."""
    n=len(A); P=np.concatenate([A,B]); U=np.concatenate([np.stack([np.broadcast_to(uA,n),s],-1),np.stack([np.broadcast_to(uB,n),s],-1)]); i=np.arange(n-1); I=np.concatenate([np.stack([i,i+1,i+n],-1),np.stack([i+1,i+n+1,i+n],-1)]); I=orient(P,I)
    nn=np.cross(np.gradient(A,axis=0),B-A); nn/=np.linalg.norm(nn,axis=1)[:,None]+1e-9; nn*=np.sign(nn[:,1:2]+1e-9); NN=np.concatenate([nn,nn]); 
    if near: put(NEAR,key,mat,P,NN,U,I,U2,C)
    if surf is not None: faces(key,surf,P,I)
def wall(key,mat,Q,h0,h1,surf=WALL,uv=.5,vis=True,two=False):          # tabique vertical a lo largo de Q (n,3)
    n=len(Q); P=np.concatenate([Q+UP*h0,Q+UP*h1]); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]; i=np.arange(n-1); I=np.concatenate([np.stack([i,i+1,i+n],-1),np.stack([i+1,i+n+1,i+n],-1)]); t=np.gradient(Q,axis=0); nn=np.stack([t[:,2],0*t[:,0],-t[:,0]],-1); nn/=np.linalg.norm(nn,axis=1)[:,None]+1e-9
    if vis: put(NEAR,key,mat,P,np.concatenate([nn,nn]),np.concatenate([np.stack([s*uv,s*0+h1*uv],-1),np.stack([s*uv,s*0+h0*uv],-1)]),I)
    if surf is not None: faces(key,surf,P,I)
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'gen_world_city.py'),encoding='utf-8').read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'gen_world_out.py'),encoding='utf-8').read())
