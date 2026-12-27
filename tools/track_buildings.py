# Se ejecuta dentro de build_track.py (comparte su espacio de nombres): boxes, tribunas, pórticos, carteles, farolas y vegetación.
OBJ={}; INST={}
UP=np.array([0,1.,0])
ii_=lambda s_: int(round((s_%LEN)/DSr))%N
def fr(s_):                                                      # marco local en s: posición del eje, avance, derecha
    a=(s_%LEN)/DSr; i=int(a)%N; j=(i+1)%N; t=a-int(a); p=np.array([X[i]*(1-t)+X[j]*t,H[i]*(1-t)+H[j]*t,Z[i]*(1-t)+Z[j]*t])
    fw=np.array([tx[i],0,tz[i]]); r_=np.array([rx[i],0,rz[i]]); return p,fw,r_,HW[i],i
def gp(s_,side,d,h_=0.):                                         # punto a d metros del borde de pista
    p,fw,r_,w,i=fr(s_); q=p+r_*side*(w+d); q[1]=verge_h(np.array([i]),side,np.array([min(d,LIM[side][i])]))[0]+h_; return q
def solid(a,b): M_('col_solid','col').add(a,np.zeros_like(a),np.zeros((len(a),2)),b)
def boxs(node,mat,c,size,X_=(1,0,0),Z_=(0,0,1),col=None,sol=False,skip=(),uvs=1.):
    M_(node,mat).box(c,size,X_,(0,1,0),Z_,uvs,skip,col)
    if sol: t=Mesh(); t.box(c,size,X_,(0,1,0),Z_); p,_,_,_,_,i=t.arrays(); solid(p,i)
