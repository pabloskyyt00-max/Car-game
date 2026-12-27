# Se ejecuta dentro de gen_world.py: terreno por losetas, arbolado, vista lejana, retos y escritura de ficheros.
grad=np.gradient(T2,G); TN=np.stack([-grad[0],np.ones_like(T),-grad[1]],-1); TN/=np.linalg.norm(TN,axis=-1,keepdims=True)
def forest(x,z,h): return np.clip(sm(-.10,.55,fbm(x,z,430,4)+.5*sm(60,170,h)-.35*sm(300,430,h)),0,1)
def looks(x,z,h,ny):                                              # R bosque · G arena · B cultivo · A roca
    d=coast(x,z); F=forest(x,z,h); sand=np.clip(sm(3.6,1.6,h)*sm(140,60,d),0,1); farm=sm(.96,.985,ny)*sm(90,45,h)*(1-sm(.25,.5,F))*sm(90,200,d); return np.stack([F,sand,farm,1-sm(.70,.86,ny)],-1)
LK=looks(GX,GZ,T2,TN[...,1]); Q=CH//G
bt=cKDTree(np.array([b[:2] for b in BLD]))
for cx in range(20):
    for cz in range(20):
        I0,J0=cx*Q,cz*Q; s=np.s_[I0:I0+Q+1,J0:J0+Q+1]; P=np.stack([GX[s],T[s],GZ[s]],-1).reshape(-1,3); n=Q+1; ii=np.arange(n*n).reshape(n,n); a,b,c,d=ii[:-1,:-1].ravel(),ii[1:,:-1].ravel(),ii[1:,1:].ravel(),ii[:-1,1:].ravel()
        X_,Z_=P[a][:,0]+5,P[a][:,2]+5; hi=np.max([P[v][:,1] for v in (a,b,c,d)],0); keep=~((np.abs(X_)<705)&(Z_>575)&(Z_<1465))&(hi>-5.); a,b,c,d=[v[keep] for v in (a,b,c,d)]
        if len(a):
            I=orient(P,np.concatenate([np.stack([a,b,c],-1),np.stack([a,c,d],-1)])); u=np.unique(I); mp=np.zeros(n*n,int); mp[u]=np.arange(len(u)); put(NEAR,(cx,cz),'terrain',P[u],TN[s].reshape(-1,3)[u],np.zeros((len(u),2)),mp[I],None,LK[s].reshape(-1,4)[u])
            sandy=LK[s].reshape(-1,4)[I[:,0],1]>.5; faces((cx,cz),GRASS,P,I[~sandy]); 
            if sandy.any(): faces((cx,cz),GRAVEL,P,I[sandy])
        N_=760; x=rng.uniform(gx[I0],gx[I0]+CH,N_); z=rng.uniform(gx[J0],gx[J0]+CH,N_); h=tri_h(x,z,T2)[0]; F=forest(x,z,h); dd,ix=tree.query(np.c_[x,z]); ny=map_coordinates(TN[...,1],[(x+HALF)/G,(z+HALF)/G],order=1)
        ok=(rng.random(N_)<F**1.4*.92+.035)&(dd-ahw[ix]>6.5)&~((np.abs(x)<770)&(z>530)&(z<1700))&~((x>-1730)&(x<-300)&(z>95)&(z<385))&~((x>EST[0]-12)&(x<EST[1])&(z>EST[2]-12)&(z<EST[3]+12))&(coast(x,z)>14)&(h>2.6)&(ny>.72)
        bd,bi=bt.query(np.c_[x,z]); ok&=bd>np.array([b[2] for b in BLD])[bi]+4
        for r_ in RB.values(): ok&=np.hypot(x-r_[0],z-r_[1])>RO+10
        x,z,h=x[ok],z[ok],h[ok]; pine=(fbm(x,z,300,1,2)+(h-120)/110+rng.normal(0,.35,len(x)))>.1
        if len(x): INS[(cx,cz)]['tree']+=np.stack([x,h-.12,z,rng.uniform(.75,1.35,len(x)),rng.uniform(0,6.28,len(x)),pine],-1).tolist()
