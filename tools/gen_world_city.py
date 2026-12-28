# Se ejecuta dentro de gen_world.py: firmes, glorietas, ciudad, aeródromo, pueblo y mobiliario.
def at(r,s):                                                      # interpola una carretera en las distancias s
    s=np.asarray(s,float); f=lambda A: np.stack([np.interp(s,r['s'],A[:,k]) for k in range(A.shape[1])],-1); rr=f(r['r']); rr/=np.linalg.norm(rr,axis=1)[:,None]; return f(r['p']),np.stack([rr[:,0],-.022*rr[:,1]*np.interp(s,r['s'],r['tilt']),rr[:,1]],-1),np.interp(s,r['s'],r['hw']),np.interp(s,r['s'],r['k'])
def cutat(key,typ_other=None):                                    # hasta dónde llega el cruce o la glorieta en ese extremo
    if key in RB: return 0.
    if key[0]=='c': i,j=[int(v) for v in key[1:].split('_')]; return (hv(i) if i in (0,12) and j not in (0,) else hh(j))+4.
    return 0.
def markpiece(key,A,B,s,typ,hw): n=len(A); return np.concatenate([np.stack([np.full(n,float(typ)),hw],-1)]*2)
def strip(key,mat,A,B,N,surf=None,uv=.5,where=None,C=None):          # paño entre dos líneas (n,3) que mira hacia N
    A,B=np.asarray(A,float),np.asarray(B,float); n=len(A); N=np.broadcast_to(np.asarray(N,float),(n,3)); P=np.concatenate([A,B]); q=np.r_[0,np.cumsum(np.linalg.norm(np.diff(A,axis=0),axis=1))]*uv; h=np.linalg.norm(B-A,axis=1)*uv; i=np.arange(n-1); I=np.concatenate([np.stack([i,i+1,i+n],-1),np.stack([i+1,i+n+1,i+n],-1)])
    g=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]); k=int(np.argmax(np.linalg.norm(g,axis=1)))
    if g[k]@N[I[k,0]%n]<0: I=I[:,[0,2,1]]
    if mat: put(NEAR if where is None else where,key,mat,P,np.concatenate([N,N]),np.concatenate([np.stack([q,h],-1),np.stack([q,0*h],-1)]),I,None,C)
    if surf is not None: faces(key,surf,P,I)
SPANS=[]                                                          # túneles y puentes, para el juego: tramo, desde, hasta
def tidy(b,grow,least):
    b=np.convolve(b,np.ones(2*grow+1),'same')>0; e=np.flatnonzero(np.diff(np.r_[0,b.astype(int),0])); return [(a,z) for a,z in zip(e[::2],e[1::2]) if z-a>=least]
CEIL=6.5
def deck(r,key,s,p,rr,hw):                                        # tablero del puente: pretil, losa y farolas
    for sd in (-1,1):
        L=lambda o,h: p+rr*(sd*(hw+o))[:,None]+UP*h; o_=rr*sd
        strip(key,'concrete',L(0,0),L(.55,.10),UP,CONC); strip(key,'concrete',L(.55,.05),L(.72,1.0),-o_,WALL); strip(key,'concrete',L(.72,1.0),L(1.05,1.0),UP); strip(key,'concrete',L(1.05,1.0),L(1.15,-1.7),o_)
    strip(key,'concrete',p-rr*(hw+1.15)[:,None]-UP*1.7,p+rr*(hw+1.15)[:,None]-UP*1.7,-UP)
def bore(r,key,s,p,rr,hw):                                        # túnel: arcenes, zócalo claro, bóveda, muro central y luces
    w=hw+1.; f=np.stack([rr[:,2],0*s,-rr[:,0]],-1)
    for sd in (-1,1):
        L=lambda o,h: p+rr*(sd*(w+o))[:,None]+UP*h; o_=rr*sd
        strip(key,'pavement',L(-1.,-.02),L(-.95,.16),-o_,CONC); strip(key,'pavement',L(-.95,.16),L(0,.18),UP,CONC); strip(key,'white',L(0,.1),L(0,3.1),-o_,WALL); strip(key,'concrete',L(0,3.1),L(0,4.5),-o_,WALL); strip(key,'concrete',L(0,4.5),L(-2.2,CEIL),-o_*.7-UP*.7,WALL); strip(key,'concrete',L(-2.2,CEIL),p+UP*CEIL,-UP,WALL)
        strip(key,'concrete',L(.35,-.5),L(.35,CEIL+.6),o_); strip(key,'concrete',L(.35,CEIL+.6),p+UP*(CEIL+.6),UP)      # trasdós: es lo que da sombra dentro
        strip(key,'concrete',p+rr*sd*.17+UP*.8,p+rr*sd*.17+UP*CEIL,o_)
    for q in np.arange(np.ceil(s[0]/12)*12,s[-1],12.):
        for sd in (-1,1): c=[np.interp(q,s,(p+rr*(sd*5.3))[:,k]) for k in range(3)]; fw=[np.interp(q,s,f[:,k]) for k in range(3)]; rt=[np.interp(q,s,rr[:,k]) for k in range(3)]; NEAR[key]['garagelight'].box(np.array(c)+UP*(CEIL-.12),(.45,.12,4.2),rt,(0,1,0),-np.array(fw),skip=('+y',))
def cover(x,z,o,w,y): return np.maximum(tri_h(x,z,U)[0],y+CEIL+1.1-np.maximum(0,np.abs(o)-w-1.5)*.7)      # altura del cerro sobre el túnel
MOUTH={}
_ax=np.concatenate([r['p'] for r in ROADS]); _ah=np.concatenate([r['hw'] for r in ROADS]); _ai=np.concatenate([np.full(len(r['p']),i) for i,r in enumerate(ROADS)]); _at=cKDTree(_ax[:,[0,2]])
def crosses(i,Q):                                                 # ¿pisa la valla de la carretera i el paso de otra?
    out=np.zeros(len(Q),bool)
    for j,l in enumerate(_at.query_ball_point(Q[:,[0,2]],14.)):
        l=np.array(l,int); l=l[_ai[l]!=i]
        out[j]=len(l)>0 and np.any((np.hypot(*(_ax[l][:,[0,2]]-Q[j,[0,2]]).T)<_ah[l]+2.2)&(np.abs(_ax[l][:,1]-Q[j,1])<4.))
    return out
RAILS=[0,0]
def portal(r,s0,way):                                             # boca: muro que tapa la zanja, con el hueco de la calzada
    p,rr,hw,_=at(r,[s0]); p,rr,w=p[0],rr[0],hw[0]+1.; f=np.array([rr[2],0,-rr[0]])*way; o=np.unique(np.r_[np.arange(-72,72.1,1.5),-w-.01,-w,-w+2.2,w-2.2,w,w+.01]); P=p+rr*o[:,None]; top=cover(P[:,0],P[:,2],o,w,p[1])+.7; low_=tri_h(P[:,0],P[:,2])[0]-.8
    hole=np.interp(np.abs(o),[0,w-2.2,w,w+.001],[CEIL,CEIL,4.5,-99])+p[1]; bot=np.where(np.abs(o)<=w,hole,np.minimum(low_,p[1]-.8) if 0 else low_); c=len(o)//2; ok=((top-bot>2.3)&(np.abs(o)<=26))|(np.abs(o)<=w+4); a=c
    while a>0 and ok[a-1]: a-=1
    b=c
    while b<len(o)-1 and ok[b+1]: b+=1
    j=slice(a,b+1); A=P.copy(); A[:,1]=bot; B=P.copy(); B[:,1]=top; key=ck(p[0],p[2]); g=f*.55; strip(key,'concrete',(A-g)[j],(B-g)[j],-f,WALL,.35); strip(key,'concrete',(B-g)[j],B[j],UP); strip(key,'concrete',(B-UP*1.6)[j],B[j],f)
    MOUTH[s0]=(o[a],o[b]); q=(np.abs(o)<=w); E=A[q]; strip(key,'concrete',E-g,E+g*.2,-UP)
    for sd in (-1,1): e=p+rr*sd*w; strip(key,'concrete',np.array([e-g-UP,e+g*.2-UP]),np.array([e-g+UP*4.5,e+g*.2+UP*4.5]),-rr*sd)
    m=NEAR[key]['garagelight']; m.box(p-g*1.05+UP*(CEIL+.55),(2*w*.7,.14,.1),rr,(0,1,0),-f)
