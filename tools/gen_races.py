"""Recorridos de las carreras urbanas del mundo abierto: tools/gen_races.py [id…] [--ilegales] [--mapa salida.png]
Con --ilegales, las clandestinas: mismo formato, pero su índice es data/world/ilegales.json.
Lee data/world/aldamar.json y escribe data/world/carreras.json (índice) y data/world/carreras/<id>.json (eje, anchura y trazada cada 3 m)."""
import numpy as np, json, os, sys, heapq
import scipy.sparse as sp
from scipy.linalg import cholesky_banded, cho_solve_banded
from scipy.ndimage import gaussian_filter1d, minimum_filter1d
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'); W=json.load(open(f'{ROOT}/data/world/aldamar.json'))
NODE={k:np.array(v,float) for k,v in W['nodes'].items()}; RO,RI=W['ro'],W['ri']; DS=3.0
plane=lambda P: 6+(1480-P[:,2])*.022+.035*np.maximum(0,-732-P[:,0])
E=[]
for e in W['edges']:
    p=np.array(e['pts'],float).reshape(-1,3); E.append(dict(e,P=p,S=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]))
OUT={k:[] for k in NODE}
for i,e in enumerate(E): OUT[e['a']].append((i,1)); OUT[e['b']].append((i,-1))
# id, nombre, clase, puntos de paso, prolongación tras la meta, vueltas, rivales, noche, explicación
RACES=[
 ('ensanche','Vuelta del Ensanche','loop','c0_4 c6_4 c6_8 c0_8','',2,5,0,'Avenidas anchas y cuatro esquinas en ángulo recto. La mejor para empezar.'),
 ('muelle','Laberinto del Muelle','loop','c3_5 c5_5 c5_6 c8_6 c8_5 c10_5 c10_7 c3_7','',2,5,0,'Calles estrechas del puerto: ocho esquinas a ciegas por vuelta.'),
 ('ronda','Ronda de Medianoche','loop','c0_0 c12_0 c12_8 c0_8','',2,5,1,'De noche y por el borde de la ciudad: rectas largas y frenadas fuertes.'),
 ('poligono','Turno de Noche','loop','c0_5 c15_5 c15_6 c0_6','',3,5,1,'El polígono a oscuras: dos calles largas entre naves, un puñado de esquinas y ni un alma.'),
 ('gran','Gran Vuelta de Aldamar','loop','c0_4 c12_4 E N W','',1,6,0,'Toda la autovía y la avenida de la Costa, casi diez kilómetros a fondo.'),
 ('travesia','Travesía urbana','sprint','c0_0 c4_0 c4_2 c6_2 c6_5 c9_5 c9_7 c12_7 c12_8','#216+',1,5,0,'De esquina a esquina de la ciudad, sin repetir una sola calle.'),
 ('faro','Carrera al Faro','sprint','c6_8 c12_8 #216+ E','N',1,5,0,'Sales del paseo marítimo y acabas en la glorieta de Levante por la costa.'),
 ('acantilados','Acantilados al límite','sprint','c6_8 c0_8 #217- W','N',1,5,0,'Curvas enlazadas sobre el mar, sin sitio para equivocarse.'),
 ('aguila','Asalto al Águila','sprint','N V mirador','W',1,5,0,'Trescientos metros de subida hasta el mirador.'),
 ('descenso','Descenso de Medianoche','sprint','mirador W','c0_4',1,4,1,'El puerto cuesta abajo y a oscuras: aquí mandan los frenos.'),
 ('bosque','Bosque exprés','sprint','E #215+ V','N',1,5,0,'Casi cuatro kilómetros de curvas entre árboles.'),
 ('relampago','Relámpago del Norte','sprint','c12_4 E N W','c0_4',1,6,1,'Autovía de noche: velocidad pura y rebufos.'),
 ('duelo','Duelo de Peñalta','duel','V N c6_0 c6_8','c12_8',1,1,0,'Tú contra el más rápido de la comarca, del pueblo al mar.'),
 ('cuarto','Cuarto de milla','drag','rw_w rw_e','',1,1,1,'Cuatrocientos metros en la pista del aeródromo. Solo cuentan la salida y la tracción.'),
 ('levante','Vuelta de Levante','loop','c12_4 c12_8 #216+ E','',2,6,0,'Sales de la ciudad por la costa y vuelves por la autovía: curvas a la ida, velocidad a la vuelta.'),
 ('poniente','Vuelta de Poniente','loop','c0_8 c0_4 W #217+','',2,6,0,'Autovía hasta la glorieta y los acantilados de regreso, con el mar debajo.'),
 ('triangulo','Triángulo del Norte','loop','N E V','',1,6,0,'Autovía, bosque y bajada del pueblo: tres carreteras que no se parecen en nada.'),
 ('sierra','Vuelta a la Sierra','loop','N V #214+','',1,5,0,'Subes al pueblo, bajas el puerto y vuelves por la autovía a fondo. Más de siete kilómetros.'),
 ('anillo','Anillo del Molino','loop','c6_0 N W c0_4 c0_0','',1,6,1,'Media ciudad y media autovía, de noche y sin soltar el acelerador.'),
 ('escalera','La Escalera','loop','c2_1 c4_1 c4_3 c6_3 c6_5 c8_5 c8_7 c2_7','',2,5,0,'Derecha, izquierda, derecha, izquierda. Quien coge el ritmo no se despega.'),
 ('teatro','Noche de estreno','loop','c9_1 c9_6 c5_6 c5_1','',3,5,1,'Cuatro esquinas entre teatros y tiendas, con los escaparates encendidos.'),
 ('litoral','La Costa entera','sprint','E #216- c12_8 c0_8 #217- W','N',1,6,0,'Del faro a los acantilados sin perder de vista el mar. Casi nueve kilómetros.'),
 ('puertos','Doble puerto','sprint','mirador V #215- E','c12_4',1,5,0,'Del mirador al mar cruzando la sierra y el bosque: todo lo que se ha subido se baja.'),
 ('hangares','Último vuelo','sprint','c11_3 c4_3 c4_0 c2_0 apron','#221+',1,5,1,'De la ciudad dormida a los hangares del aeródromo. La meta está en la plataforma.'),
 ('reparto','Del polígono al Molino','sprint','c15_5 c9_5 c9_3 c6_3 c6_0 N','V',1,5,0,'De las naves a la sierra atravesando el centro en hora de reparto.'),
 ('espina','Espina de pez','sprint','c12_1 c10_1 c10_3 c7_3 c7_4 c5_4 c5_6 c3_6 c3_8 c0_8','#217-',1,5,0,'En diagonal por toda la ciudad: diez esquinas y ni una recta larga.'),
 ('duelofaro','Duelo del Faro','duel','E #216- c12_8 c6_8','c0_8',1,1,1,'De la glorieta de Levante al paseo marítimo, de noche y contra una sola persona.'),
]
ILLEGAL=[
 ('callejones','Los Callejones','loop','c1_1 c5_1 c5_3 c3_3 c3_5 c1_5','',2,4,1,'Seis esquinas entre bloques. Si aparece alguien por la bocacalle, tú verás.'),
 ('manzanas','Ocho manzanas','loop','c7_5 c11_5 c11_7 c9_7 c9_6 c7_6','',3,4,1,'Vuelta corta detrás de los almacenes: se gana frenando tarde.'),
 ('naves','Del polígono al mar','sprint','c15_6 c13_6 c13_5 c2_5 c2_7 c6_7 c6_8','c9_8',1,4,1,'De las naves a la avenida de la Costa, atravesando media ciudad dormida.'),
 ('molino','La hora del Molino','sprint','c12_8 c12_4 c6_4 c6_0 N','V',1,5,1,'Cruza la ciudad entera y sube hasta la glorieta. Aquí hay sitio para correr y para que te vean.'),
 ('faros','Puerto sin farolas','sprint','W mirador','V',1,4,1,'Horquillas cuesta arriba con tus faros y nada más.'),
 ('caida','Caída a Peñalta','sprint','mirador V','N',1,4,1,'Del mirador al pueblo sin levantar el pie. Los quitamiedos ya saben cómo acaba.'),
 ('contrabando','La ruta del contrabando','sprint','W #217+ c0_8 c6_8','c12_8',1,4,1,'La costa de noche, con el mar a la derecha y ninguna salida.'),
 ('cabalgata','Cabalgata','sprint','W N E c12_4','c6_4',1,5,1,'Tres glorietas y toda la autovía a lo que dé el coche.'),
 ('lobos','Noche de lobos','sprint','V #215- E','c12_4',1,4,1,'El bosque de Levante sin una sola luz.'),
 ('caraacara','Cara a cara','duel','c12_0 c6_0 N','V',1,1,1,'Uno contra uno, de la punta de la ciudad al Molino. No se admiten testigos.'),
]
SHIFT=dict(puertos=130,duelofaro=150)      # metros más adelante, para que dos salidas no caigan en el mismo sitio
TRAFFIC=dict(levante=.5,poniente=.5,triangulo=.6,sierra=.6,anillo=.7,escalera=.3,teatro=.3,litoral=.5,puertos=.4,hangares=.4,reparto=.5,espina=.3,duelofaro=.5,callejones=.6,manzanas=.5,naves=.6,molino=.8,faros=.4,caida=.4,contrabando=.6,cabalgata=.9,lobos=.5,caraacara=.7,ensanche=.4,muelle=0,ronda=.5,poligono=0,gran=.8,travesia=.4,faro=.5,acantilados=.5,aguila=.4,descenso=.3,bosque=.5,relampago=.9,duelo=.5,cuarto=0)      # respecto al elegido al salir; 0, calles cortadas
def node_edge(v): return (int(W[v][0]),float(W[v][1])) if v not in NODE else None
def search(a,b):
    """Tramos entre dos puntos de paso (cruce o kilómetro de un tramo): [(tramo, desde, hasta)]"""
    A,B=node_edge(a),node_edge(b); dist={}; prev={}; h=[]
    if A:
        i,s=A; e=E[i]
        for n,c,t in ((e['a'],s,0.),(e['b'],e['S'][-1]-s,e['S'][-1])): heapq.heappush(h,(c,n,None,(i,s,t)))
    else: heapq.heappush(h,(0.,a,None,None))
    goal={}
    if B: i,s=B; goal={E[i]['a']:(i,0.,s),E[i]['b']:(i,E[i]['S'][-1],s)}
    while h:
        c,n,p,q=heapq.heappop(h)
        if n in dist: continue
        dist[n]=c; prev[n]=(p,q)
        for i,d in OUT[n]:
            e=E[i]
            if e['type']==8 and not (a.startswith('rw')): continue
            m=e['b'] if d>0 else e['a']
            if m not in dist: heapq.heappush(h,(c+e['S'][-1],m,n,(i,0.,e['S'][-1]) if d>0 else (i,e['S'][-1],0.)))
    if B: n=min(goal,key=lambda k: dist[k]+abs(goal[k][1]-goal[k][2])); L=[goal[n]]
    else: n=b; L=[]
    while n is not None:
        p,q=prev[n]
        if q: L.insert(0,q)
        n=p
    return L
