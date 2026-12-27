"""Trazados de los circuitos nuevos: curvas (ángulo, radio) y rectas anteriores. Un optimizador los cierra con cambios mínimos, evita cruces
y escribe data/tracks/<id>.def.json, que luego construye build_track.py. Uso: python new_tracks.py [id…]"""
import numpy as np, json, os, sys, time
from scipy.optimize import minimize
R_=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# id: nombre, tipo, curvas [ángulo + derecha, radio, recta anterior], separación mínima entre tramos, alturas [fracción, m], opciones
D={}
D['montebravo']=dict(name='Autódromo de Montebravo',type='Alta velocidad',seed=11,sep=110,C=[(62,30,940),(-62,30,24),(75,290,150),(-58,36,430),(58,36,22),(78,92,230),(92,112,210),(-42,125,820),(60,135,30),(-38,125,30),(135,165,880)],
  width=[(0,15),(.2,14),(.25,12.5),(.6,12.5),(.75,13.5),(1,15)],height=[(0,0),(.12,1),(.25,7),(.38,13),(.48,9),(.6,3),(.72,-2),(.85,-1),(1,0)],
  theme=dict(grass=[1.04,1.02,.86],dry=.15,broad=[1.30,.92,.42],pine=[.9,1.0,.8],pines=-.55,mount=.45,trees=1.9,relief=3.5),bridges=(.31,.66),pace=1.018,d='Rectas interminables y chicanes salvajes en un parque centenario. Manda la velocidad punta… y saber frenar desde ella.')
D['sierra']=dict(name='Puerto de Sierra Alta',type='Montaña',seed=23,sep=62,C=[(85,42,680),(-70,58,80),(60,85,60),(-165,21,130),(160,23,130),(-150,24,110),(75,64,90),(95,48,260),(-55,95,80),(110,38,190),(-90,46,60),(70,115,160),(-120,30,290),(140,26,90),(65,75,150),(-60,88,210),(100,50,170),(110,62,90)],
  width=[(0,14),(.09,13),(.13,10),(.9,10),(.96,13),(1,14)],height=[(0,0),(.09,2),(.2,24),(.33,52),(.45,78),(.55,96),(.62,92),(.72,66),(.83,34),(.93,8),(.98,1),(1,0)],base=5.0,
  theme=dict(grass=[.86,.96,.86],dry=.05,broad=[.86,.92,.72],pine=[.78,.98,.88],pines=.9,mount=1.7,snow=.62,trees=1.5,relief=13.),bridges=(.5,),gravel=False,d='Un puerto de montaña de verdad: diez metros de ancho, horquillas y casi cien metros de desnivel. El guardarraíl está ahí mismo.')
D['puerto']=dict(name='Urbano de Puerto Escarlata',type='Urbano',seed=31,sep=58,C=[(90,20,690),(-90,17,150),(90,17,140),(90,19,250),(-45,42,250),(45,42,60),(90,16,180),(-90,15,110),(90,17,95),(-60,32,120),(60,32,55),(90,20,160)],
  width=[(0,14),(.14,13),(.2,11.5),(.9,11.5),(.95,13),(1,14)],height=[(0,0),(.15,.5),(.3,4),(.45,8),(.6,6),(.75,2),(.9,.3),(1,0)],base=2.6,wall='concrete',city=dict(h0=16,h1=78,deep=300),
  theme=dict(grass=[.9,1.,.8],dry=.1,broad=[.95,1.,.75],pine=[.9,1,.86],pines=-1.5,mount=.35,trees=.12,relief=.6,coast=[0,1,150]),bridges=(.42,.8),gravel=False,d='Muros a dos metros, ángulos rectos y rascacielos. No hay escapatorias: el que toca, paga.')