# el cerro sobre el túnel: una piel de terreno que tapa la zanja
s=np.r_[np.arange(tr['tunnel'][0]+.3,tr['tunnel'][1]-.3,5.),tr['tunnel'][1]-.3]; p,rr,hw,_=at(tr,s); o=np.arange(-80,80.1,5.); X_=p[:,None,0]+rr[:,None,0]*o; Z_=p[:,None,2]+rr[:,None,2]*o; w_=hw[0]+1; Y_=np.stack([cover(X_[:,j],Z_[:,j],o[j],w_,p[:,1]) for j in range(len(o))],1); t_=np.stack([tri_h(X_[:,j],Z_[:,j])[0] for j in range(len(o))],1); hid=(Y_-t_<.12)&(np.abs(o)>w_+3); [hid.__setitem__(k,hid[k]|(o<MOUTH[v][0]-.1)|(o>MOUTH[v][1]+.1)) for k,v in ((0,tr['tunnel'][0]),(-1,tr['tunnel'][1]))]; Y_=np.where(hid,t_-.45,Y_); P=np.stack([X_,Y_,Z_],-1); da,db=np.gradient(P,axis=0),np.gradient(P,axis=1); N_=np.cross(da,db); N_/=np.linalg.norm(N_,axis=-1,keepdims=True); N_*=np.sign(N_[...,1:2])
C_=looks(X_,Z_,Y_,N_[...,1])
for a in range(0,len(s)-1,8):
    for b in range(0,len(o)-1,8):
        k=np.s_[a:a+9,b:b+9]; q=P[k]; n,m=q.shape[:2]; ii=np.arange(n*m).reshape(n,m); h=hid[k]; f=[v for v in np.stack([ii[:-1,:-1],ii[1:,:-1],ii[1:,1:],ii[:-1,1:]],-1).reshape(-1,4) if not h.reshape(-1)[v].all()]
        if f: f=np.array(f); I=orient(q.reshape(-1,3),np.concatenate([f[:,:3],f[:,[0,2,3]]])); key=ck(*q[n//2,m//2][[0,2]]); put(NEAR,key,'terrain',q.reshape(-1,3),N_[k].reshape(-1,3),np.zeros((n*m,2)),I,None,C_[k].reshape(-1,4)); faces(key,GRASS,q.reshape(-1,3),I)
for r in ROADS:
    n_=int(r['s'][-1]*.9); s=rng.uniform(r['c0']+20,r['c1']-20,n_); sd=rng.choice([-1,1],n_); p,rr,hw,_=at(r,s); o=hw+1.3+rng.random(n_)**1.6*9; q=p+rr*(sd*o)[:,None]; y=np.maximum(tri_h(q[:,0],q[:,2])[0],np.where(o<hw+RSH,p[:,1]-.08,-99)); d2,i2=tree.query(q[:,[0,2]]); ok=d2-ahw[i2]>1.
    for k_ in ('bridge','tunnel'):
        if k_ in r: ok&=(s<r[k_][0]-2)|(s>r[k_][1]+2)
    for v,yy,k in zip(q[ok],y[ok],rng.uniform(.7,1.5,ok.sum())): INS[ck(v[0],v[2])]['grass'].append([v[0],yy-.03,v[2],k,rng.uniform(0,6.28)])
# ---- vista lejana ----
low=minimum_filter(T2,size=7); st=8; idx8=np.arange(0,NG,st); 
def fartile(P,N,C,shape,name,keep=None):
    a_,b_=shape; ii=np.arange(a_*b_).reshape(a_,b_); a,b,c,d=ii[:-1,:-1].ravel(),ii[1:,:-1].ravel(),ii[1:,1:].ravel(),ii[:-1,1:].ravel(); hi=np.max([P[v][:,1] for v in (a,b,c,d)],0); k=hi>-7
    if keep is not None: k&=keep(P[a],P[c])
    a,b,c,d=[v[k] for v in (a,b,c,d)]
    if len(a): FAR[name].add(P,N,np.zeros((len(P),2)),orient(P,np.concatenate([np.stack([a,b,c],-1),np.stack([a,c,d],-1)])),None,C)
FT=[]
for tx in range(5):
    for tz in range(5):
        s=np.ix_(idx8[tx*16:tx*16+17],idx8[tz*16:tz*16+17]); P=np.stack([GX[s],low[s]-.2,GZ[s]],-1).reshape(-1,3); nn=TN[s].reshape(-1,3); fartile(P,nn,LK[s].reshape(-1,4),(17,17),f'far_{tx}_{tz}'); FT.append(f'far_{tx}_{tz}')
R2=np.arange(-6400,6401,320.); RX_,RZ_=np.meshgrid(R2,R2,indexing='ij'); RH=natural(RX_,RZ_); inn=(np.abs(RX_)<=HALF)&(np.abs(RZ_)<=HALF); RH[inn]=low[::32,::32][:].reshape(-1)[:inn.sum()]-3; e=np.gradient(RH,320); RNN=np.stack([-e[0],np.ones_like(RH),-e[1]],-1); RNN/=np.linalg.norm(RNN,axis=-1,keepdims=True)
fartile(np.stack([RX_,RH,RZ_],-1).reshape(-1,3),RNN.reshape(-1,3),looks(RX_,RZ_,RH,RNN[...,1]).reshape(-1,4),RX_.shape,'far_ring',lambda a,c: ~((np.abs((a[:,0]+c[:,0])/2)<HALF)&(np.abs((a[:,2]+c[:,2])/2)<HALF)))
def farribbon(A,B): n=len(A); P=np.concatenate([A,B]); i=np.arange(n-1); FAR['farroad'].add(P,[(0,1,0)]*len(P),P[:,[0,2]],orient(P,np.concatenate([np.stack([i,i+1,i+n],-1),np.stack([i+1,i+n+1,i+n],-1)])))
for r in ROADS: s=np.linspace(0,r['s'][-1],int(r['s'][-1]/(12 if r['type']==PASS else 20))+2); p,rr,hw,_=at(r,s); farribbon(p-rr*hw[:,None]-UP*.06,p+rr*hw[:,None]-UP*.06)
for e_ in EDGES+EDGES2:
    a,b=e_['p']; w=HWID[e_['type']]+.3; o=np.array([0,0,w]) if a[2]==b[2] else np.array([w,0,0]); farribbon(np.array([a-o,b-o])-UP*.06,np.array([a+o,b+o])-UP*.06)
farribbon(np.array([[RW['x0'],RW['y']-.06,130],[RW['x1'],RW['y']-.06,130]]),np.array([[RW['x0'],RW['y']-.06,170],[RW['x1'],RW['y']-.06,170]])); farribbon(np.array([[AP[0],RW['y']-.06,170],[AP[1],RW['y']-.06,170]]),np.array([[AP[0],RW['y']-.06,312],[AP[1],RW['y']-.06,312]]))
S9=np.linspace(-12000,12000,13); SX,SZ=np.meshgrid(S9,S9,indexing='ij'); FAR['water'].add(np.stack([SX,0*SX,SZ],-1).reshape(-1,3),[(0,1,0)]*169,np.zeros((169,2)),orient(np.stack([SX,0*SX,SZ],-1).reshape(-1,3),np.array([[(i*13+j,(i+1)*13+j,(i+1)*13+j+1),(i*13+j,(i+1)*13+j+1,i*13+j+1)] for i in range(12) for j in range(12)]).reshape(-1)))
# ---- red, retos y puntos de viaje ----
nodes={k:[round(float(v),2) for v in ((c[0],rb_y[k] if k in RB else (RW['y'] if k in ('apron','rw_w') else float(plane(*c))),c[1]))] for k,c in NODES.items()}; nodes['rw_e']=[RW['x1'],round(RW['y'],2),RW['z']]
edges=[dict(a=e['a'],b=e['b'],type=e['type'],name=e['name'],hw=HWID[e['type']],lanes=LANES[e['type']],limit=LIMIT[e['type']],ia=e['ia'],ib=e['ib'],step=0,pts=[round(float(v),2) for v in e['p'].reshape(-1)]) for e in EDGES]
eid={}
for r in ROADS: eid[(r['name'],r['a'])]=len(edges); edges.append(dict(a=r['a'],b=r['b'],type=r['type'],name=r['name'],hw=HWID[r['type']],lanes=LANES[r['type']],limit=LIMIT[r['type']],ia=round(cutat(r['a']),1),ib=round(cutat(r['b']),1),step=round(float(r['ds']),4),quiet='Aeródromo' in r['name'],pts=[round(float(v),2) for v in r['p'].reshape(-1)]))
eid['pista']=len(edges); edges.append(dict(a='rw_w',b='rw_e',type=RUNWAY,name='Pista del Aeródromo',hw=20,lanes=[],limit=0,ia=0,ib=0,step=0,quiet=True,pts=[RW['x0'],round(RW['y'],2),RW['z'],RW['x1'],round(RW['y'],2),RW['z']]))
edges.append(dict(a='apron',b='rw_w',type=RUNWAY,name='Plataforma del Aeródromo',hw=20,lanes=[],limit=0,ia=0,ib=0,step=0,quiet=True,pts=[-560.,round(RW['y'],2),200.,-600.,round(RW['y'],2),160.,RW['x0'],round(RW['y'],2),RW['z']]))
edges+=[dict(a=e['a'],b=e['b'],type=e['type'],name=e['name'],hw=HWID[e['type']],lanes=LANES[e['type']],limit=LIMIT[e['type']],ia=e['ia'],ib=e['ib'],step=0,pts=[round(float(v),2) for v in e['p'].reshape(-1)]) for e in EDGES2]
el=[float(np.linalg.norm(np.diff(np.array(e['pts']).reshape(-1,3),axis=0),axis=1).sum()) for e in edges]
E_=lambda n,a: eid[(n,a)]
city=lambda a,b: next(i for i,e in enumerate(edges) if {e['a'],e['b']}=={a,b})
RAD=[('Recta de Levante',E_('Autovía de la Costa','c12_4'),.55,(150,200,260)),('Autovía del Norte',E_('Autovía del Norte','E'),.52,(150,205,265)),('Bajada de Poniente',E_('Autovía del Norte','N'),.45,(150,205,270)),('Entrada oeste',E_('Autovía de la Costa','W'),.72,(150,200,255)),('Los Acantilados',E_('Carretera de los Acantilados','W'),.52,(95,125,155)),('Camino del Faro',E_('Carretera del Faro','c12_8'),.30,(110,145,180)),('El Bosque',E_('Carretera del Bosque','E'),.42,(95,125,155)),('El Molino',E_('Avenida del Molino','c6_0'),.45,(110,145,180)),('Pista del Aeródromo',eid['pista'],.90,(180,240,300)),('Gran Vía',city('c6_3','c6_4'),.5,(90,120,150)),('Paseo Marítimo',city('c5_8','c6_8'),.5,(120,155,190)),('La Umbría',E_('Puerto de las Águilas','V'),.93,(100,130,160))]
ZON=[('Tramo de Peñalta',E_('Carretera de Peñalta','N'),.12,.88,(70,88,108)),('Tramo de la Umbría',E_('Puerto de las Águilas','V'),.55,.80,(55,70,86)),('Tramo del Faro',E_('Carretera del Faro','c12_8'),.45,.85,(80,100,122)),('Tramo del Bosque',E_('Carretera del Bosque','E'),.55,.92,(75,94,115)),('Tramo de los Acantilados',E_('Carretera de los Acantilados','W'),.08,.45,(75,95,116))]
DRI=[('Horquillas del Águila',E_('Puerto de las Águilas','V'),.06,.26,(1500,4000,8000)),('Horquillas de la Umbría',E_('Puerto de las Águilas','V'),.60,.76,(1500,4000,8000)),('Curvas del Molino',E_('Avenida del Molino','c6_0'),.25,.75,(1500,3500,7000)),('Plataforma del Aeródromo',None,0,0,(3000,8000,16000))]
RUT=[('Vuelta a la Costa',['c12_4','E','N','W','c0_4']),('Subida al Águila',['N','V','mirador']),('Descenso de Poniente',['mirador','W']),('Ruta del Faro',['c12_8','E','c12_4']),('Bosque y Peñalta',['E','V','N']),('Acantilados',['c0_8','W','c0_4']),('Cruce de la ciudad',['c0_8','c6_8','c6_4','c12_4']),('Gran Travesía',['c12_8','E','V','W','c0_4'])]
bz=[]                                                             # carteles que se derriban
def bpos(e,f,off): P=np.array(edges[e]['pts']).reshape(-1,3); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; s=f*d[-1]; p=np.array([np.interp(s,d,P[:,k]) for k in range(3)]); q=np.array([np.interp(min(s+3,d[-1]),d,P[:,k]) for k in range(3)])-np.array([np.interp(max(s-3,0),d,P[:,k]) for k in range(3)]); q/=np.linalg.norm(q); return p+np.array([-q[2],0,q[0]])*off,q
for nm,a,f,o in (('Autovía de la Costa','c12_4',.35,16),('Autovía de la Costa','W',.30,-17),('Autovía del Norte','E',.3,17),('Autovía del Norte','N',.62,-17),('Avenida del Molino','c6_0',.33,10),('Avenida del Molino','c6_0',.7,-11),('Carretera de Peñalta','N',.3,-9),('Carretera de Peñalta','N',.62,9),('Carretera del Bosque','E',.2,10),('Carretera del Bosque','E',.5,-10),('Carretera del Bosque','E',.77,9),('Carretera del Faro','c12_8',.2,-11),('Carretera del Faro','c12_8',.47,-12),('Carretera del Faro','c12_8',.72,10),('Carretera de los Acantilados','W',.2,10),('Carretera de los Acantilados','W',.42,-9),('Carretera de los Acantilados','W',.7,10),('Puerto de las Águilas','V',.05,8),('Puerto de las Águilas','V',.44,-9),('Puerto de las Águilas','V',.9,9)):
    r=ROADS[[k for k,v in enumerate(ROADS) if (v['name'],v['a'])==(nm,a)][0]]
    best=None
    for df in np.linspace(-.06,.06,25):                            # el sitio más llano de los alrededores, sin quitamiedos
        for sg in (1,-1):
            p,q=bpos(E_(nm,a),np.clip(f+df,.03,.97),o*sg); dd,ii=tree.query([p[0],p[2]]); g=[ground(p[0]+x,p[2]+z) for x in (-3,3) for z in (-3,3)]; mid,_=bpos(E_(nm,a),np.clip(f+df,.03,.97),o*sg*.6); sl=max(g)-min(g)+abs(ground(mid[0],mid[2])-p[1])*.8+abs(ground(p[0],p[2])-p[1])*.6+9*(dd-ahw[ii]<3)+9*(coast(np.array(p[0]),np.array(p[2]))<10)+min(3,9*(bt.query([p[0],p[2]])[0]<14))
            if best is None or sl<best[0]: best=(sl,p,q)
    _,p,q=best; bz.append([p[0],ground(p[0],p[2]),p[2],np.arctan2(q[0],q[2])])
for x,z,a in ((120,1670,0),(-300,1612,0),(430,1612,0),(-1660,150,1.57),(-352,150,1.57),(-560,290,0),(-870,190,.7),(228,790,.6),(190,720,0),(300,860,1.2),(-410,844,.5),(415,1310,.7),(40,1120,1.57),(-655,1494,1.57),(600,1494,1.57)): bz.append([x,(RW['y'] if x<-340 and z<320 else (ys if z>1489 else float(city_y(z))+(.17 if z not in (790,) else .17))),z,a])
mir=max((r for r in ROADS if r['type']==PASS),key=lambda r:r['p'][:,1].max()); top=int(np.argmax(mir['p'][:,1])); 
TRV=[('Garaje VÉRTICE',-5.4,float(city_y(1040)),1040.,np.pi),('Paseo Marítimo',20.,float(city_y(1484)),1484.,-np.pi/2),('Aeródromo',-560.,RW['y'],215.,0.),('Mirador del Águila',*[float(v) for v in mir['p'][top]+np.array([mir['r'][top,0],0,mir['r'][top,1]])*1.9],float(np.arctan2(-mir['t'][top,0],-mir['t'][top,1])))]
for k,nm in RBN.items(): r=next(r for r in ROADS if r['b']==k); j=len(r['p'])-9; TRV.append((nm,*[float(v) for v in r['p'][j]+np.array([r['r'][j,0],0,r['r'][j,1]])*(LANES[r['type']][-1])],float(np.arctan2(-r['t'][j,0],-r['t'][j,1]))))
MATS=['street','verge','terrain','pavement','concrete','stone','armco','metal','roadsign','chevron','facade','paintbox','white','glassdark','garagelight','farroad','farblock','farground','water']; KINDS=['tree0','tree1','grass','lamp','signal','post']
lamps={}
meta=dict(id='aldamar',name='Comarca de Aldamar',half=HALF,chunk=CH,mats=MATS,kinds=KINDS,cycle=CYCLE,ro=RO,ri=RI,city=[CITY[0]-12,CITY[1]+12,CITY[2]-9,1501],nodes=nodes,edges=edges,round={k:RBN[k] for k in RB},mirador=[E_('Puerto de las Águilas','V'),round(top*mir['ds'],1)],
    radars=[dict(name=n,edge=e,f=f,goal=g) for n,e,f,g in RAD],zones=[dict(name=n,edge=e,f0=a,f1=b,goal=g) for n,e,a,b,g in ZON],drifts=[dict(name=n,edge=-1 if e is None else e,f0=a,f1=b,goal=g,rect=[AP[0],AP[1],AP[2],AP[3]] if e is None else []) for n,e,a,b,g in DRI],routes=[dict(name=n,via=v) for n,v in RUT],
    boards=[[round(float(v),2) for v in b] for b in bz],travel=[dict(name=n,pos=[round(float(x),2),round(float(y),2),round(float(z),2)],yaw=round(float(a),3)) for n,x,y,z,a in TRV],turbines=[[round(float(v),1) for v in t] for t in TURB],spans=[dict(edge=eid[(r['name'],r['a'])],s0=round(a,1),s1=round(b,1),kind=k,name=n) for r,a,b,k,n in SPANS],zones_names=[['Polígono de Poniente',-965,1195,240],['Aldamar',0,1020,760],['Peñalta',RB['V'][0],RB['V'][1],420],['Aeródromo',-1000,200,720]],km=round(sum(el)/1000,1))
json.dump(meta,open(f'{ROOT}/data/world/aldamar.json','w'),ensure_ascii=False,separators=(',',':'))
# ---- escritura ----
def matrices(kind,l,c):                                           # filas -> 12 números de MultiMesh (y 4 propios), respecto al centro de la loseta
    a=np.array(l,float); n=len(a); yaw=a[:,4] if kind in ('tree','grass') else a[:,3]; k=a[:,3] if kind in ('tree','grass') else np.ones(n); co,si,z=np.cos(yaw)*k,np.sin(yaw)*k,np.zeros(n)
    M=np.stack([co,z,si,a[:,0]-c[0],z,k,z,a[:,1],-si,z,co,a[:,2]-c[1]],-1)
    if kind=='tree': return [(f'tree{q}',M[a[:,5]==q]) for q in (0,1) if (a[:,5]==q).any()]
    if kind=='signal': M=np.concatenate([M,a[:,4:6]/[1,CYCLE],np.zeros((n,2))],-1)
    return [(kind,M)]
def pack(meshes,cols=None,ins=None,mid=None):
    b=bytearray(struct.pack('<I',len(meshes))); f4=lambda a,q: b.extend((np.round(np.asarray(a,np.float64)*q)/q+0.).astype('<f4').tobytes())
    for mat,m in meshes:
        p,n,u,u2,c,i=m.arrays(); fl=(1 if np.any(u2) else 0)|(2 if np.any(c!=1) else 0); b+=struct.pack('<IIII',MATS.index(mat),fl,len(p),len(i)); f4(p,256); f4(n,128); f4(u,256)
        if fl&1: f4(u2,256)
        if fl&2: f4(c,128)
        b+=i.reshape(-1,3)[:,[0,2,1]].astype('<i4').tobytes()      # el motor dibuja las caras en sentido horario
    cols=cols or {}; b+=struct.pack('<I',len(cols))
    for s,l in cols.items(): a=np.concatenate(l).reshape(-1,3,3)[:,[0,2,1]].reshape(-1,3); b+=struct.pack('<II',s,len(a)); f4(a,256)
    ins=[q for k,l in (ins or {}).items() for q in matrices(k,l,mid)]; b+=struct.pack('<I',len(ins))
    for k,a in ins: b+=struct.pack('<III',KINDS.index(k),*a.shape); f4(a,512)
    return gzip.compress(bytes(b),9,mtime=0)
tot=0; big=(0,'')
for f in os.listdir(OUT):
    if f.endswith('.bin'): os.remove(f'{OUT}/{f}')
for cx in range(20):
    for cz in range(20):
        k=(cx,cz); z=pack([(m,v) for m,v in NEAR[k].items() if v.k],{s:l for s,l in COL[k].items() if l},{s:l for s,l in INS[k].items() if l},(cx*CH-HALF+CH/2,cz*CH-HALF+CH/2)); open(f'{OUT}/c_{cx:02d}_{cz:02d}.bin','wb').write(z); tot+=len(z); big=max(big,(len(z),f'{k}'))
z=pack([(m,v) for k in sorted(RES) for m,v in RES[k].items() if v.k]); open(f'{OUT}/edificios.bin','wb').write(z); z2=pack([('farground' if k.startswith('far_') else k,v) for k,v in FAR.items() if v.k]); open(f'{OUT}/lejos.bin','wb').write(z2)
tri=lambda D: sum(len(np.concatenate(m.i))//3 for m in D.values() if m.k)
print(f"losetas {tot/1e6:.1f} MB (mayor {big[0]/1e3:.0f} KB {big[1]}) · edificios {len(z)/1e6:.2f} MB {sum(tri(d) for d in RES.values())//1000} k tri · lejos {len(z2)/1e6:.2f} MB {tri(FAR)//1000} k tri · {sum(len(v['tree']) for v in INS.values() if 'tree' in v)} árboles · {meta['km']} km de carreteras · {len(edges)} tramos · {len(bz)} carteles")
t=[(tri(NEAR[k]),k) for k in list(NEAR)]; print('triángulos por loseta: mayor',max(t),'· media',sum(v for v,_ in t)//len(t))
# ---- rótulos ----
from PIL import Image,ImageDraw,ImageFont
im=Image.new('RGB',(1024,1024),(255,255,255)); d=ImageDraw.Draw(im); 
for k,nm in enumerate(names):
    x,y=(k%2)*512,(k//2)*128; col=(12,60,140) if 'Autovía' in nm else (245,245,240); fg=(255,255,255) if 'Autovía' in nm else (20,20,22); d.rectangle([x,y,x+511,y+127],fill=col); d.rounded_rectangle([x+7,y+7,x+504,y+120],14,outline=fg,width=5); sz=54
    while True:
        ft=ImageFont.truetype(f'{ROOT}/assets/fonts/InterDisplay-Bold.otf',sz)
        if d.textlength(nm,font=ft)<460 or sz<20: break
        sz-=2
    d.text((x+256,y+63),nm,font=ft,fill=fg,anchor='mm')
im.save(f'{ROOT}/assets/tex/roadsigns.png'); im=Image.new('RGB',(128,128),(225,225,220)); d=ImageDraw.Draw(im)
for q in (0,): d.polygon([(28,8),(70,8),(108,64),(70,120),(28,120),(64,64)],fill=(18,18,20))
im.save(f'{ROOT}/assets/tex/chevron.png')
# ---- mapa del menú y cartel que se rompe ----
from PIL import ImageFilter
sh_=np.clip(.55+(grad[0]+grad[1])*.8,0,1); F_=LK[...,0:1]; im=(np.array([[[98,112,74]]])*(1-F_)+np.array([[[50,74,46]]])*F_)*(1-LK[...,2:3]*.25)+np.array([[[60,52,20]]])*LK[...,2:3]*.45; im=im*(1-LK[...,1:2])+np.array([[[196,180,140]]])*LK[...,1:2]; im=im*(.45+.62*sh_[...,None]); im[T2<0]=(26,51,77)
Image.fromarray(np.clip(im,0,255).astype(np.uint8).transpose(1,0,2)).resize((1024,1024),Image.LANCZOS).save(f'{ROOT}/assets/tex/world_map.png')
im=Image.new('RGB',(512,248),(232,72,22)); d=ImageDraw.Draw(im); d.rectangle([0,206,512,248],fill=(16,17,19)); d.polygon([(0,0),(150,0),(40,206),(0,206)],fill=(16,17,19)); ft=lambda z:ImageFont.truetype(f'{ROOT}/assets/fonts/InterDisplay-Black.otf',z)
d.text((276,104),'VÉRTICE',font=ft(78),fill=(255,255,255),anchor='mm'); d.text((256,227),'¡RÓMPEME!',font=ft(26),fill=(255,255,255),anchor='mm'); im.save(f'{ROOT}/assets/tex/board.png')
if '--mapa' in sys.argv:
    sh=np.clip(.55+(grad[0]+grad[1])*.8,0,1); F=LK[...,0:1]; im=(np.array([[[120,140,80]]])*(1-F)+np.array([[[60,90,45]]])*F)*(1-LK[...,2:3]*.3)+np.array([[[60,50,10]]])*LK[...,2:3]*.6; im=im*(1-LK[...,1:2])+np.array([[[220,200,150]]])*LK[...,1:2]; im=im*(.5+.8*sh[...,None]); im[T2<0]=(35,80,120); im=Image.fromarray(np.clip(im,0,255).astype(np.uint8).transpose(1,0,2)).resize((1600,1600)); d=ImageDraw.Draw(im); f=lambda x,z:((x+HALF)/4,(z+HALF)/4)
    for e in edges: P=np.array(e['pts']).reshape(-1,3); d.line([f(p[0],p[2]) for p in P],fill={1:(210,210,215),2:(255,255,255),3:(255,150,40),4:(240,240,240),5:(255,230,80),8:(130,130,140)}[e['type']],width=2 if e['type']<3 else 4)
    for b in bz: x,y=f(b[0],b[2]); d.rectangle([x-3,y-3,x+3,y+3],fill=(255,60,160))
    for q in meta['radars']: p,_=bpos(q['edge'],q['f'],0); x,y=f(p[0],p[2]); d.ellipse([x-5,y-5,x+5,y+5],fill=(80,200,255))
    for t in TRV: x,y=f(t[1],t[3]); d.ellipse([x-6,y-6,x+6,y+6],outline=(255,40,40),width=3)
    im.save(sys.argv[sys.argv.index('--mapa')+1])