def sample(i,s0,s1):
    """Puntos cada 2 m: posición del centro de la calzada que se usa y su media anchura"""
    e=E[i]; n=max(2,int(abs(s1-s0)/2)); s=np.linspace(s0,s1,n+1); L=e['S'][-1]; way=1 if s1>s0 else -1
    P=np.stack([np.interp(s,e['S'],e['P'][:,k]) for k in range(3)],-1)
    if e['type']<=2: P[:,1]=plane(P)
    hw=np.full(len(s),float(e['hw'])); d=np.minimum(s,L-s)
    if e['type']==8: hw[:]=9.
    if e['type']==3:                                                 # autovía: solo la calzada derecha, que hay una mediana de hormigón
        t=np.gradient(P[:,[0,2]],axis=0); t/=np.linalg.norm(t,axis=1)[:,None]; k=np.clip((d-4)/46,0,1); k=k*k*(3-2*k)
        r=np.stack([-t[:,1],t[:,0]],-1); near=np.where(np.array([(e['a'] if q<L/2 else e['b'])[0]=='c' for q in s]),3.6,4.6); o=near+(5.35-near)*k; P[:,[0,2]]+=r*o[:,None]; hw=(4.0+(4.5-4.0)*k)
    return P,hw
def curve(a,da,b,db,h=.42):
    l=np.linalg.norm(b-a); n=max(3,min(12,int(l/2.5))); t=np.arange(1,n)[:,None]/n; p1=a+da*l*h; p2=b-db*l*h; return (1-t)**3*a+3*(1-t)**2*t*p1+3*(1-t)*t*t*p2+t**3*b