OBJ['pit_boxes']=[]
if True:                                                         # ---- edificio de boxes ----
    sd=P['side']; b0,nb,bw=150.,P['boxes']*2,12.5; front=21.; dep=12.5
    base=gp(b0+nb*bw/2,sd,front)[1]
    for b in range(nb):
        s_=b0+(b+.5)*bw; p,fw,r_,w,i=fr(s_); nd=f'pitbld_{b//4:02d}'; o=gp(s_,sd,front); o[1]=base-.05; out=-r_*sd; inn=-out; F_=fw
        cen=o+inn*dep/2
        # planta baja: pilares, dintel, garaje con fondo
        for e_ in (-1,1): boxs(nd,'white',o+F_*e_*(bw/2-.35)+inn*.25+UP*2.4,(.7,4.8,.5),F_,inn)
        boxs(nd,'white',o+inn*.25+UP*4.35,(bw,.9,.5),F_,inn)
        boxs(nd,'garage',o+inn*(dep-1.)+UP*2.2,(bw,4.4,.2),F_,inn)
        for e_ in (-1,1): boxs(nd,'garage',o+F_*e_*(bw/2-.1)+inn*dep/2+UP*2.2,(.2,4.4,dep),F_,inn)
        boxs(nd,'garage',cen+UP*4.45,(bw,.12,dep),F_,inn)
        boxs(nd,'garagelight',o+inn*4+UP*4.36,(bw*.7,.05,.25),F_,inn); boxs(nd,'garagelight',o+inn*8+UP*4.36,(bw*.7,.05,.25),F_,inn)
        for e_ in (-1,1): boxs(nd,'toolbox',o+F_*e_*(bw/2-.75)+inn*(dep-3)+UP*.5,(.7,1.,3.2),F_,inn)
        # planta alta acristalada y cubierta volada
        boxs(nd,'glassdark',o+inn*2.2+UP*6.6,(bw,3.4,.1),F_,inn)
        for e_ in np.linspace(-.5,.5,6)[:-1]: boxs(nd,'metal',o+F_*e_*bw+inn*2.12+UP*6.6,(.09,3.4,.14),F_,inn)
        boxs(nd,'white',cen+UP*4.95,(bw,.3,dep+.6),F_,inn); boxs(nd,'white',cen+UP*8.45,(bw,.35,dep+2.4),F_,inn); boxs(nd,'rail',o+UP*5.65-inn*.2,(bw,.05,.05),F_,inn); boxs(nd,'rail',o+UP*5.4-inn*.2,(bw,.03,.03),F_,inn)
        boxs(nd,'white',o+inn*(dep-.1)+UP*4.2,(bw,8.4,.2),F_,inn)
        # rótulo con número de box
        a_=o+out*.03+UP*3.95; n0=(b%12)/12
        m=M_(nd,'pitsign'); q0=a_-F_*bw/2; q1=a_+F_*bw/2
        if sd>0: q0,q1=q0,q1
        # visto desde la pista (mirando a la derecha), la izquierda del cartel es el avance
        m.quad(q1,q0,q0+UP*.8,q1+UP*.8,((0,(b%8+1)/8),(1,(b%8+1)/8),(1,(b%8)/8),(0,(b%8)/8)))
        if b%2==0: OBJ['pit_boxes'].append(round(s_,1))
    s_=b0+nb*bw/2; p,fw,r_,w,i=fr(s_); o=gp(s_,sd,front+dep/2); o[1]=base
    t=Mesh(); t.box(o+r_*sd*(dep/2-.3)+UP*4,(nb*bw,9,.6),fw,UP,r_*sd); p_,_,_,_,_,ix=t.arrays(); solid(p_,ix)
    for b in range(nb+1):
        o=gp(b0+b*bw,sd,front+dep/2); o[1]=base; t=Mesh(); t.box(o+UP*4,(.5,9,dep),fw,UP,r_*sd); p_,_,_,_,_,ix=t.arrays(); solid(p_,ix)
    # torre de control
    o=gp(b0+nb*bw+9,sd,front+7); o[1]=base
    boxs('tower','white',o+UP*9,(9,18,9),fw,r_*sd,sol=True); boxs('tower','glassdark',o+UP*20,(12,4,12),fw,r_*sd); boxs('tower','white',o+UP*22.3,(13.5,.6,13.5),fw,r_*sd); boxs('tower','white',o+UP*17.9,(12.6,.5,12.6),fw,r_*sd)
    for y in range(3,17,3): boxs('tower','glassdark',o+UP*y,(9.1,1.2,9.1),fw,r_*sd)
    # muro de boxes con puestos de mando
    a,b_=P['lane'][0]+18,P['lane'][1]-14; ss=np.arange(a,b_,4.)
    for j,s_ in enumerate(ss):
        o=gp(s_+2,sd,6.5); boxs(f'pitwall_{j//12:02d}','concrete',o+UP*.5,(4.02,1.1,.35),fw,r_*sd,sol=True,uvs=.5)
        if j%6==2:
            q_=gp(s_+2,sd,7.7); boxs(f'pitwall_{j//12:02d}','metal',q_+UP*1.0,(2.6,.08,.9),fw,r_*sd); boxs(f'pitwall_{j//12:02d}','white',q_+UP*2.5,(3.2,.1,1.7),fw,r_*sd); boxs(f'pitwall_{j//12:02d}','screen',q_+UP*1.7-r_*sd*.35,(2.4,.5,.06),fw,r_*sd)
            for e_ in (-1.3,1.3): boxs(f'pitwall_{j//12:02d}','metal',q_+fw*e_+r_*sd*.4+UP*1.25,(.07,2.5,.07),fw,r_*sd)
        else: boxs(f'pitwall_{j//12:02d}','fence',o+UP*1.6,(4.,1.1,.02),fw,r_*sd,skip=('+x','-x','+y','-y'))