for ri_,r in enumerate(ROADS):
    L=r['s'][-1]; c0,c1=cutat(r['a']),L-cutat(r['b']); 
    if r['b']=='apron': c1=float(np.interp(-311.,-r['p'][:,2],r['s']))
    ends=[c0]; typ=r['type']; plain=[]
    marks=[(c0,c1,typ)]
    if r['a'][0]=='c' and r['a'] not in RB: marks=[(c0,c0+3.2,6),(c0+3.2,c0+3.9,0),(c0+3.9,c0+4.4,7)]+[(c0+4.4,c1,typ)]
    if r['b'][0]=='c' and r['b'] not in RB: a_,b_,t_=marks.pop(); marks+=[(a_,c1-4.4,t_),(c1-4.4,c1-3.9,9),(c1-3.9,c1-3.2,0),(c1-3.2,c1,6)]
    if r['a'] in RB: a_,b_,t_=marks[0]; marks=[(a_,a_+13,0),(a_+13,b_,t_)]+marks[1:]
    if r['b'] in RB or r['b'] in ('apron','rw_w'): a_,b_,t_=marks[-1]; marks=marks[:-1]+[(a_,b_-13,t_),(b_-13,b_,0)]
    r['c0'],r['c1']=c0,c1; work=[(k,*r[k]) for k in ('bridge','tunnel') if k in r]
    for k_,s0,s1 in work: marks=[v for a_,b_,t_ in marks for v in ([(a_,b_,t_)] if b_<=s0 or a_>=s1 else [q for q in ((a_,s0,t_),(s0,s1,t_),(s1,b_,t_)) if q[1]-q[0]>.5])]
    for a_,b_,t_ in marks:
        S_=np.unique(np.round(np.r_[a_,r['s'][(r['s']>a_+.8)&(r['s']<b_-.8)],b_],4))
        for q in range(0,len(S_)-1,8):
            s=S_[q:q+9]; p,rr,hw,k=at(r,s); key=ck(p[len(p)//2][0],p[len(p)//2][2]); A,M,B=p-rr*hw[:,None],p,p+rr*hw[:,None]; u2=markpiece(key,A,B,s,t_,hw)
            w_=next((k_ for k_,s0,s1 in work if a_>=s0-.1 and b_<=s1+.1),None)
            if w_=='tunnel': u2=u2+[.25,0]                         # 3,25: autovía bajo techo, siempre seca
            ribbon(key,'street',A,M,-hw,0*hw,s,u2,ASPH); ribbon(key,'street',M,B,0*hw,hw,s,u2,ASPH)
            if w_: (deck if w_=='bridge' else bore)(r,key,s,p,rr,hw); continue
            for sd in (-1,1):
                E0=p+rr*(sd*hw)[:,None]; E1=p+rr*(sd*(hw+RSH))[:,None]-UP*.08; q3=p+rr*(sd*(hw+RSH+2.6))[:,None]; q3[:,1]=np.minimum(p[:,1]-.3,tri_h(q3[:,0],q3[:,2])[0]-.25); d=np.ones(len(s)); uu=lambda a,b: np.concatenate([np.stack([a*d,d],-1),np.stack([b*d,d],-1)])
                ribbon(key,'verge',E0,E1,0*d,RSH*d,s,uu(0,RSH),GRASS); ribbon(key,'verge',E1,q3,RSH*d,(RSH+2.6)*d,s,uu(RSH,RSH+2.6),GRASS)
    # quitamiedos: donde el terreno cae o la curva es cerrada
    for sd in (-1,1):
        q=r['p'][:,[0,2]]+r['r']*(sd*(r['hw']+13))[:,None]; drop=r['p'][:,1]-tri_h(q[:,0],q[:,1])[0]; out=np.sign(r['k'])*-sd>0
        need=(drop>3.2)|((drop>1.1)&out&(np.abs(r['k'])>1/90))|((r['type']==HIGH)&out&(np.abs(r['k'])>1/900)&(drop>-.5)); need&=(r['s']>c0+(50 if r['a'] in RB else 22))&(r['s']<c1-(50 if r['b'] in RB else 22))      # antes de una glorieta la calzada se abre
        side_=np.full(len(r['s']),.95)
        for k_,s0,s1 in work:                                     # la valla entra en el pretil sin dejar un canto de frente; si no venía de antes, se abre hacia fuera
            lip=.68 if k_=='bridge' else .97
            for d_ in (s0-r['s'],r['s']-s1):
                near_=(d_>=-4.2)&(d_<30); far_=need[(d_>=30)&(d_<42)]; u_=np.clip(d_/30,0,1)
                side_=np.where(near_,lip+((.95-lip)*u_ if len(far_) and far_.all() else 2.6*u_**2),side_); need|=near_
            need&=(r['s']<=s0+4.2)|(r['s']>=s1-4.2)
        cut_=crosses(ri_,r['p']+np.stack([r['r'][:,0],0*side_,r['r'][:,1]],-1)*(sd*(r['hw']+side_))[:,None]); RAILS[1]+=int((cut_&need).sum()); drop_=np.zeros(len(side_))
        for a_,b_ in tidy(need,2,6):
            for k_ in np.flatnonzero(cut_[a_:b_])+a_: need[k_]=False
        grown=np.zeros(len(side_),bool)
        for a_,b_ in tidy(need,2,6): grown[a_:b_]=True
        grown&=~cut_; runs=[(a_,b_) for a_,b_ in tidy(grown,0,4)]
        for a_,b_ in runs:                                        # las puntas sueltas se abren y bajan hacia la cuneta: nadie se encuentra el canto de frente
            for e_,way in ((a_,1),(b_-1,-1)):
                if any(min(abs(r['s'][e_]-s0),abs(r['s'][e_]-s1))<9. for k_,s0,s1 in work): continue
                d_=np.abs(r['s']-r['s'][e_]); u_=np.clip(1-d_/18.,0,1)**2; u_[:a_]=0; u_[b_:]=0; side_=side_+2.7*u_; drop_=np.maximum(drop_,.45*u_); RAILS[0]+=1
        for a_,b_ in runs:
            for q0 in range(a_,b_-1,8):
                ix=np.arange(q0,min(q0+9,b_)); 
                if len(ix)<2: continue
                Q=r['p'][ix]+np.stack([r['r'][ix,0],0*ix,r['r'][ix,1]],-1)*(sd*(r['hw'][ix]+side_[ix]))[:,None]-UP*drop_[ix][:,None]; key=ck(*Q[len(Q)//2][[0,2]]); wall(key,'armco',Q,.40,.78,surf=None); wall(key,None,Q,-.6,1.0,vis=False)
                for a in range(len(Q)-1):
                    for f in (0,.5): v=Q[a]*(1-f)+Q[a+1]*f; t=Q[a+1]-Q[a]; INS[ck(v[0],v[2])]['post'].append([v[0],v[1]-.45,v[2],np.arctan2(t[0],t[2])])
    if typ==HIGH:                                                 # mediana de hormigón
        S_=np.arange((c0 if r['a'] in RB else c0+66)+46,(c1 if r['b'] in RB else c1-66)-46,5.)
        for q in range(0,len(S_)-1,8):
            s=S_[q:q+9]; p,rr,hw,k=at(r,s); key=ck(p[len(p)//2][0],p[len(p)//2][2]); 
            for sd in (-1,1): 
                A=p+rr*sd*.34-UP*.05; B=p+rr*sd*.17+UP*.32; C_=p+rr*sd*.10+UP*.86
                for X_,Y_ in ((A,B),(B,C_)):
                    n=len(s); P=np.concatenate([X_,Y_]); i=np.arange(n-1); I=np.concatenate([np.stack([i,i+1,i+n],-1),np.stack([i+1,i+n+1,i+n],-1)]); nn=np.concatenate([rr*sd]*2); g_=np.cross(P[I[0][1]]-P[I[0][0]],P[I[0][2]]-P[I[0][0]])@nn[0]
                    if g_<0: I=I[:,[0,2,1]]
                    put(NEAR,key,'concrete',P,nn,np.concatenate([np.stack([s*.5,0*s],-1),np.stack([s*.5,0*s+.4],-1)]),I)
            ribbon(key,'concrete',p-rr*.10+UP*.86,p+rr*.10+UP*.86,0*s,0*s+.1,s*.5); wall(key,None,p,-.2,1.0,vis=False)
print(f"quitamiedos: {RAILS[0]} puntas abiertas hacia la cuneta, {RAILS[1]} puntos quitados de los cruces")
# ---- glorietas ----
for k_,c in RB.items():
    y=rb_y[k_]; key=ck(*c); th=np.linspace(0,2*np.pi,73); ring=lambda R,h=0.: np.stack([c[0]+R*np.cos(th),np.full(73,y+h),c[1]+R*np.sin(th)],-1); hwr=(RO-RI)/2; u2=np.tile([10.,hwr],(146,1))
    ribbon(key,'street',ring(RI),ring(RO),np.full(73,-hwr),np.full(73,hwr),th*(RO+RI)/2,u2,ASPH)
    d=np.ones(73); legs=[np.arctan2(*(r['p'][0 if r['a']==k_ else -1][[0,2]]-np.array(c))[::-1]) for r in ROADS if k_ in (r['a'],r['b'])]
    dip=np.zeros(73)                                               # el arcén se hunde donde desemboca una carretera
    for r in ROADS:
        for e_,nd in ((0,r['a']),(-1,r['b'])):
            if nd==k_: q=r['p'][e_][[0,2]]-np.array(c); aa=np.abs((th-np.arctan2(q[1],q[0])+np.pi)%(2*np.pi)-np.pi); dip=np.maximum(dip,.35*(aa<(r['hw'][e_]+1.2)/RO))
    ribbon(key,'verge',ring(RO,-dip),ring(RO+3,-.10-dip),0*d,3*d,th*RO,np.concatenate([np.stack([0*d,d],-1),np.stack([3*d,d],-1)]),GRASS); ribbon(key,'verge',ring(RO+3,-.10-dip),ring(RO+6,-.6-dip),3*d,6*d,th*RO,np.concatenate([np.stack([3*d,d],-1),np.stack([6*d,d],-1)]),GRASS)
    ribbon(key,'pavement',ring(RI,-.02),ring(RI-.3,.16),0*d,0*d,th*RI,np.zeros((146,2)),CONC); ribbon(key,'pavement',ring(RI-.3,.16),ring(RI-1.8,.18),0*d,1.5*d,th*RI,np.concatenate([np.stack([.3*d,d],-1),np.stack([1.8*d,d],-1)]),CONC)
    for a,b,h0,h1 in ((RI-1.8,RI-6,.18,.9),(RI-6,.01,.9,1.5)): ribbon(key,'verge',ring(a,h0),ring(b,h1),(3+0*d),(6+0*d),th*RI,np.tile([5.,1.],(146,1)),GRASS)
    m=NEAR[key]['concrete']; wall(key,None,ring(3.2,.5),0,3.,vis=False)
    for j in range(4): m.box((c[0],y+2+j*2.1,c[1]),(2.6-j*.5,2.,2.6-j*.5),(np.cos(j*.35),0,np.sin(j*.35)),(0,1,0),(-np.sin(j*.35),0,np.cos(j*.35)))
    for j in range(8):
        a=j*np.pi/4+.2; 
        if min(abs((a-l+np.pi)%(2*np.pi)-np.pi) for l in legs)>.42: q=(c[0]+(RO+1.4)*np.cos(a),y-.05,c[1]+(RO+1.4)*np.sin(a)); INS[ck(q[0],q[2])]['lamp'].append([*q,np.arctan2(c[0]-q[0],c[1]-q[2])])
    for j in range(7): a=j*2*np.pi/7; INS[key]['tree'].append([c[0]+7.6*np.cos(a),y+.8,c[1]+7.6*np.sin(a),.55,a,0])
def lampat(x,y,z,dx,dz): INS[ck(x,z)]['lamp'].append([x,y,z,np.arctan2(dx,dz)])
SIGNS=[]; PANELS={}
for r in ROADS:                                                   # farolas en los accesos, rótulos y paneles de curva
    L=r['s'][-1]
    for kend,flip in ((r['a'],False),(r['b'],True)):
        if kend in RB or (kend[0]=='c' and r['type'] in (HIGH,RURAL)):
            for j in range(5): s_=min((0 if kend in RB else 12)+24+j*34,L*.45); s_=L-s_ if flip else s_; p,rr,hw,_=at(r,[s_]); sd=1 if j%2 else -1; q=p[0]+rr[0]*sd*(hw[0]+1.6); lampat(q[0],q[1]-.05,q[2],-rr[0][0]*sd,-rr[0][2]*sd)
        if kend in RB:
            s_=L-19 if flip else 19.; p,rr,hw,_=at(r,[s_]); sd=-1 if flip else 1; q=p[0]+rr[0]*sd*(hw[0]+2.6); f=np.array([rr[0][2],0,-rr[0][0]])*(-1 if flip else 1); SIGNS.append((q,rr[0]*sd,-f,r['name']))     # se lee al entrar en la carretera
    n=len(r['k']); j=0
    while j<n:
        if abs(r['k'][j])>1/34:
            e=j
            while e<n and abs(r['k'][e])>1/34: e+=1
            sd=-1 if r['k'][(j+e)//2]>0 else 1
            for s_ in np.linspace(r['s'][j],r['s'][e-1],max(3,int((r['s'][e-1]-r['s'][j])/9))):
                p,rr,hw,_=at(r,[s_]); q=p[0]+rr[0]*sd*(hw[0]+1.7); inn=-rr[0]*sd; t=np.array([-inn[2],0,inn[0]]); 
                for dr in (1,): NEAR[ck(q[0],q[2])]['chevron'].quad(q-t*.45+UP*.75,q+t*.45+UP*.75,q+t*.45+UP*1.65,q-t*.45+UP*1.65,((0,1),(1,1),(1,0),(0,0)) if sd>0 else ((1,1),(0,1),(0,0),(1,0))); NEAR[ck(q[0],q[2])]['metal'].quad(q+t*.45-inn*.03+UP*.75,q-t*.45-inn*.03+UP*.75,q-t*.45-inn*.03+UP*1.65,q+t*.45-inn*.03+UP*1.65); NEAR[ck(q[0],q[2])]['metal'].tube(q-inn*.05-UP*.3,q-inn*.05+UP*1.6,.03,n=5)
            j=e
        j+=1
for r in ROADS:
    for k_ in ('bridge','tunnel'):
        if k_ not in r: continue
        s0,s1=r[k_]; nm='Puente de la Ría' if k_=='bridge' else 'Túnel del Cuervo'; SPANS.append((r,s0,s1,k_,nm))
        for s_,sd in ((s0-45,1),(s1+45,-1)): p,rr,hw,_=at(r,[s_]); q=p[0]+rr[0]*sd*(hw[0]+3.4); f=np.array([rr[0][2],0,-rr[0][0]])*sd; SIGNS.append((q,rr[0]*sd,-f,nm))
        if k_=='tunnel': portal(r,s0,1); portal(r,s1,-1); continue
        for j,s_ in enumerate(np.arange(s0+9,s1-4,26.)): p,rr,hw,_=at(r,[s_]); sd=1 if j%2 else -1; q=p[0]+rr[0]*sd*(hw[0]+.88); lampat(q[0],q[1]+.95,q[2],-rr[0][0]*sd,-rr[0][2]*sd)
        # puente atirantado: dos torres en H, tirantes a cada lado y pilas hasta el fondo
        Lb=s1-s0; W_=(.88,.88,.86,1.); D_=(.30,.32,.35,1.)
        for u in (.27,.73):
            p,rr,hw,_=at(r,[s0+Lb*u]); p,rr,o=p[0],rr[0],hw[0]+2.3; f=np.array([rr[2],0,-rr[0]]); key=ck(p[0],p[2]); m=RES[key]['paintbox']; H=34.
            for sd in (-1,1):
                A=p+rr*sd*o; B=p+rr*sd*1.9+UP*H; ax=B-A; ax/=np.linalg.norm(ax); xx=np.cross(ax,f); m.box((A+B)/2,(1.3,np.linalg.norm(B-A),1.9),xx,ax,f,col=W_); m.box(A-UP*8.5,(1.7,17.,2.5),rr,(0,1,0),-f,col=W_)
                NEAR[key]['metal'].tube(A+UP*.2-f*1.2,A+UP*.2+f*1.2,.05,n=5)
            m.box(p-UP*2.4,(2*o+1.2,1.4,1.9),rr,(0,1,0),-f,col=W_); m.box(p+UP*(H-.3),(5.4,2.2,2.2),rr,(0,1,0),-f,col=W_); m.box(p+UP*15,(2*(o-(o-1.9)*15/H),1.1,1.4),rr,(0,1,0),-f,col=W_); m.box(p-UP*14.5,(2*o+5,3.2,6.),rr,(0,1,0),-f,col=D_)
            for q in range(1,8):
                for dr in (-1,1):
                    s_=s0+Lb*u+dr*q*Lb*.0355; pc,rc,hc,_=at(r,[s_])
                    for sd in (-1,1): RES[key]['paintbox'].tube(p+rr*sd*1.9+UP*(H-1.2-(7-q)*1.5),pc[0]+rc[0]*sd*(hc[0]+1.0)+UP*.95,.07,n=4,col=(.80,.80,.78,1))
        for s_,dr in ((s0,-1),(s1,1)): p,rr,hw,_=at(r,[s_]); p,rr,o=p[0],rr[0],hw[0]+1.6; f=np.array([rr[2],0,-rr[0]])*dr; NEAR[ck(p[0],p[2])]['concrete'].box(p-UP*4.75+f*1.5,(2*o,9.3,3.4),rr,(0,1,0),-f,uvs=.5,skip=('-y',))      # estribos
names=[]
for q,rt,nrm,nm in SIGNS:
    if nm not in names: names.append(nm)
    k=names.index(nm); key=ck(q[0],q[2]); w=2.3; a,b=q-rt*w,q+rt*w; u0,v0=(k%2)/2,(k//2)/8; m=NEAR[key]['roadsign']
    if np.cross(b-a,UP)@nrm<0: a,b=b,a
    m.quad(a+UP*1.7,b+UP*1.7,b+UP*2.85,a+UP*2.85,((u0,v0+.125),(u0+.5,v0+.125),(u0+.5,v0),(u0,v0))); NEAR[key]['metal'].quad(b-nrm*.04+UP*1.7,a-nrm*.04+UP*1.7,a-nrm*.04+UP*2.85,b-nrm*.04+UP*2.85)
    for v in (-1.5,1.5): NEAR[key]['metal'].tube(q+rt*v-nrm*.07-UP*.6,q+rt*v-nrm*.07+UP*2.85,.06,n=6)
# ---- ciudad ----
def prect(key,mat,x0,x1,z0,z1,h,uvf,u2f,surf,where=None):          # rectángulo sobre el plano de la ciudad
    P=np.array([[x,float(plane(x,z))+h,z] for x,z in ((x0,z0),(x1,z0),(x1,z1),(x0,z1))]); I=orient(P,[0,1,2,0,2,3]); 
    if where is None: put(NEAR,key,mat,P,[(0,1,.022)]*4,[uvf(p[0],p[2]) for p in P],I,[u2f(p[0],p[2]) for p in P])
    else: where[mat].add(P,[(0,1,.022)]*4,[uvf(p[0],p[2]) for p in P],I,[u2f(p[0],p[2]) for p in P])
    if surf is not None: faces(key,surf,P,I)
def splitx(a,b,step=CH): 
    e=[a]+[v for v in np.arange(-HALF,HALF+1,step) if a+.01<v<b-.01]+[b]; return list(zip(e[:-1],e[1:]))
EDGES=[]
for (i,j) in [tuple(int(v) for v in k[1:].split('_')) for k in NODES if k[0]=='c']:
    x,z=CX[i],CZ[j]; a,b=hv(i)+4,hh(j)+4; prect(ck(x,z),'street',x-a,x+a,z-b,z+b,0.,lambda X,Z:(X,Z),lambda X,Z:(0,20.),ASPH)
def street(horizontal,fixed,a,b,hw,typ,s0):
    """Tramo recto entre dos cruces: paso de peatones, línea de detención y calzada."""
    seq=[(a,a+3.2,6),(a+3.2,a+3.9,0),(a+3.9,a+4.4,7),(a+4.4,b-4.4,typ),(b-4.4,b-3.9,9),(b-3.9,b-3.2,0),(b-3.2,b,6)]
    for p,q,t in seq:
        for p2,q2 in splitx(p,q):
            m=(p2+q2)/2
            if horizontal: prect(ck(m,fixed),'street',p2,q2,fixed-hw,fixed+hw,0.,lambda X,Z:(Z-fixed,X),lambda X,Z:(t,hw),ASPH)
            else: prect(ck(fixed,m),'street',fixed-hw,fixed+hw,p2,q2,0.,lambda X,Z:(-(X-fixed),Z),lambda X,Z:(t,hw),ASPH)
def furnish(horizontal,fixed,a,b,hw,typ):
    n=int((b-a)//30)
    for q in range(n+1):
        s=a+8+q*(b-a-16)/max(n,1); sd=1 if q%2 else -1; x,z=(s,fixed+sd*(hw+.7)) if horizontal else (fixed+sd*(hw+.7),s); lampat(x,float(plane(x,z))+.14,z,0 if horizontal else -sd,-sd if horizontal else 0)
    if typ==AVENUE:
        for s in np.arange(a+14,b-10,13.):
            for sd in (-1,1): x,z=(s,fixed+sd*(hw+2.)) if horizontal else (fixed+sd*(hw+2.),s); INS[ck(x,z)]['tree'].append([x,float(city_y(z))+.1,z,rng.uniform(.5,.66),rng.uniform(0,6.28),0])
for j in range(9):
    for i in range(12):
        if cut_h(i,j): continue
        a,b=CX[i]+hv(i)+4,CX[i+1]-hv(i+1)-4; t=AVENUE if hh(j)>6 else STREET; street(True,CZ[j],a,b,hh(j),t,a); furnish(True,CZ[j],a,b,hh(j),t); EDGES.append(dict(a=f'c{i}_{j}',b=f'c{i+1}_{j}',type=t,name=HN[j],p=np.array([[CX[i],city_y(CZ[j]),CZ[j]],[CX[i+1],city_y(CZ[j]),CZ[j]]],float),ia=hv(i)+4,ib=hv(i+1)+4))
for i in range(13):
    for j in range(8):
        if cut_v(i,j): continue
        a,b=CZ[j]+hh(j)+4,CZ[j+1]-hh(j+1)-4; t=AVENUE if hv(i)>6 else STREET; street(False,CX[i],a,b,hv(i),t,a); furnish(False,CX[i],a,b,hv(i),t); EDGES.append(dict(a=f'c{i}_{j}',b=f'c{i}_{j+1}',type=t,name=VN[i],p=np.array([[CX[i],city_y(CZ[j]),CZ[j]],[CX[i],city_y(CZ[j+1]),CZ[j+1]]],float),ia=hh(j)+4,ib=hh(j+1)+4))
EDGES2=[]                                                         # calles del polígono: van al final de la lista para no mover los números de las demás
node_=lambda i,j: [CX[i],float(plane(CX[i],CZ[j])),CZ[j]]
for j,nm in ((5,'Calle de la Fundición'),(6,'Calle de los Talleres')):
    for i0,i1 in ((15,14),(14,13),(13,0)): a,b=CX[i0]+hv(i0)+4,CX[i1]-hv(i1)-4; street(True,CZ[j],a,b,hh(j),STREET,a); furnish(True,CZ[j],a,b,hh(j),STREET); EDGES2.append(dict(a=f'c{i0}_{j}',b=f'c{i1}_{j}',type=STREET,name=nm,p=np.array([node_(i0,j),node_(i1,j)]),ia=hv(i0)+4,ib=hv(i1)+4))
for i in (13,14,15): a,b=CZ[5]+hh(5)+4,CZ[6]-hh(6)-4; street(False,CX[i],a,b,hv(i),STREET,a); furnish(False,CX[i],a,b,hv(i),STREET); EDGES2.append(dict(a=f'c{i}_5',b=f'c{i}_6',type=STREET,name=VN[i],p=np.array([node_(i,5),node_(i,6)]),ia=hh(5)+4,ib=hh(6)+4))
def octagon(x0,x1,z0,z1,c): return np.array([(x0+c,z0),(x1-c,z0),(x1,z0+c),(x1,z1-c),(x1-c,z1),(x0+c,z1),(x0,z1-c),(x0,z0+c)])
def slab(x0,x1,z0,z1,c=4.,h=.14,far=True):                        # manzana elevada con bordillo achaflanado
    q=octagon(x0,x1,z0,z1,c); key=ck((x0+x1)/2,(z0+z1)/2); y=plane(q[:,0],q[:,1]); P=np.stack([q[:,0],y+h,q[:,1]],-1); I=orient(P,[[0,k,k+1] for k in range(1,7)]); put(NEAR,key,'pavement',P,[(0,1,.022)]*8,[(0,p[0]) for p in P],I,[(p[2]+5000,1.) for p in P]); faces(key,CONC,P,I)
    o=octagon(x0-.24,x1+.24,z0-.24,z1+.24,c+.1); O=np.stack([o[:,0],plane(o[:,0],o[:,1])-.03,o[:,1]],-1); A=np.vstack([P,P[:1]]); B=np.vstack([O,O[:1]]); s=np.arange(9.); ribbon(key,'pavement',A,B,0*s,0*s,s,np.zeros((18,2)),CONC)
    if far: FAR['farblock'].add(P-UP*.05,[(0,1,.022)]*8,[(p[0],p[2]) for p in P],I)
tint=[(.62,.60,.57),(.46,.45,.45),(.70,.62,.50),(.52,.38,.30),(.36,.40,.46),(.75,.74,.71),(.30,.33,.37),(.58,.50,.44),(.72,.55,.38),(.80,.78,.72)]
BLD=[]
def tower(c,ux,uz,a,b,h_,base=None,st=None,col=None,shop=True,roof=None):
    c,ux,uz=[np.asarray(v,float) for v in (c,ux,uz)]; Q0=[c+ux*a*i_+uz*b*j_ for i_,j_ in ((-1,-1),(1,-1),(1,1),(-1,1))]
    g=city_y(np.array([q[1] for q in Q0])) if base is None else tri_h([q[0] for q in Q0],[q[1] for q in Q0])[0]; y0,y1=float(g.min())-1.,float(g.max())+(.14 if base is None else .1); key=ck(*c); m=RES[key]['facade']; off=0. if shop else 4.4
    st_=float(rng.integers(0,4)) if st is None else float(st); sd_=rng.random(); col=np.array(tint[rng.integers(0,len(tint))] if col is None else col)*rng.uniform(.85,1.12); lv=[(1.,0.,h_)]
    if h_>34 and rng.random()<.75: k_=rng.uniform(.5,.78); lv=[(1.,0.,h_*k_),(rng.uniform(.6,.82),h_*k_,h_)]
    if h_>80 and rng.random()<.6: lv=[(1.,0.,h_*.45),(.8,h_*.45,h_*.8),(.55,h_*.8,h_)]
    for f_,lo,hi in lv:
        Q=[c+ux*a*f_*i_+uz*b*f_*j_ for i_,j_ in ((-1,-1),(1,-1),(1,1),(-1,1))]; ya=y0 if lo==0 else y1+lo; yb=y1+hi
        for j in range(4):
            A_,B_=Q[j],Q[(j+1)%4]; w_=np.hypot(*(B_-A_)); n_=np.array([(B_-A_)[1],0,-(B_-A_)[0]])/w_; w_=max(1,round(w_/3.2))*3.2; p_=[[A_[0],ya,A_[1]],[B_[0],ya,B_[1]],[B_[0],yb,B_[1]],[A_[0],yb,A_[1]]]; f0=1 if np.cross(np.subtract(p_[1],p_[0]),np.subtract(p_[3],p_[0]))@n_>0 else 0
            m.add(p_,[n_]*4,[(0,ya-y1+off),(w_,ya-y1+off),(w_,yb-y1+off),(0,yb-y1+off)],[0,1,2,0,2,3] if f0 else [0,2,1,0,3,2],[(hi+off,st_+sd_*.98)]*4,[(*col,1)]*4)
        if roof is None: p_=[[v[0],yb,v[1]] for v in Q]; m.add(p_,[(0,1,0)]*4,[(0,0)]*4,orient(p_,[0,1,2,0,2,3]),[(-1,0)]*4,[(.30,.30,.30,1)]*4)
    if roof is not None:                                          # tejado a dos aguas
        e=.45; rh=b*.62; yb=y1+h_; R=lambda i_,j_: c+ux*(a+e)*i_+uz*(b+e)*j_; ea=yb-e*.62
        ridge=[np.array([*(c+ux*(a+e)*i_),0.]) for i_ in (-1,1)]; ra,rb_=[np.array([q[0],yb+rh,q[1]]) for q in ridge]
        for j_ in (-1,1):
            p_=np.array([[R(-1,j_)[0],ea,R(-1,j_)[1]],[R(1,j_)[0],ea,R(1,j_)[1]],rb_,ra]); n_=np.cross(p_[1]-p_[0],p_[3]-p_[0]); n_/=np.linalg.norm(n_); n_*=np.sign(n_[1]); m.add(p_,[n_]*4,[(0,0)]*4,orient(p_,[0,1,2,0,2,3]),[(-1,0)]*4,[(*roof,1)]*4)
        for i_ in (-1,1):
            q=[c+ux*a*i_-uz*b,c+ux*a*i_+uz*b]; t=c+ux*a*i_; p_=np.array([[q[0][0],yb,q[0][1]],[q[1][0],yb,q[1][1]],[t[0],yb+rh,t[1]]]); n_=np.array([ux[0]*i_,0,ux[1]*i_]); I=[0,1,2] if np.cross(p_[1]-p_[0],p_[2]-p_[0])@n_>0 else [0,2,1]; m.add(p_,[n_]*3,[(0,0)]*3,I,[(-1,0)]*3,[(*col,1)]*3)
    elif h_>16:
        f_=lv[-1][0]; k_=rng.uniform(.22,.4); o_=c+ux*a*f_*rng.uniform(-.35,.35); hh_=rng.uniform(2,4.5); q=Mesh(); q.box((o_[0],y1+h_+hh_/2,o_[1]),(a*f_*k_*2,hh_,b*f_*k_*2),(ux[0],0,ux[1]),(0,1,0),(uz[0],0,uz[1]),skip=('-y',)); p_,n_,u_,_,_,ix=q.arrays(); m.add(p_,n_,u_*0,ix,[(-1,0)]*len(p_),[(.38,.39,.41,1)]*len(p_))
    q0=np.array([[v[0],y0,v[1]] for v in Q0+Q0[:1]]); wall(key,None,q0,0,13.,vis=False); BLD.append((c[0],c[1],np.hypot(a,b)))
core=lambda x,z: np.exp(-((x-60)/330)**2-((z-1040)/250)**2)
ex=np.array([1.,0]); ez=np.array([0,1.])
SPECIAL={(4,4):'plaza',(6,4):'garaje',(2,2):'plaza',(9,6):'plaza'}
for i in range(12):
    for j in range(8):
        if i in (7,8) and j in (1,2):
            if (i,j)!=(7,1): continue
            x0,x1,z0,z1=CX[7]+hv(7),CX[9]-hv(9),CZ[1]+hh(1),CZ[3]-hh(3); slab(x0,x1,z0,z1); key=ck((x0+x1)/2,(z0+z1)/2)      # parque: césped, paseos, estanque y árboles
            for a0,a1,b0,b1 in ((x0+5,(x0+x1)/2-4,z0+5,(z0+z1)/2-4),((x0+x1)/2+4,x1-5,z0+5,(z0+z1)/2-4),(x0+5,(x0+x1)/2-4,(z0+z1)/2+4,z1-5),((x0+x1)/2+4,x1-5,(z0+z1)/2+4,z1-5)):
                prect(key,'verge',a0,a1,b0,b1,.17,lambda X,Z:(X,Z),lambda X,Z:(8.,1.),GRASS)
                for _ in range(46): x,z=rng.uniform(a0+2,a1-2),rng.uniform(b0+2,b1-2); INS[ck(x,z)]['tree'].append([x,float(city_y(z))+.1,z,rng.uniform(.7,1.15),rng.uniform(0,6.28),int(rng.random()<.25)])
            continue
        x0,x1,z0,z1=CX[i]+hv(i),CX[i+1]-hv(i+1),CZ[j]+hh(j),CZ[j+1]-hh(j+1); slab(x0,x1,z0,z1); W,D_=x1-x0-7.6,z1-z0-7.6; cx,cz=(x0+x1)/2,(z0+z1)/2; kind=SPECIAL.get((i,j)); key=ck(cx,cz)
        if kind=='plaza':
            for sx in (-1,1):
                for sz in (-1,1):
                    prect(key,'verge',cx+sx*8,cx+sx*(W/2-6),cz+sz*8,cz+sz*(D_/2-6),.17,lambda X,Z:(X,Z),lambda X,Z:(8.,1.),GRASS)
                    for _ in range(7): x,z=cx+sx*rng.uniform(10,W/2-8),cz+sz*rng.uniform(10,D_/2-8); INS[ck(x,z)]['tree'].append([x,float(city_y(z))+.1,z,rng.uniform(.6,.95),rng.uniform(0,6.28),0])
            y=float(city_y(cz))+.14; m=RES[key]['stone']; th=np.linspace(0,2*np.pi,25); 
            for q in range(3): m.box((cx,y+.2+q*.35,cz),(9-q*2,.4,9-q*2))
            m.tube((cx,y+1.,cz),(cx,y+15,cz),1.1,.7,n=12); m.box((cx,y+15.6,cz),(2.6,1.2,2.6)); m.tube((cx,y+16,cz),(cx,y+19,cz),.8,.02,n=10); wall(key,None,np.array([[cx+4.4*a,y,cz+4.4*b] for a,b in ((-1,-1),(1,-1),(1,1),(-1,1),(-1,-1))]),-.3,3.,vis=False); continue
        if kind=='garaje':
            y=float(city_y(cz))+.14; tower((cx,cz-14),ex,ez,30,16,9.5,st=2,col=(.16,.17,.18)); GARAGE=(cx,cz+22); m=RES[key]['garagelight']; m.box((cx,y+8.6,cz+2.4),(52,.5,.25)); prect(key,'street',cx-34,cx+34,cz+6,z1+.3,.16,lambda X,Z:(X,Z),lambda X,Z:(0,20.),ASPH); continue
        dp=min(24.,D_/2-4); w0=cx-W/2
        lots=[]
        for sz in (-1,1):
            x=w0
            while x<w0+W-9:
                w=min(rng.uniform(17,32),w0+W-x); w=w0+W-x if w0+W-x-w<11 else w; lots.append((x+w/2,cz+sz*(D_/2-dp/2),w/2,dp/2)); x+=w
        mid=D_-2*dp
        if mid>14:
            for sx in (-1,1): lots.append((cx+sx*(W/2-10),cz,10.,mid/2))
        for x,z,a,b in lots:
            c_=core(x,z); h=float(np.clip(rng.lognormal(np.log(13+34*c_),.36),8.5,62+90*c_)); 
            if c_>.55 and rng.random()<.16: h=rng.uniform(78,150)
            tower((x,z),ex,ez,a-.02,b-.02,round(h/3.45)*3.45+4.9)
print(len(BLD),'edificios en la ciudad')
# aceras de ronda, paseo marítimo, dique y muelles
opens={'N':[(CX[6],hv(6)+4),(CX[2],hv(2)+4)],'E':[(CZ[4],HWID[AVENUE]+4),(CZ[8],HWID[AVENUE]+4)],'W':[(CZ[4],HWID[AVENUE]+4),(CZ[8],HWID[AVENUE]+4),(CZ[5],hh(5)+4),(CZ[6],hh(6)+4)]}
def gaps(a,b,op):
    out=[]; q=a
    for c,w in sorted(op):
        if c-w>q: out.append((q,min(c-w,b)))
        q=max(q,c+w)
    if q<b: out.append((q,b))
    return out
for a,b in gaps(-732.,732.,opens['N']):
    for p,q in splitx(a,b): slab(p,q,CZ[0]-hh(0)-4,CZ[0]-hh(0),c=.01,far=False)
for sd,k in ((1,'E'),(-1,'W')):
    for a,b in gaps(CZ[0]-hh(0),CZ[8]+8,opens[k]):
        for p,q in splitx(a,b): xx=sorted((sd*(720+8),sd*(720+12))); slab(xx[0],xx[1],p,q,c=.01,far=False)
PIER=[(-300.,8.,120.),(120.,12.,190.),(430.,8.,120.)]; sea_z=1501.
for p,q in splitx(-732,732): slab(p,q,CZ[8]+8,sea_z,c=.01)
ys=float(city_y(sea_z))+.14
for a,b in gaps(-732.,732.,[(x,w) for x,w,_ in PIER]):
    for p,q in splitx(a,b): Q=np.array([[p,ys,sea_z],[q,ys,sea_z]]); wall(ck((p+q)/2,1490),'concrete',Q[::-1],-12,.0,surf=None); wall(ck((p+q)/2,1490),'stone',Q[::-1]+[0,0,-.3],-.1,.95); wall(ck((p+q)/2,1490),'stone',Q,-.1,.95,surf=None); key=ck((p+q)/2,1490); ribbon(key,'stone',Q+[0,.95,-.3],Q+[0,.95,0],0*np.ones(2),.3*np.ones(2),Q[:,0]*.5)
for x,w,L in PIER:
    key=ck(x,sea_z+20); A=np.array([[x-w,ys,sea_z],[x-w,ys,sea_z+L]]); B=A+[2*w,0,0]; s=np.array([0.,L]); ribbon(key,'pavement',A,B,0*s,0*s,s,np.array([[5.,1],[5,1],[5+2*w,1],[5+2*w,1]]),CONC)
    for Q,o in ((A,-1),(B,1),(np.array([[x-w,ys,sea_z+L],[x+w,ys,sea_z+L]]),0)): wall(key,'concrete',Q if o<0 or o==0 else Q[::-1],-12,.45); wall(key,None,Q,0,1.,vis=False)
    for a in np.arange(12,L-4,30): lampat(x-w+.5,ys,sea_z+a,1,0)
CN=[(.62,.12,.07),(.08,.24,.42),(.70,.42,.06),(.12,.34,.20),(.55,.56,.58)]
for x,z0,n in ((120,1560,3),(120,1610,3)):                        # contenedores y grúas en el muelle grande
    for q in range(n):
        for lv in range(rng.integers(1,4)): c=(x+7,ys+1.3+lv*2.6,z0+q*12.8); m=RES[ck(x,sea_z+20)]['paintbox']; m.box(c,(2.44,2.58,12.1),col=(*CN[rng.integers(0,5)],1),skip=('-y',))
        wall(ck(x,sea_z+20),None,np.array([[x+5.7,ys,z0+q*12.8-6],[x+5.7,ys,z0+q*12.8+6],[x+8.3,ys,z0+q*12.8+6]]),0,3,vis=False)
for z in (1545.,1660.):
    m=RES[ck(120,sea_z+20)]['paintbox']; c=(.75,.30,.05,1)
    for dx in (-11,11):
        for dz in (-6,6): m.box((120+dx,ys+13,z+dz),(1.,26,1.),col=c)
    m.box((120+14,ys+26.5,z),(64,1.6,3),col=c); m.box((112,ys+24,z),(5,4,4),col=(.8,.8,.8,1)); m.tube((120+5,ys+27,z),(120+5,ys+38,z),.6,.4,col=c); m.tube((125,ys+38,z),(163,ys+27,z),.18,col=c); m.tube((125,ys+38,z),(100,ys+27,z),.18,col=c)
# ---- aeródromo ----
y=RW['y']; 
for a,b in splitx(RW['x0'],RW['x1'],160): key=ck((a+b)/2,RW['z']); P=np.array([[a,y,RW['z']],[b,y,RW['z']]]); s=np.array([a,b])-RW['x0']; h=np.array([20.,20.]); u2=np.tile([8.,20.],(4,1)); ribbon(key,'street',P-[0,0,20],P,-h,0*h,s,u2,ASPH); ribbon(key,'street',P,P+[0,0,20],0*h,h,s,u2,ASPH)
AP=(-890.,-450.,170.,312.)
for a,b in splitx(AP[0],AP[1]):
    for c,d in splitx(AP[2],AP[3]): key=ck((a+b)/2,(c+d)/2); P=np.array([[a,y,c],[b,y,c],[b,y,d],[a,y,d]]); I=orient(P,[0,1,2,0,2,3]); put(NEAR,key,'street',P,[(0,1,0)]*4,P[:,[0,2]],I,[(0,20.)]*4); faces(key,ASPH,P,I)
def rim(x0,x1,z0,z1,skip=()):                                    # borde de hierba del aeródromo
    for (a,b,o) in (((x0,z0),(x1,z0),(0,-1)),((x1,z0),(x1,z1),(1,0)),((x1,z1),(x0,z1),(0,1)),((x0,z1),(x0,z0),(-1,0))):
        n=max(1,int(np.hypot(b[0]-a[0],b[1]-a[1])//80)); 
        for q in range(n):
            f=lambda t:np.array([a[0]+(b[0]-a[0])*t,y,a[1]+(b[1]-a[1])*t]); A=np.array([f(q/n),f((q+1)/n)]); B=A+np.array([o[0]*5,-.5,o[1]*5]); m_=A.mean(0); s=np.array([0,1.]); 
            ribbon(ck(m_[0],m_[2]),'verge',A,B,0*s,5+0*s,s*80,np.array([[0,1],[0,1],[5,1],[5,1.]]),GRASS)
rim(RW['x0'],RW['x1'],RW['z']-20,RW['z']+20); rim(*AP)
for x in (-850,-790,-730): 
    key=ck(x,330); m=RES[key]['paintbox']; th=np.linspace(0,np.pi,13); n=13; A=np.stack([x-26*np.cos(th),y+13*np.sin(th),np.full(n,316.)],-1); B=A+[0,0,38]; nn=np.stack([-np.cos(th),np.sin(th),0*th],-1); m.add(np.concatenate([A,B]),np.concatenate([nn,nn]),np.zeros((26,2)),np.concatenate([[(k,k+1,k+13),(k+1,k+14,k+13)] for k in range(12)]).reshape(-1),None,[(.62,.64,.66,1)]*26); m.add(np.concatenate([A,B]),np.concatenate([-nn,-nn]),np.zeros((26,2)),np.concatenate([[(k,k+13,k+1),(k+1,k+13,k+14)] for k in range(12)]).reshape(-1),None,[(.35,.36,.38,1)]*26)
    P=np.concatenate([B,[[x,y,354]]]); m.add(P,[(0,0,-1)]*14,np.zeros((14,2)),np.array([(k,k+1,13) for k in range(12)]).reshape(-1),None,[(.4,.41,.43,1)]*14); m.add(P,[(0,0,1)]*14,np.zeros((14,2)),np.array([(k+1,k,13) for k in range(12)]).reshape(-1),None,[(.5,.51,.53,1)]*14)
    for q in (x-26,x+26): wall(key,None,np.array([[q,y,316.],[q,y,354]]),-1,6,vis=False)
    wall(key,None,np.array([[x-26,y,354.],[x+26,y,354]]),-1,6,vis=False); PF=np.array([[x-26,y,312.],[x+26,y,312],[x+26,y,354],[x-26,y,354]]); I=orient(PF,[0,1,2,0,2,3]); put(NEAR,key,'pavement',PF,[(0,1,0)]*4,PF[:,[0,2]],I,[(5+p[2],1.) for p in PF]); faces(key,CONC,PF,I)
key=ck(-640,330); RES[key]['white'].box((-640,y+9,332),(8,18,8)); RES[key]['glassdark'].box((-640,y+20,332),(12,4,12)); RES[key]['white'].box((-640,y+22.4,332),(13.5,.8,13.5)); wall(key,None,np.array([[-640+4*a,y,332+4*b] for a,b in ((-1,-1),(1,-1),(1,1),(-1,1),(-1,-1))]),-1,6,vis=False)
# ---- faro, aerogeneradores, iglesia y casas ----
def ground(x,z): return float(tri_h([x],[z])[0][0])
LH=(2660.,1755.); gy=ground(*LH); key=ck(*LH); m=RES[key]['paintbox']; W_=(.86,.86,.84,1); R_=(.62,.08,.05,1)
for q in range(6): m.tube((LH[0],gy-1+q*5,LH[1]),(LH[0],gy+4+q*5,LH[1]),4-q*.32,4-(q+1)*.32,n=20,col=R_ if q%2 else W_)
m.tube((LH[0],gy+29,LH[1]),(LH[0],gy+29.5,LH[1]),3.4,3.4,n=20,col=(.2,.2,.2,1),cap=True); RES[key]['garagelight'].tube((LH[0],gy+29.5,LH[1]),(LH[0],gy+32.4,LH[1]),1.3,1.3,n=14); m.tube((LH[0],gy+32.4,LH[1]),(LH[0],gy+34.6,LH[1]),2.,.1,n=16,col=R_); th=np.linspace(0,2*np.pi,9); wall(key,None,np.stack([LH[0]+4*np.cos(th),np.full(9,gy),LH[1]+4*np.sin(th)],-1),-2,8,vis=False)
TURB=[]
for x,z in ((-2500,-700),(-2620,-960),(-2440,-1180),(-2700,-1300),(2900,-300),(2960,-760),(2930,-1160)): TURB.append([x,ground(x,z),z])
def clear(x,z,rad): d,i=tree.query([x,z]); return d-ahw[i]>rad and all(np.hypot(x-b[0],z-b[1])>rad+b[2]+1.5 for b in BLD[-160:]) and coast(np.array(x),np.array(z))>35 and not(abs(x)<790 and z>530) and not(-1740<x<-300 and 90<z<380) and not(EST[0]-14<x<EST[1] and EST[2]-14<z<EST[3]+14)
ROOF=[(.36,.13,.07),(.40,.17,.09),(.30,.12,.08)]; WHITE=[(.80,.78,.73),(.74,.66,.52),(.78,.72,.62),(.66,.50,.38)]
n0=len(BLD); vc=np.array(RB['V'],float)
for r in ROADS:
    if r['type'] in (HIGH,): continue
    for s_ in np.arange(20,r['s'][-1]-10,21.):
        for sd in (-1,1):
            p,rr,hw,_=at(r,[s_]); p,rr=p[0],rr[0]; vd=np.hypot(p[0]-vc[0],p[2]-vc[1]); cd=max(abs(p[0])-740,540-p[2],0)
            pr=.92*(vd<330)+.5*(330<=vd<560)+(.62 if cd<330 else 0)+.035
            if rng.random()>pr or (r['type']==PASS and vd>400): continue
            a,b=rng.uniform(5,8),rng.uniform(4.2,6); o=hw[0]+rng.uniform(4.5,9)+b; q=p+rr*sd*o; f=np.array([rr[2],-rr[0]])
            if not clear(q[0],q[2],b+1.): continue
            g=[ground(q[0]+f[0]*u*a+rr[0]*v*b,q[2]+f[1]*u*a+rr[2]*v*b) for u in (-1,1) for v in (-1,1)]
            if max(g)-min(g)>2.6: continue
            tower((q[0],q[2]),f,np.array([rr[0],rr[2]]),a,b,rng.choice([3.5,6.9,6.9]),base=1,st=0,col=WHITE[rng.integers(0,4)],shop=False,roof=ROOF[rng.integers(0,3)])
q=vc+np.array([58.,38.]); g=ground(*q); tower(q,ex,ez,13,7,9.,base=1,st=0,col=(.78,.74,.66),shop=False,roof=ROOF[0]); tower(q+[-16.5,0],ex,ez,3.4,3.4,23.,base=1,st=0,col=(.78,.74,.66),shop=False,roof=ROOF[0]); print(len(BLD)-n0,'casas')
CYCLE=26.
for k in [k for k in NODES if k[0]=='c']:                          # semáforos: uno por acceso, a la derecha del que llega
    i,j=[int(v) for v in k[1:].split('_')]; x,z=CX[i],CZ[j]; ph=((i*5+j*3)%8)/8*CYCLE
    for f in ((1,0),(-1,0),(0,1),(0,-1)):
        near=[e for e in EDGES+EDGES2 if k in (e['a'],e['b'])]; ax=0 if f[0] else 1; o=(i-f[0],j-f[1]); oth=lambda e: NODES[e['b'] if e['a']==k else e['a']]; has=any(np.sign(np.round([x-oth(e)[0],z-oth(e)[1]])).tolist()==list(f) for e in near) or any(k in (r['a'],r['b']) and ((f[0]!=0 and i==(0 if f[0]>0 else 12)) or (f[1]>0 and j==0)) for r in ROADS)
        if not has: continue
        hwx=hh(j) if f[0] else hv(i); cr=hv(i) if f[0] else hh(j); rt=(-f[1],f[0]); px,pz=x-f[0]*(cr+4+3.6)+rt[0]*(hwx+.6),z-f[1]*(cr+4+3.6)+rt[1]*(hwx+.6); INS[ck(px,pz)]['signal'].append([px,float(plane(px,pz))+.14,pz,np.arctan2(-f[0],-f[1]),ax,ph])
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),"gen_world_ind.py"),encoding="utf-8").read())