def around(c,p0,d0,p1,d1):
    r=(RO+RI)/2; a0=np.arctan2(p0[2]-c[2],p0[0]-c[0])-.5; sweep=(a0-np.arctan2(p1[2]-c[2],p1[0]-c[0])-.5)%(2*np.pi)
    near=sweep>2*np.pi-1 or sweep<.12
    at=lambda a: np.array([c[0]+np.cos(a)*r,c[1],c[2]+np.sin(a)*r]); tn=lambda a: np.array([np.sin(a),0,-np.cos(a)]); n=max(1,int(sweep*r/2)); a1=a0-sweep
    if near:                                                         # primera salida: se pisa el anillo a medio camino; por derecho se cortaría por la hierba
        b0=np.arctan2(p0[2]-c[2],p0[0]-c[0]); m=b0-((b0-np.arctan2(p1[2]-c[2],p1[0]-c[0]))%(2*np.pi))/2; return np.vstack([curve(p0,d0,at(m),tn(m),.38),[at(m)],curve(at(m),tn(m),p1,d1,.38)])
    return np.vstack([curve(p0,d0,at(a0),tn(a0)),[at(a0-sweep*i/n) for i in range(n+1)],curve(at(a1),tn(a1),p1,d1)])
def join(P,H,Q,G,node):
    """Une dos tramos en un cruce: recto, esquina de la ciudad o glorieta"""
    u=lambda v: np.array([v[0],0,v[2]])/np.hypot(v[0],v[2]); c=NODE[node]; far=lambda X: np.hypot(X[:,0]-c[0],X[:,2]-c[2])
    if node in W['round']:
        k=np.where(far(P)>RO+12)[0][-1]+1; j=np.where(far(Q)>RO+12)[0][0]; P,H,Q,G=P[:k],H[:k],Q[j:],G[j:]
        M=around(c,P[-1],u(P[-1]-P[-2]),Q[0],u(Q[1]-Q[0])); return np.vstack([P,M]),np.r_[H,np.full(len(M),6.2)],Q,G
    d0,d1=u(P[-1]-P[-4]),u(Q[3]-Q[0]); turn=abs(np.arctan2(d0[0]*d1[2]-d0[2]*d1[0],d0@d1))
    if turn<.35: return P,H,Q[1:],G[1:]
    hi,ho=H[-1],G[0]; a,b=ho+4,hi+4; P,H=P[far(P)>a],H[far(P)>a]; Q,G=Q[far(Q)>b],G[far(Q)>b]; th=np.linspace(0,np.pi/2,12)
    M=c-d0*(a*(1-np.sin(th)))[:,None]+d1*(b*(1-np.cos(th)))[:,None]; M[:,1]=plane(M) if node[0]=='c' else np.linspace(P[-1,1],Q[0,1],12); return np.vstack([P,M]),np.r_[H,np.linspace(hi,ho,12)],Q,G