D['kurohane']=dict(name='Circuito de Kurohane',type='Técnico',seed=47,sep=58,C=[(110,44,650),(-75,52,70),(80,47,50),(-95,42,60),(150,31,100),(-60,75,110),(70,62,60),(-110,36,150),(125,40,70),(-70,58,80),(95,62,80),(140,50,130)],
  width=[(0,14),(.18,12),(.9,12),(1,14)],height=[(0,0),(.17,3),(.3,14),(.42,24),(.52,19),(.62,9),(.75,14),(.86,6),(1,0)],
  theme=dict(grass=[.95,1.0,.80],dry=.0,broad=[1.35,.80,.95],bloom=.85,pine=[.82,.95,.80],pines=-.05,mount=1.0,trees=1.35,relief=8.),bridges=(.36,),d='Curvas enlazadas sin un momento de descanso entre cerezos en flor. Aquí un coche ligero y bien puesto a punto gana a uno potente.')
D['landas']=dict(name='Gran Circuito de las Landas',type='Resistencia',seed=59,sep=120,C=[(30,260,960),(-50,50,60),(55,52,34),(88,76,520),(-50,46,1250),(50,46,30),(95,56,900),(-70,92,260),(60,165,180),(90,112,620),(-85,52,340),(80,50,120),(-40,210,480),(62,92,160),(45,185,130)],
  width=[(0,15),(.12,13),(.95,13),(1,15)],height=[(0,0),(.1,5),(.18,10),(.3,6),(.45,9),(.58,4),(.7,8),(.82,3),(.93,1),(1,0)],
  theme=dict(grass=[1.1,1.02,.74],dry=.45,broad=[1.0,.95,.62],pine=[.95,1.02,.78],pines=.75,mount=.12,trees=1.9,relief=4.5),bridges=(.2,.47,.71),d='Más de siete kilómetros entre pinares, con una recta en la que se tarda medio minuto en levantar el pie. Pensado para carreras largas.')
D['desierto']=dict(name='Óvalo del Desierto',type='Óvalo',seed=71,sep=150,C=[(180,170,760),(180,170,760)],free=False,
  width=[(0,17),(1,17)],height=[(0,0),(.5,0),(1,0)],base=3.0,wall='concrete',bank=(60.,.32),pace=1.035,inner=30.,
  theme=dict(grass=[1.75,1.30,.86],dry=1.,sand=.85,broad=[1.1,1.0,.6],pine=[.9,.9,.7],pines=-1.2,mount=.8,trees=.05,relief=2.5,rock=[1.5,.9,.6]),bridges=(),gravel=False,d='Dos rectas, dos curvas peraltadas y ningún sitio donde esconderse. A fondo, rueda con rueda y a rebufo.')
DS=2.
def solve(i,secs=9.):
    q=D[i]; C=np.array(q['C'],float); a0,R0,s0=C.T; n=len(C)
    if not q.get('free',True): return a0,R0,s0
    def un(v): a=a0+v[:n]*9; a=a+(360-a.sum())/n; return a,R0*np.exp(v[n:2*n]*.14),np.maximum(s0*np.exp(v[2*n:]*.5),[s0[0]*.95]+[14]*(n-1))
    NS=[]
    for k in range(n): NS+=[max(3,int(s0[k]/18)),max(4,int(abs(np.radians(a0[k]))*R0[k]/12))]
    NS=np.array(NS); SEG=np.repeat(np.arange(2*n),NS)
    def co(v):
        a,R,s=un(v); L=np.empty(2*n); A=np.zeros(2*n); L[::2]=s; L[1::2]=np.abs(np.radians(a))*R; A[1::2]=np.radians(a); ds=(L/NS)[SEG]; da=(A/NS)[SEG]; t=np.cumsum(da)-da/2; return np.cumsum(np.sin(t)*ds),np.cumsum(-np.cos(t)*ds),np.cumsum(ds)
    def cost(v):
        x,z,s=co(v); T=s[-1]; I=np.abs(s[:,None]-s[None]); I=np.minimum(I,T-I); Q=np.sqrt((x[:,None]-x[None])**2+(z[:,None]-z[None])**2+1e-6); bad=np.clip(q['sep']-Q,0,None)*(I>q['sep']*2.6); return (x[-1]**2+z[-1]**2)*2e-2+(bad**2).sum()*6e-3+(v**2).sum()
    r_=np.random.default_rng(q['seed']); best=None; t=time.time()
    while time.time()-t<secs:
        r=minimize(cost,np.clip(r_.normal(0,.9 if best is not None else 0,3*n),-2,2),method='L-BFGS-B',bounds=[(-3,3)]*(3*n),options=dict(maxiter=120))
        if best is None or r.fun<best.fun: best=r
    x,z,_=co(best.x); print(i,'coste %.1f · cierre %.2f m'%(best.fun,np.hypot(x[-1],z[-1]))); return un(best.x)
