# Se ejecuta dentro de gen_world.py: polígono industrial de Poniente (naves, depósitos, silos, patio de contenedores).
rn=np.random.default_rng(512); gy_=lambda x,z: float(plane(x,z))+.14; XX,YY,ZZ=(1,0,0),(0,1,0),(0,0,1)
CLAD=[(.40,.42,.43),(.09,.13,.18),(.44,.38,.27),(.22,.055,.032),(.055,.11,.085),(.27,.28,.24)]; DOOR=[(.48,.48,.45),(.38,.045,.02),(.02,.07,.20),(.52,.25,.015),(.03,.12,.06)]; GREY=(.17,.175,.18,1)
def bx(key,mat,x,y,z,sx,sy,sz,col=None,skip=('-y',)): RES[key][mat].box((x,y+sy/2,z),(sx,sy,sz),XX,YY,ZZ,skip=skip,col=col)
def fence_(pts,h0,h1,x,z): wall(ck(x,z),None,np.array(pts,float),h0,h1,vis=False)
def nave(cx,cz,a,b,h,col=None,roof='gable',doors=('+z',),office=False):
    """Nave de chapa: zócalo de hormigón, nervios, banda de ventanas, portones con su foco y cubierta a dos aguas o en diente de sierra"""
    key=ck(cx,cz); col=np.array(CLAD[rn.integers(0,len(CLAD))] if col is None else col); c4=(*col,1); dk=(*(col*.72),1); ys=[gy_(cx+i*a,cz+j*b) for i in (-1,1) for j in (-1,1)]; y=max(ys)+.05; low_=min(ys)-.6; m=RES[key]['paintbox']
    bx(key,'paintbox',cx,low_,cz,2*a,y-low_+h,2*b,c4,('-y','+y')); bx(key,'paintbox',cx,low_,cz,2*a+.16,y-low_+1.1,2*b+.16,GREY)
    n=max(2,int(a/2.6)); 
    for q in np.linspace(-a+.2,a-.2,n):
        for sd in (-1,1): bx(key,'paintbox',cx+q,y+1.1,cz+sd*(b+.05),.22,h-1.1,.14,dk,('-y','+y'))
    for q in np.linspace(-b+.2,b-.2,max(2,int(b/2.6))):
        for sd in (-1,1): bx(key,'paintbox',cx+sd*(a+.05),y+1.1,cz+q,.14,h-1.1,.22,dk,('-y','+y'))
    for sd in (-1,1): bx(key,'glassdark',cx,y+h-1.9,cz+sd*(b+.02),2*a-3,.9,.12); bx(key,'paintbox',cx,y+h-.25,cz+sd*(b+.12),2*a+.4,.35,.3,dk)
    if roof=='gable':
        rh=b*.16; e=.35
        for sd in (-1,1): P=np.array([[cx-a-e,y+h,cz+sd*(b+e)],[cx+a+e,y+h,cz+sd*(b+e)],[cx+a+e,y+h+rh,cz],[cx-a-e,y+h+rh,cz]]); N=np.array([0,1,sd*.16]); m.add(P,[N/np.linalg.norm(N)]*4,np.zeros((4,2)),orient(P,[0,1,2,0,2,3]),None,[(.21,.215,.22,1)]*4)
        for sd in (-1,1): P=np.array([[cx+sd*a,y+h,cz-b],[cx+sd*a,y+h,cz+b],[cx+sd*a,y+h+rh,cz]]); g_=np.cross(P[1]-P[0],P[2]-P[0])[0]*sd; m.add(P,[(sd,0,0)]*3,np.zeros((3,2)),[0,1,2] if g_>0 else [0,2,1],None,[c4]*3)
        for q in np.arange(-a+7,a-4,13.): bx(key,'paintbox',cx+q,y+h+rh-.1,cz,1.5,1.1,1.5,GREY)
    else:                                                         # diente de sierra: cristal al norte
        k=max(2,round(2*b/9)); d=2*b/k
        for q in range(k):
            z0,z1=cz-b+q*d,cz-b+(q+1)*d; rh=2.6; P=np.array([[cx-a,y+h+rh,z0],[cx+a,y+h+rh,z0],[cx+a,y+h,z1],[cx-a,y+h,z1]]); N=np.array([0,d,rh]); m.add(P,[N/np.linalg.norm(N)]*4,np.zeros((4,2)),orient(P,[0,1,2,0,2,3]),None,[(.19,.195,.20,1)]*4)
            RES[key]['glassdark'].box((cx,y+h+rh/2+.1,z0),(2*a-.6,rh-.7,.12),XX,YY,ZZ); bx(key,'paintbox',cx,y+h,z0+.02,2*a,rh,.1,dk)
            for sd in (-1,1): P=np.array([[cx+sd*a,y+h,z0],[cx+sd*a,y+h+rh,z0],[cx+sd*a,y+h,z1]]); g_=np.cross(P[1]-P[0],P[2]-P[0])[0]*sd; m.add(P,[(sd,0,0)]*3,np.zeros((3,2)),[0,1,2] if g_>0 else [0,2,1],None,[c4]*3)
    for f_ in doors:
        ax=f_[1]; sd=1 if f_[0]=='+' else -1; half=a if ax=='z' else b; n=max(1,int((2*half-6)//8.5))
        for q in range(n):
            t=(q-(n-1)/2)*8.5; dc=(*DOOR[rn.integers(0,len(DOOR))],1); x,z=(cx+t,cz+sd*(b+.13)) if ax=='z' else (cx+sd*(a+.13),cz+t); sx,sz=(4.4,.2) if ax=='z' else (.2,4.4); ox,oz=(0,sd) if ax=='z' else (sd,0); yy=gy_(x,z)
            bx(key,'paintbox',x,yy,z,sx+.5*(ax=='z'),4.75+y-yy,sz+.5*(ax=='x'),(.16,.17,.18,1)); bx(key,'paintbox',x+ox*.06,yy,z+oz*.06,sx,4.5+y-yy,sz,dc); bx(key,'garagelight',x+ox*.35,y+5.3,z+oz*.35,.9 if ax=='z' else .25,.14,.25 if ax=='z' else .9,None,())
    if office: ox=cx+(a+4)*office; oy=gy_(ox,cz); bx(key,'white',ox,oy-.6,cz,8,7.4,min(14,2*b)); [bx(key,'glassdark',ox,oy+v,cz,8.1,1.5,min(14,2*b)-1.) for v in (1.2,4.4)]; fence_([[ox-4,oy,cz-7],[ox+4,oy,cz-7],[ox+4,oy,cz+7],[ox-4,oy,cz+7],[ox-4,oy,cz-7]],-1,7,ox,cz)
    fence_([[cx+i*a,low_,cz+j*b] for i,j in ((-1,-1),(1,-1),(1,1),(-1,1),(-1,-1))],0,h+2,cx,cz); BLD.append((cx,cz,np.hypot(a,b)))
def drum(x,z,r_,h,col=(.80,.80,.77),bands=0,cap=True,legs=0.):    # depósito, silo o chimenea
    key=ck(x,z); y=gy_(x,z)-.5; m=RES[key]['paintbox']; n=20 if r_>3 else 12
    if bands:
        for q in range(bands): m.tube((x,y+h*q/bands,z),(x,y+h*(q+1)/bands,z),r_*(1-.35*q/bands),r_*(1-.35*(q+1)/bands),n=n,col=(.62,.09,.05,1) if q%2==bands%2 else (.82,.81,.78,1))
    else:
        m.tube((x,y+legs,z),(x,y+h,z),r_,r_,n=n,col=(*col,1)); m.tube((x,y+h,z),(x,y+h+r_*.22,z),r_,.05,n=n,col=(.62,.62,.60,1))
        for q in ((.35,.7) if h>8 else (.6,)): m.tube((x,y+h*q,z),(x,y+h*q+.18,z),r_+.05,r_+.05,n=n,col=GREY)
        if legs: m.tube((x,y+legs-2.2,z),(x,y+legs,z),.4,r_,n=n,col=(*col,1)); [m.tube((x+r_*.8*np.cos(t),y,z+r_*.8*np.sin(t)),(x+r_*.8*np.cos(t),y+legs,z+r_*.8*np.sin(t)),.12,n=5,col=GREY) for t in np.arange(4)*np.pi/2+.78]
    th=np.linspace(0,2*np.pi,11); wall(key,None,np.stack([x+r_*np.cos(th),np.full(11,y),z+r_*np.sin(th)],-1),0,min(h,8),vis=False); BLD.append((x,z,r_))
def stack(x,z,n,along='x'):                                       # contenedores apilados
    y=gy_(x,z)+.02; key=ck(x,z)
    for q in range(n): bx(key,'paintbox',x,y+q*2.6,z,*((12.1,2.56,2.44) if along=='x' else (2.44,2.56,12.1)),(*CN[rn.integers(0,5)],1))
    a,b=(6.1,1.25) if along=='x' else (1.25,6.1); fence_([[x+i*a,y-.4,z+j*b] for i,j in ((-1,-1),(1,-1),(1,1),(-1,1),(-1,-1))],0,3,x,z)
def trailer(x,z,along='z'):                                       # semirremolque aparcado
    y=gy_(x,z); key=ck(x,z); L=(2.5,2.7,12.4) if along=='z' else (12.4,2.7,2.5); bx(key,'paintbox',x,y+1.15,z,*L,(*[(.80,.80,.78),(.70,.20,.08),(.10,.28,.46)][rn.integers(0,3)],1),()); m=RES[key]['paintbox']; f=np.array(ZZ if along=='z' else XX); r_=np.array(XX if along=='z' else ZZ)
    for d in (-4.6,-3.4,-2.2):
        for sd in (-1,1): c=np.array([x,y+.5,z])+f*d+r_*sd*1.05; m.tube(c-r_*.14,c+r_*.14,.5,n=12,col=(.03,.03,.03,1),cap=True)
    for sd in (-1,1): c=np.array([x,y,z])+f*3.4+r_*sd*.8; m.box(c+UP*.6,(.14,1.2,.14),XX,YY,ZZ,col=GREY)
    a,b=(1.25,6.2) if along=='z' else (6.2,1.25); fence_([[x+i*a,y-.4,z+j*b] for i,j in ((-1,-1),(1,-1),(1,1),(-1,1),(-1,-1))],0,3.6,x,z)
def yard(x0,x1,z0,z1,m0=4.,m1=4.): prect(ck((x0+x1)/2,(z0+z1)/2),'street',x0+m1,x1-m1,z0+m0,z1-m0,.16,lambda X,Z:(X,Z),lambda X,Z:(0,20.),ASPH)
COLS=[(-1135.,-1005.),(-995.,-865.),(-855.,-732.)]
for x0,x1 in COLS:
    for z0,z1 in ((1075.,1125.),(1135.,1245.),(1255.,1318.)): slab(x0,x1,z0,z1,c=4. if z0==1135. and x0<-860 else .01); yard(x0,x1,z0,z1)
for z0,z1 in ((1075.,1196.),(1196.,1318.)): slab(-1195.,-1145.,z0,z1,c=.01); yard(-1195.,-1145.,z0,z1)
for x in (-1140.,-1000.,-860.):                                   # los huecos entre parcelas, donde no sigue la calle
    slab(x-5,x+5,1075.,1121.,c=.01); slab(x-5,x+5,1259.,1318.,c=.01)
slab(-1145.,-1135.,1121.,1121.5,c=.01)
# fila norte: nave larga, depósitos de combustible y dos naves
nave(-1072,1096,48,13,9.5,doors=('+z',)); trailer(-1120,1117,'x')
for q in range(5): drum(-980+q*25,1097+(q%2)*3,8.5,11.,col=(.60,.60,.56) if q!=2 else (.30,.36,.27))
for q in range(4): RES[ck(-930,1100)]['paintbox'].tube((-980+q*25,gy_(-980+q*25,1110)+1.2,1111),(-955+q*25,gy_(-955+q*25,1110)+1.2,1111),.22,n=7,col=(.45,.28,.02,1))
nave(-824,1096,23,13,7.5,doors=('+z',)); nave(-765,1096,24,13,8.5,doors=('+z',))
# manzanas del centro: la fundición con sus chimeneas, el patio de contenedores y los talleres
nave(-1070,1183,46,30,12,col=(.20,.055,.035),roof='saw',doors=('+x','-x'),office=0); drum(-1030,1226,2.6,52,bands=9); drum(-1046,1226,2.2,44,bands=7); nave(-1100,1228,20,7,6,doors=('+z',)); trailer(-1078,1229,'x')
for i in range(4):
    for j in range(3): stack(-976+i*14.5,1152+j*7.,int(rn.integers(1,5)))
    for j in range(2): stack(-976+i*14.5,1190+j*7.,int(rn.integers(1,4)))
key=ck(-930,1190); m=RES[key]['paintbox']; c=(.55,.27,.015,1); y=gy_(-930,1172)
for x in (-986,-914):                                             # grúa pórtico sobre el patio
    for z in (1144,1204): yy=gy_(x,z); m.box((x,(yy+y+17)/2,z),(1.1,y+17-yy,1.1),XX,YY,ZZ,col=c); fence_([[x-.6,yy,z-.6],[x+.6,yy,z-.6],[x+.6,yy,z+.6],[x-.6,yy,z+.6],[x-.6,yy,z-.6]],0,4,x,z)
    m.box((x,y+17.4,1174),(1.3,1.6,64),XX,YY,ZZ,col=c)
m.box((-950,y+19.,1174),(76,1.9,2.4),XX,YY,ZZ,col=c); m.box((-938,y+17.2,1174),(5,2.4,3.4),XX,YY,ZZ,col=(.82,.82,.80,1)); m.tube((-938,y+16,1174),(-938,y+9.4,1174),.06,n=4,col=GREY); m.box((-938,y+8.8,1174),(12.1,.5,2.4),XX,YY,ZZ,col=c)
nave(-888,1163,15,16,8,doors=('-x',)); nave(-930,1226,48,10,8,doors=('-z',))
for j,z in enumerate((1152,1190,1228)): nave(-822,z,22,11 if j else 9,6.5,doors=('+x',)); nave(-764,z,22,11 if j else 9,6.5,doors=('-x',))
trailer(-793,1171,'x'); trailer(-795,1209,'x')
# fila sur: silos, nave y aparcamiento de camiones
for q in range(6): drum(-1122+(q%3)*11,1282+(q//3)*12,4.4,19,col=(.50,.49,.44),legs=4.)
RES[ck(-1110,1290)]['paintbox'].box((-1111,gy_(-1111,1288)+21,1288),(34,1.2,1.6),XX,YY,ZZ,col=GREY); nave(-1045,1291,36,15,10,doors=('-z',)); nave(-930,1292,44,15,11,roof='saw',doors=('-z',))
nave(-822,1295,24,12,8,doors=('-z',),office=0)
for q in range(6): trailer(-788+q*8.,1296,'z')
# poniente: almacén corrido de norte a sur
nave(-1173,1136,14,48,10,doors=('+x',)); nave(-1173,1258,14,44,10,doors=('+x',),col=(.05,.10,.17))
# tapia de cierre
def tapia(a,b):
    n=max(2,int(np.hypot(b[0]-a[0],b[1]-a[1])//20)+1); Q=np.stack([np.linspace(a[0],b[0],n),np.zeros(n),np.linspace(a[1],b[1],n)],-1); Q[:,1]=plane(Q[:,0],Q[:,2])+.1; d=np.array([b[1]-a[1],0,-(b[0]-a[0])],float); d/=np.linalg.norm(d)
    for k in range(0,n-1,8): q=Q[k:k+9]; key=ck(q[len(q)//2][0],q[len(q)//2][2]); strip(key,'concrete',q+d*.12-UP*.7,q+d*.12+UP*1.9,d); strip(key,'concrete',q-d*.12-UP*.7,q-d*.12+UP*1.9,-d); strip(key,'concrete',q-d*.12+UP*1.9,q+d*.12+UP*1.9,UP); wall(key,None,q,-.7,2.6,vis=False)
tapia((-732.3,1075),(-1195,1075)); tapia((-1195,1075),(-1195,1318)); tapia((-1195,1318),(-732.3,1318)); tapia((-732.3,1255),(-732.3,1318)) if 0 else None
print('polígono:',sum(len(np.concatenate(m.i))//3 for k in {ck(x,z) for x in range(-1200,-730,40) for z in range(1070,1330,40)} for m in RES[k].values() if m.k),'triángulos')