def chain(via):
    P=H=None; node=None; mid=False
    legs=[]; at=via[0]
    for b in via[1:]:
        if b[0]=='#': i=int(b[1:-1]); L=E[i]['S'][-1]; legs.append((i,0.,L) if b[-1]=='+' else (i,L,0.)); at=E[i]['b'] if b[-1]=='+' else E[i]['a']      # tramo obligado
        elif b!=at: legs+=search(at,b); at=b
    for i,s0,s1 in legs:
        if 1:
            Q,G=sample(i,s0,s1)
            if P is None: P,H=Q,G
            elif mid: P,H=np.vstack([P,Q[1:]]),np.r_[H,G[1:]]                # el punto de paso está a media carretera (el mirador): se sigue por ella
            else: P,H,Q,G=join(P,H,Q,G,node); P,H=np.vstack([P,Q]),np.r_[H,G]
            mid=.5<s1<E[i]['S'][-1]-.5; node=E[i]['b'] if s1>s0 else E[i]['a']
    return P,H,node
def best_line(X,Z,rx,rz,lim,ds,loop):
    """Mínima curvatura entre los bordes: problema cuadrático con matriz de cinco diagonales, resuelto por direcciones alternas"""
    if loop: q=len(X); pad=min(q,120); w=lambda a: np.r_[a[-pad:],a,a[:pad]]; return best_line(w(X),w(Z),w(rx),w(rz),w(lim),ds,False)[pad:-pad]
    n=len(X); D=sp.diags([1.,-2.,1.],[0,1,2],shape=(n-2,n)).tocsr()/ds**2; A=sp.vstack([D@sp.diags(rx),D@sp.diags(rz)]); H=(A.T@A+sp.eye(n)*1e-9).tocsc(); g=A.T@np.concatenate([D@X,D@Z]); x=z=u=np.zeros(n)
    for rho,its in ((3e-3,1500),(3e-4,2500),(3e-5,2500)):
        B=np.zeros((3,n)); [B.__setitem__((2-k,slice(k,None)),(H+sp.eye(n)*rho).diagonal(k)) for k in range(3)]; C=(cholesky_banded(B),False); u=np.zeros(n)
        for _ in range(its): x=cho_solve_banded(C,rho*(z-u)-g,check_finite=False); y=1.6*x-.6*z; z=np.clip(y+u,-lim,lim); u=u+y-z
    print(f'   curvatura² {np.sum((A@z+np.concatenate([D@X,D@Z]))**2)*ds:.3f} (eje {np.sum(np.concatenate([D@X,D@Z])**2)*ds:.3f})',end='  '); return z