# ---- tribunas ----
crowd=[]
for k_,G in enumerate(T['stands']):
    sd=G['side']; ss=np.arange(G['s'][0],G['s'][1]+.1,2.); rows=G['rows']; nd=f'stand_{k_}'; pts=[]; 
    F_=[fr(s_) for s_ in ss]; L=np.array([LIM[sd][f_[4]] for f_ in F_]); off=L.max()+3.2 if len(ss) else 0
    b_=np.array([f_[0]+f_[2]*sd*(f_[3]+off) for f_ in F_]); base=max(gp(s_,sd,l)[1] for s_,l in zip(ss,L)); b_[:,1]=base; out=np.array([f_[2]*sd for f_ in F_]); fwd=np.array([f_[1] for f_ in F_]); m_=len(ss); fl_=sd>0
    acc=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(b_,axis=0),axis=1))])
    def face(mat,d0,h0,d1,h1,fl=None,col=None,uvw=1.):
        A_=b_+out*d0+UP*h0; B_=b_+out*d1+UP*h1; Q=np.stack([A_,B_],1); w_=np.hypot(d1-d0,h1-h0); U=np.stack([np.stack([acc*uvw,np.zeros(m_)],-1),np.stack([acc*uvw,np.full(m_,w_*uvw)],-1)],1)
        M_(nd,mat).grid(Q,U,None,None if col is None else np.tile(col,(m_,2,1)),None,flip=fl_ if fl is None else fl)
    face('concrete',0,-2.5,0,1.7,uvw=.5); dp,rs=.86,.43
    pal=[(.85,.16,.1,1),(.92,.92,.9,1),(.1,.16,.3,1)]
    for r_i in range(rows):
        d,hh=r_i*dp,1.7+r_i*rs; face('concrete',d,hh,d+dp,hh,uvw=.5); face('concrete',d+dp,hh,d+dp,hh+rs,uvw=.5)
        c_=pal[(r_i//4+k_)%3]; face('seat',d+.30,hh+.40,d+.72,hh+.42,col=c_); face('seat',d+.72,hh+.42,d+.80,hh+.86,col=c_); face('seat',d+.30,hh+.33,d+.30,hh+.40,col=c_)
        for j in np.arange(.3,acc[-1]-.3,.56):
            aisle=(j%14)<1.3
            if aisle or rng.random()>.70: continue
            q_=np.array([np.interp(j,acc,b_[:,c]) for c in range(3)]); jj=min(int(j/2),m_-1); q_=q_+out[jj]*(d+.48)+UP*(hh+.0); crowd.append([*q_,np.arctan2(out[jj][0],out[jj][2]),rng.random(),k_])
    D_,HH=rows*dp,1.7+rows*rs
    face('white',D_,HH,D_,-2.5,fl=not fl_ if False else fl_); face('white',D_,HH+1.1,D_,HH); 
    for e_ in (0,-1):                                            # laterales
        pr=[(0,-2.5),(0,1.7)]+[v for r_i in range(rows) for v in ((r_i*dp+dp,1.7+r_i*rs),(r_i*dp+dp,1.7+(r_i+1)*rs))]+[(D_,-2.5)]
        Q=np.array([b_[e_]+out[e_]*d+UP*hh for d,hh in pr]); n_=len(Q); up_=np.array([b_[e_]+out[e_]*d+UP*-2.5 for d,hh in pr]); GQ=np.stack([up_,Q],1); U=np.stack([np.array([[d,0] for d,_ in pr]),np.array([[d,h2] for d,h2 in pr])],1)*.5
        nn=(fwd[e_] if e_ else -fwd[e_]); M_(nd,'white').grid(GQ,U,None,None,np.tile(nn,(n_,2,1)),flip=(sd>0)!=(e_==0))
    if G['roof']:
        hr=HH+4.6
        for lo,mat in ((0,'roof'),(1,'roof')):
            A_=b_+out*(-1.5)+UP*(hr+1.3-lo*.22); B_=b_+out*(D_+1.2)+UP*(hr-lo*.22); acc2=acc; Q=np.stack([A_,B_],1); U=np.stack([np.stack([acc2,np.zeros(m_)],-1),np.stack([acc2,np.full(m_,D_+2.7)],-1)],1); M_(nd,mat).grid(Q,U,None,None,None,flip=fl_ if lo==0 else not fl_)
        face('fascia',-1.5,hr+.75,-1.5,hr+1.65,uvw=1.)
        for j in range(0,m_,5):
            c=b_[j]; M_(nd,'metal').tube(c+out[j]*(D_+.3)-UP*2.5,c+out[j]*(D_+.3)+UP*(hr-.2),.22,n=8); M_(nd,'metal').tube(c+out[j]*(D_+.3)+UP*(HH+1.),c+out[j]*(D_*.35)+UP*(hr+.55),.11,n=6); M_(nd,'metal').tube(c+out[j]*(-1.4)+UP*(hr+.95),c+out[j]*(D_+.3)+UP*(hr-.35),.1,n=6)
    for q0,q1 in zip(b_[:-1:4],[*b_[4::4],b_[-1]]): t=Mesh(); t.quad(q0-UP*3,q1-UP*3,q1+UP*4,q0+UP*4); p_,_,_,_,_,ix=t.arrays(); solid(p_,ix)      # sigue la curva de la grada
INST['crowd']=np.array(crowd,np.float32); print(len(crowd),'espectadores')
# ---- pórtico de salida y puentes publicitarios ----
def gantry(nd,s_,h_,mat,extra=1.5,depth=1.6):
    p,fw,r_,w,i=fr(s_); ends=[]
    for sd in (-1,1):
        dl=min(LIM[sd][i]-.0,LIM[sd][i])+ .9 if not (sd==P['side'] and inrange(np.array([s_%LEN]),P['lane'][0],P['lane'][1])[0]) else 7.3
        o=gp(s_,sd,dl); ends.append(o)
        for e_ in (-1,1): boxs(nd,'metal',np.array([o[0],0,o[2]])+fw*e_*depth*.45+UP*(o[1]+h_/2-.3),(.32,h_+1.4,.32),fw,r_,sol=(e_==1))
    a,b=ends; y=max(p[1],a[1],b[1])+h_; mid=(a+b)/2; mid[1]=y; L=np.linalg.norm((b-a)[[0,2]])+1.
    boxs(nd,'metal',mid+UP*.85,(L,.12,depth),r_,fw); boxs(nd,'metal',mid-UP*.02,(L,.12,depth),r_,fw)
    a_=mid-r_*L/2; b2=mid+r_*L/2; m=M_(nd,mat)
    fA,fB=a_-fw*(depth/2+.03),b2-fw*(depth/2+.03); m.quad(fA,fB,fB+UP*1.7-UP*0,fA+UP*1.7,((0,1),(1,1),(1,0),(0,0)))
    fA,fB=b2+fw*(depth/2+.03),a_+fw*(depth/2+.03); m.quad(fA,fB,fB+UP*1.7,fA+UP*1.7,((0,1),(1,1),(1,0),(0,0)))
    return mid,r_,fw,y
mid,r_,fw,y=gantry('gantry_start',T['start_s']+14,6.4,'gantry')
OBJ['lights']=dict(pos=[round(float(v),3) for v in mid-fw*.95-UP*.55],right=[round(float(v),4) for v in r_],fwd=[round(float(v),4) for v in fw])
boxs('gantry_start','black',mid-fw*.9-UP*.55,(5.4,1.0,.18),r_,fw)
for j,s_ in enumerate(T['bridges']): gantry(f'bridge_{j}',s_,6.6,'adbridge')
# ---- vallas publicitarias, paneles de frenada, puestos de comisarios ----
bn=0
def board(nd,s_,sd,d,w_,h_,y0,mat,uv,yaw=0.):
    p,fw,r_,w,i=fr(s_); o=gp(s_,sd,d); inn=-r_*sd; f2=fw*np.cos(yaw)+inn*np.sin(yaw); 
    a,b=(o-f2*w_/2,o+f2*w_/2); 
    if sd>0: a,b=b,a
    M_(nd,mat).quad(a+UP*y0,b+UP*y0,b+UP*(y0+h_),a+UP*(y0+h_),uv); M_(nd,'black').quad(b-inn*.06+UP*y0,a-inn*.06+UP*y0,a-inn*.06+UP*(y0+h_),b-inn*.06+UP*(y0+h_))
    for q_ in (a,b): M_(nd,'metal').tube(q_-inn*.1-UP*.6,q_-inn*.1+UP*(y0+h_),.04,n=5)
for a,b_,c in CORN:
    vs=V[ii_(a-160)]; vm=V[[ii_(v) for v in np.arange(a,a+((b_-a)%LEN),4)]].min()
    for s_ in np.arange(a-10,a+((b_-a)%LEN)+30,8.2):               # vallas en el exterior de la curva
        i=ii_(s_); k_=(int(s_/24.6))%8
        if (-c==P['side'] and inrange(np.array([s_%LEN]),p0-20,p1+20)[0]): continue
        board(f'boards_{int((s_%LEN)//240):02d}',s_,-c,LIM[-c][i]+.55,8.,1.05,1.25,'adboard',((0,(k_+1)/8),(1,(k_+1)/8),(1,k_/8),(0,k_/8)))
    if vs-vm>14:
        for q_,dist in enumerate((150,100,50)):
            s_=a+6-dist; i=ii_(s_); sd=-c
            board('distance',s_,sd,min(LIM[sd][i]-1.2,4.2),1.1,1.5,.75,'distance',((q_/3,1),((q_+1)/3,1),((q_+1)/3,0),(q_/3,0)),0.0 if False else sd*0-1.25)
OBJ['marshals']=[]
for q_,s_ in enumerate(np.arange(90,LEN,310)):
    i=ii_(s_); sd=-1 if not inrange(np.array([s_]),60,560)[0] else -1
    if any(g['side']==sd and g['s'][0]-14<s_<g['s'][1]+14 for g in T['stands']): continue
    o=gp(s_,sd,LIM[sd][i]+2.6); p,fw,r_,w,_=fr(s_); nd=f'marshal_{q_:02d}'
    boxs(nd,'marshal',o+UP*1.5,(2.4,1.0,2.0),fw,r_); boxs(nd,'white',o+UP*3.3,(2.8,.12,2.4),fw,r_)
    for e_ in (-1,1):
        for g_ in (-1,1): boxs(nd,'metal',o+fw*e_*1.1+r_*g_*.9+UP*1.4,(.09,3.8,.09),fw,r_)
    OBJ['marshals'].append(round(float(s_),1))
# ---- farolas ----
lamps=[]
for q_,s_ in enumerate(np.arange(20,LEN,62)):
    sd=1 if q_%2 else -1; i=ii_(s_)
    if sd==P['side'] and inrange(np.array([s_]),p0-10,p1+10)[0]: sd=-sd
    d=LIM[sd][i]+2.2; p,fw,r_,w,_=fr(s_); o=gp(s_,sd,d); nd=f'lamp_{q_//8:02d}'; h_=15.
    M_(nd,'metal').tube(o-UP*1.5,o+UP*h_,.2,.11,n=8); inn=-r_*sd; arm=o+UP*h_
    M_(nd,'metal').box(arm+inn*.3,(3.4,.12,.12),fw,UP,inn)
    for e_ in (-1.2,-.4,.4,1.2):
        tilt=np.array(inn*.62-UP*.78); up2=np.cross(tilt,fw); M_(nd,'metal').box(arm+inn*.45+fw*e_-UP*.05,(.62,.1,.5),fw,-tilt,up2); c_=arm+inn*.45+fw*e_-UP*.05+tilt*.06; M_(nd,'lampface').quad(c_-fw*.27-up2*.21,c_+fw*.27-up2*.21,c_+fw*.27+up2*.21,c_-fw*.27+up2*.21)
    t_=np.array([X[i],H[i],Z[i]]); lamps.append([*(arm+inn*.5),*t_,s_])
OBJ['lamps']=[[round(float(v),2) for v in l] for l in lamps]
# ---- ciudad: manzanas a los lados de la calle y rascacielos por detrás ----
FOOT=[]                                                          # huellas: centro, ejes y semilados
def city_hit(px,pz,m=3.):
    h_=np.zeros(np.shape(px),bool)
    for c_,ux,uz,a_,b__ in FOOT:
        dx,dz=px-c_[0],pz-c_[1]; h_|=(np.abs(dx*ux[0]+dz*ux[1])<a_+m)&(np.abs(dx*uz[0]+dz*uz[1])<b__+m)
    return h_
if CITY:
    tint=[(.62,.60,.57),(.46,.45,.45),(.70,.62,.50),(.52,.38,.30),(.36,.40,.46),(.75,.74,.71),(.30,.33,.37),(.58,.50,.44)]
    def corners(c,ux,uz,a,b): return np.array([c+ux*a*i_+uz*b*j_ for i_,j_ in ((-1,-1),(1,-1),(1,1),(-1,1),(0,-1),(0,1),(1,0),(-1,0),(0,0))])
    def free(c,ux,uz,a,b,gap):
        q=corners(c,ux,uz,a,b); d_,i_=tree.query(q); sd_=np.where((q[:,0]-X[i_])*rx[i_]+(q[:,1]-Z[i_])*rz[i_]<0,-1,1); l_=np.where(sd_<0,LIM[-1][i_],LIM[1][i_])
        if (d_<HW[i_]+l_+gap).any(): return False
        if T['theme'].get('coast') and ((q[:,0]*TH['coast'][0]+q[:,1]*TH['coast'][1])>(X*TH['coast'][0]+Z*TH['coast'][1]).max()+6).any(): return False
        for sd in (-1,1):                                        # tribunas y boxes tienen su sitio
            for g in [g for g in T['stands'] if g['side']==sd]+([dict(s=[p0-20,p1+20])] if sd==P['side'] else []):
                if ((sd_==sd)&inrange(S[i_],g['s'][0]-6,g['s'][1]+6)&(d_-HW[i_]<(62 if 'side' not in g else 34))).any(): return False
        r_=np.hypot(a,b)
        for c2,u2,w2,a2,b2 in FOOT:
            if np.hypot(*(c2-c))>r_+np.hypot(a2,b2): continue
            hit=True
            for ax_ in (ux,uz,u2,w2):
                if abs((c2-c)@ax_)>=a*abs(ux@ax_)+b*abs(uz@ax_)+a2*abs(u2@ax_)+b2*abs(w2@ax_)+.5: hit=False; break
            if hit: return False
        return True
    def tower(c,ux,uz,a,b,h_):
        q=corners(c,ux,uz,a,b); g=terrain_h(q[:,0],q[:,1])[0]; y0,y1=g.min()-1.,g.max(); FOOT.append((c,ux,uz,a,b)); nd=f'city_{int(c[0]//160)+50:02d}_{int(c[1]//160)+50:02d}'; m=M_(nd,'facade')
        st_=float(rng.integers(0,4)); sd_=rng.random(); col=np.array(tint[rng.integers(0,len(tint))])*rng.uniform(.8,1.15); lv=[(1.,0.,h_)]
        if h_>34 and rng.random()<.7: k_=rng.uniform(.5,.78); lv=[(1.,0.,h_*k_),(rng.uniform(.62,.82),h_*k_,h_)]
        for f_,lo,hi in lv:
            Q=[c+ux*a*f_*i_+uz*b*f_*j_ for i_,j_ in ((-1,-1),(1,-1),(1,1),(-1,1))]; ya=y0 if lo==0 else y1+lo; yb=y1+hi
            for j in range(4):
                A_,B_=Q[j],Q[(j+1)%4]; w_=np.hypot(*(B_-A_)); n_=np.array([(B_-A_)[1],0,-(B_-A_)[0]])/w_; w_=max(1,round(w_/3.2))*3.2
                p_=[[A_[0],ya,A_[1]],[B_[0],ya,B_[1]],[B_[0],yb,B_[1]],[A_[0],yb,A_[1]]]; f0=1 if np.cross(np.subtract(p_[1],p_[0]),np.subtract(p_[3],p_[0]))@n_>0 else 0
                m.add(p_,[n_]*4,[(0,ya-y1),(w_,ya-y1),(w_,yb-y1),(0,yb-y1)],[0,1,2,0,2,3] if f0 else [0,2,1,0,3,2],[(y1+hi-y1,st_+sd_*.98)]*4,[(*col,1)]*4)
            p_=[[v[0],yb,v[1]] for v in Q]; cr=np.cross(np.subtract(p_[1],p_[0]),np.subtract(p_[3],p_[0]))[1]>0; m.add(p_,[(0,1,0)]*4,[(0,0)]*4,[0,1,2,0,2,3] if cr else [0,2,1,0,3,2],[(-1,0)]*4,[(.30,.30,.30,1)]*4)
        if h_>18:                                                # maquinaria de azotea
            f_=lv[-1][0]; k_=rng.uniform(.22,.4); o_=c+ux*a*f_*rng.uniform(-.35,.35); hh_=rng.uniform(2,4.5); M_(nd,'metal').box((o_[0],y1+h_+hh_/2,o_[1]),(a*k_*2,hh_,b*k_*2),(ux[0],0,ux[1]),(0,1,0),(uz[0],0,uz[1]))
        q0=np.array([[v[0],y0,v[1]] for v in (c+ux*a*i_+uz*b*j_ for i_,j_ in ((-1,-1),(1,-1),(1,1),(-1,1)))])
        for j in range(4): t=Mesh(); t.quad(q0[j],q0[(j+1)%4],q0[(j+1)%4]+UP*9,q0[j]+UP*9); p_,_,_,_,_,ix=t.arrays(); solid(p_,ix)
    for sd in (-1,1):
        s_=4.
        while s_<LEN:
            w_=rng.uniform(15,30); dep=rng.uniform(14,24); p,fw,r_,hw_,i=fr(s_+w_/2); d_=hw_+LIM[sd][i]+rng.uniform(4.5,6.5)+dep/2; c=np.array([p[0],p[2]])+np.array([r_[0],r_[2]])*sd*d_; ux,uz=np.array([fw[0],fw[2]]),np.array([r_[0],r_[2]])
            if free(c,ux,uz,w_/2,dep/2,3.6): tower(c,ux,uz,w_/2,dep/2,float(np.clip(rng.lognormal(np.log(CITY['h0']),.42),9,CITY['h1']*.6))); s_+=w_+rng.choice([.6,.6,.6,9.])
            else: s_+=6.
    cc=np.array([X.mean(),Z.mean()])
    for gx in np.arange(x0,x1,33.):
        for gz in np.arange(z0,z1,33.):
            if round((gx-x0)/33)%5==4 or round((gz-z0)/33)%5==4: continue      # avenidas
            c=np.array([gx,gz])+rng.uniform(-2,2,2); d_,_=tree.query(c)
            if d_>CITY['deep'] or rng.random()<.12: continue
            a,b=rng.uniform(10,15.5,2); k_=np.exp(-(np.hypot(*(c-cc))/330)**2); h_=float(np.clip(rng.lognormal(np.log(CITY['h0']*(1+1.5*k_)),.45),10,CITY['h1']*(1+.5*k_)))
            if free(c,np.array([1.,0]),np.array([0,1.]),a,b,16.): tower(c,np.array([1.,0]),np.array([0,1.]),a,b,h_)
    print(len(FOOT),'edificios')
# ---- vegetación ----
tr=[]; n_try=int(min(120000,(x1-x0)*(z1-z0)*.0088)); qx=rng.uniform(x0+20,x1-20,n_try); qz=rng.uniform(z0+20,z1-20,n_try); hh,d,o=terrain_h(qx,qz); forest=nz(qx,qz,5.)+.35*nz(qx+500,qz,1.6)
dd,i_=tree.query(np.c_[qx,qz]); lat=(qx-X[i_])*rx[i_]+(qz-Z[i_])*rz[i_]; sd_=np.where(lat<0,-1,1)
ok=(o>9)&(rng.random(n_try)<np.clip(.10+forest*.75,.03,1)*np.clip(1.35-o/520,.15,1)*TH.get('trees',1.))&(coast(qx,qz)<=0)&(~city_hit(qx,qz))
ok&=~((sd_==P['side'])&inrange(S[i_],p0-30,p1+30)&(o<62))
for g in T['stands']: ok&=~((sd_==g['side'])&inrange(S[i_],g['s'][0]-16,g['s'][1]+16)&(o<34))
sel=np.where(ok)[0]; used=cKDTree(np.c_[qx[sel],qz[sel]]); drop=set()
for a,b_ in used.query_pairs(4.2): drop.add(b_)
sel=np.array([v for j,v in enumerate(sel) if j not in drop]); kind=np.where(nz(qx+77,qz+5,4.)[sel]+rng.normal(0,.5,len(sel))>.15-TH.get('pines',0.),1,0)
INST['trees']=np.stack([qx[sel],hh[sel]-.12,qz[sel],rng.uniform(.72,1.3,len(sel)),rng.uniform(0,6.28,len(sel)),kind],-1).astype(np.float32); print(len(sel),'árboles')
gr=[]
for sd in (-1,1):
    zz=zone(sd); n_=int(26000*LEN/4700*(1-.92*TH.get('sand',0))) if not CITY else 40; i=rng.integers(0,N,n_); L=LIM[sd][i]; dl=3.2+rng.random(n_)**.8*(L-3.2+2.); keep=(zz[i]==0)&~((sd==P['side'])&(ramp_pit[i]>.02))|((dl>L-1.5)&(zz[i]!=2)&~((sd==P['side'])&(ramp_pit[i]>.02)))
    i,dl=i[keep],dl[keep]; h_=verge_h(i,sd,np.minimum(dl,LIM[sd][i])); ds_=rng.uniform(-1,1,len(i)); dm=HW[i]+dl
    gr.append(np.stack([X[i]+rx[i]*sd*dm+tx[i]*ds_,h_-.03,Z[i]+rz[i]*sd*dm+tz[i]*ds_,rng.uniform(.6,1.35,len(i))*np.where(dl>L[keep]-2,1.8,1.),rng.uniform(0,6.28,len(i)),S[i]],-1))
INST['grass']=np.concatenate(gr).astype(np.float32); print(len(INST['grass']),'matas de hierba')
INST['posts']=np.array(POSTS,np.float32).reshape(-1,4); INST['tyres']=np.array(TYRES,np.float32).reshape(-1,4)
os.makedirs(f'{ROOT}/assets/track/{ID}',exist_ok=True); off_=0; OBJ['inst']={}
import gzip,io
with io.BytesIO() as f:
    for k_,a in INST.items(): OBJ['inst'][k_]=[off_,int(a.shape[0]),int(a.shape[1])]; b_=a.tobytes(); f.write(b_); off_+=len(b_)
    open(f'{ROOT}/assets/track/{ID}/{ID}.inst.bin','wb').write(gzip.compress(f.getvalue(),6,mtime=0))