def write(i):
    q=D[i]; a,R,s=solve(i); L=np.abs(np.radians(a))*R; T=float((L+s).sum()); at=0.; run=[]; st=[dict(s=[150,240],side=-1,rows=18,roof=True),dict(s=[255,405],side=-1,rows=22,roof=True),dict(s=[420,500],side=-1,rows=18,roof=True)]; heavy=[]
    for k in range(len(a)):
        b=at+s[k]; e=b+L[k]; sd=-1 if a[k]>0 else 1; at=e; prev=s[k]
        if q.get('gravel',True) and (prev>90 or R[k]>80):
            run.append(dict(s=[round(b-8),round(min(e+25,b+L[k]*.7+70))],side=sd,type='runoff' if (R[k]<60 and k%3==0) else 'gravel'))
        if not q.get('gravel',True) and prev>170 and R[k]<70 and not q.get('city') and q.get('free',True): run.append(dict(s=[round(b-6),round(b+L[k]*.5)],side=sd,type='gravel'))
        if prev>200 and k: heavy.append((prev,b,min(L[k],90.),sd))
    for _,b,l,sd in sorted(heavy,reverse=True)[:3 if not q.get('city') else 2]:
        if q.get('city'): st.append(dict(s=[round(b-78),round(b-14)],side=sd,rows=12,roof=False)); continue      # en ciudad, antes de la esquina
        if q['type']!='Montaña': st.append(dict(s=[round(b+8),round(b+8+max(46,min(l,84)))],side=sd,rows=12,roof=False))
    f=lambda l: [[round(u*T,1),v] for u,v in l if u<1.]
    d=dict(id=i,name=q['name'],country='Ficticio',type=q['type'],desc=q['d'],seed=q['seed'],corners=[[round(float(v),3) for v in t] for t in zip(a,R,s)],width=[[round(u*T,1),v] for u,v in q['width']],height=f(q['height']),start_s=330,grid_side=-1,
        pit=dict(side=1,entry=[25,120],lane=[120,500],exit=[500,610],offset=16.,speed_limit=80,boxes=12),runoff=run,stands=st,bridges=[round(u*T) for u in q['bridges']],theme=q['theme'])
    for k in ('base','wall','city','bank','inner','pace'):      # pace: lo que la vuelta calculada peca de optimista aquí (medido con la IA)
        if k in q: d[k]=q[k]
    json.dump(d,open(f'{R_}/data/tracks/{i}.def.json','w'),ensure_ascii=False,indent=1); return i,T,a,R,s
if __name__=='__main__':
    from multiprocessing import Pool
    ids=sys.argv[1:] or list(D)
    with Pool(4) as p: out=p.map(write,ids,chunksize=1)
    if os.environ.get('FOTO'):
        import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
        fg,ax=plt.subplots(2,3,figsize=(15,10))
        for A,(i,T,a,R,s) in zip(ax.ravel(),out):
            k=[]
            for u in range(len(a)): k+=[np.zeros(int(s[u]/DS))]; n=max(3,int(abs(np.radians(a[u]))*R[u]/DS)); k+=[np.full(n,np.radians(a[u])/n)]
            k=np.concatenate(k); th=np.cumsum(k); x,z=np.cumsum(np.sin(th))*DS,np.cumsum(-np.cos(th))*DS; A.scatter(x,-z,c=np.abs(k),s=3,cmap='turbo'); A.set_aspect('equal'); A.set_title(f'{i} {T:.0f} m')
            for u in range(0,len(x),150): A.text(x[u],-z[u],str(int(u*DS)),fontsize=7)
        plt.tight_layout(); plt.savefig(os.environ['FOTO'],dpi=70)