def build(rid,name,kind,via,after,laps,riv,night,about):
    v=via.split(); loop=kind=='loop'
    if loop:
        P,H,_=chain(v+v[:2]); c=NODE[v[0]]; m=NODE[v[1]]; dd=(m-c)/np.linalg.norm(m-c)      # empieza y acaba a mitad del primer tramo
        b0=np.clip(np.linalg.norm(m-c)*.35,40,150); k=np.hypot(P[:,0]-(c+dd*b0)[0],P[:,2]-(c+dd*b0)[2]); n=len(P); i0=int(np.argmin(np.where(np.arange(n)<n//2,k,1e9))); i1=int(np.argmin(np.where(np.arange(n)>=n//2,k,1e9))); P,H=P[i0:i1],H[i0:i1]
    else:
        P,H,_=chain(v)
        if kind!='drag': end=np.linalg.norm(np.diff(P,axis=0),axis=1).sum(); P,H,_=chain(v+after.split())
    keep=np.r_[True,np.hypot(*(np.diff(P[:,[0,2]],axis=0).T))>.4]; P,H=P[keep],H[keep]; Q=np.vstack([P,P[:1]]) if loop else P; G=np.r_[H,H[:1]] if loop else H
    if kind=='drag': Q=Q[:]
    S=np.r_[0,np.cumsum(np.hypot(*np.diff(Q[:,[0,2]],axis=0).T))]
    if not loop:
        L=S[-1] if kind=='drag' else min(S[-1],end+260)
        first=10. if v[0] in ('mirador','rw_w') or v[0][0]=='c' else RO+16; first+=SHIFT.get(rid,0); n=int((L-first)/DS); s=first+np.arange(n)*DS; ds=DS
    else: n=round(S[-1]/DS); ds=S[-1]/n; s=np.arange(n)*ds
    X,Y,Z=[np.interp(s,S,Q[:,k]) for k in range(3)]; hw=np.interp(s,S,G); mode='wrap' if loop else 'nearest'
    if not loop: X,Z=[2*a[0]*0+gaussian_filter1d(np.r_[2*a[0]-a[12:0:-1],a,2*a[-1]-a[-2:-14:-1]],1.0)[12:-12] for a in (X,Z)]
    else: X,Z=[gaussian_filter1d(a,1.0,mode='wrap') for a in (X,Z)]
    Y=gaussian_filter1d(Y,2.,mode=mode); hw=gaussian_filter1d(minimum_filter1d(hw,5,mode=mode),1.5,mode=mode)
    if loop: g=lambda a: (np.roll(a,-1)-np.roll(a,1))/2; g2=lambda a: np.roll(a,-1)-2*a+np.roll(a,1)
    else: g=np.gradient; g2=lambda a: np.r_[0,a[2:]-2*a[1:-1]+a[:-2],0]
    tx,tz=g(X),g(Z); l=np.hypot(tx,tz); tx/=l; tz/=l; rx,rz=-tz,tx; cv=lambda a,b: (g(a)*g2(b)-g(b)*g2(a))/np.maximum(np.hypot(g(a),g(b)),.1)**3
    curv=gaussian_filter1d(cv(X,Z),1.2,mode=mode)
    # trazada de mínima curvatura, dos pasadas: la segunda parte de la primera
    lim=np.maximum(hw-1.55,.3); line=best_line(X,Z,rx,rz,lim,ds,loop); line=gaussian_filter1d(line,1.,mode=mode)
    if kind=='drag': line[:]=0
    Lx,Lz=X+rx*line,Z+rz*line; lk=gaussian_filter1d(cv(Lx,Lz),1.2,mode=mode)
    if not loop: lk[:3]=lk[-3:]=0; curv[:3]=curv[-3:]=0
    length=n*ds; start=60. if loop else 92.
    if loop: start=0.
    finish=0. if loop else (start+402. if kind=='drag' else end-first-(RO+(170 if rid=='relampago' else 80) if v[-1] in W['round'] else 25))
    if loop: # la meta, a 80 m del comienzo para que la parrilla no parta el recorrido
        start=90.
    D_=length if loop else finish-start; ng=max(2,round(D_/230)) if kind!='drag' else 1; gates=[round(start+D_*(i+1)/ng,1) for i in range(ng)]
    f=lambda a,k: [round(float(q),k) for q in a]
    d=dict(id=rid,name=name,kind=kind,loop=loop,length=round(length,3),step=ds,start_s=start,finish=finish,x=f(X,2),y=f(Y,2),z=f(Z,2),half_width=f(hw,2),curv=f(curv,5),line=f(line,2),line_curv=f(lk,5),gates=gates)
    os.makedirs(f'{ROOT}/data/world/carreras',exist_ok=True); json.dump(d,open(f'{ROOT}/data/world/carreras/{rid}.json','w'),separators=(',',':'))
    r=1/np.maximum(np.abs(lk),1e-6); st=int(start/ds)
    print(f'{rid:12s} {length:6.0f} m · carrera {D_*laps:6.0f} m · {ng:2d} controles · radio mín. eje {1/np.abs(curv).max():4.0f} trazada {r.min():4.0f} · media anchura {hw.min():.1f}-{hw.max():.1f} · pendiente {np.abs(np.gradient(Y)/ds).max()*100:.0f} %')
    return dict(id=rid,name=name,kind=kind,laps=laps,rivals=riv,night=night,traffic=TRAFFIC[rid],about=about,km=round(D_*laps/1000,2),pos=[round(float(a[st]),1) for a in (X,Y,Z)],yaw=round(float(np.arctan2(-tx[st],-tz[st])),3),
        path=[int(round(q)) for i in range(0,n,8) for q in (X[i],Z[i])])
BAD='--ilegales' in sys.argv; only=[a for k,a in enumerate(sys.argv[1:]) if not a.startswith('--') and sys.argv[k]!='--mapa']
IDX=[build(*r) for r in (ILLEGAL if BAD else RACES) if not only or r[0] in only]
INDEX=f"{ROOT}/data/world/{'ilegales' if BAD else 'carreras'}.json"
if only:      # solo unas cuantas: las demás se quedan como estaban en el índice, en el orden de la lista de arriba
    old={r['id']:r for r in json.load(open(INDEX))}; old.update({r['id']:r for r in IDX}); ALL=[old[r[0]] for r in (ILLEGAL if BAD else RACES) if r[0] in old]
else: ALL=IDX
json.dump(ALL,open(INDEX,'w'),ensure_ascii=False,separators=(',',':'))
if '--mapa' in sys.argv:
    from PIL import Image, ImageDraw
    n=len(IDX); c=5; S=480; im=Image.new('RGB',(S*c,S*((n+c-1)//c)),(20,24,30)); dr=ImageDraw.Draw(im)
    for q,r in enumerate(IDX):
        d=json.load(open(f"{ROOT}/data/world/carreras/{r['id']}.json")); X,Z=np.array(d['x']),np.array(d['z']); hw=np.array(d['half_width']); ln=np.array(d['line']); ox,oy=q%c*S,q//c*S
        k=(S-60)/max(np.ptp(X),np.ptp(Z)); tx,tz=np.gradient(X),np.gradient(Z); l=np.hypot(tx,tz); px=lambda o: [(ox+30+(a-X.min())*k,oy+34+(b-Z.min())*k) for a,b in zip(X-tz/l*o,Z+tx/l*o)]
        dr.line(px(0),fill=(90,100,115),width=6); dr.line(px(ln),fill=(255,120,40),width=1); i=int(d['start_s']/d['step']); a=px(0)[i]; dr.ellipse([a[0]-5,a[1]-5,a[0]+5,a[1]+5],fill=(60,255,90)); dr.text((ox+8,oy+8),f"{r['name']} · {r['km']} km",fill='white')
    im.save(sys.argv[sys.argv.index('--mapa')+1])
