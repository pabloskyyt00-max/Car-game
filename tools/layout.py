"""Trazado del circuito: curvas (ángulo, radio) + rectas; un optimizador cierra el circuito y evita cruces."""
import numpy as np, sys, json
from scipy.optimize import minimize
DS=2.0
# (ángulo en grados [+ derecha], radio, recta posterior)
C=[( 100, 46,110),(-62, 72, 95),( 72,125,360),(-158,30,170),( 66,170,130),( 96, 58,230),(-54,46, 30),( 62,46,300),
   (-84,135,120),( 98, 74,170),( 58, 62,110),(-46,95,150),(112, 52,60),(100,84,0)]
MAIN=860.
ang0=np.array([c[0] for c in C],float); R0=np.array([c[1] for c in C],float); st0=np.array([MAIN]+[c[2] for c in C[:-1]],float)
def curvature(ang,R,st):
    k=[]
    for i in range(len(ang)):
        k+= [np.zeros(max(2,int(round(st[i]/DS))))]
        L=abs(np.radians(ang[i]))*R[i]; n=max(3,int(round(L/DS))); k+=[np.full(n,np.radians(ang[i])/(n*DS))]
    k=np.concatenate(k)
    w=np.hanning(23); w/=w.sum()
    return np.convolve(np.concatenate([k[-30:],k,k[:30]]),w,'same')[30:-30]
def path(k):
    th=np.cumsum(k)*DS; th=th-k*DS/2
    # derecha positiva: x a la derecha, z hacia atras; rumbo 0 = -z
    return np.cumsum(np.sin(th))*DS, np.cumsum(-np.cos(th))*DS, th
def unpack(v):
    n=len(ang0); ang=ang0+v[:n]*8; ang=ang+(360-ang.sum())/n; return ang,R0*np.exp(v[n:2*n]*.12),st0*np.exp(v[2*n:]*.45)
NS=[]; 
for i in range(len(ang0)): NS+=[max(3,int(st0[i]/16)),max(4,int(abs(np.radians(ang0[i]))*R0[i]/12))]
NS=np.array(NS); SEG=np.repeat(np.arange(len(NS)),NS)
def coarse(v):
    ang,R,st=unpack(v); L=np.empty(len(NS)); A=np.zeros(len(NS)); L[0::2]=st; L[1::2]=np.abs(np.radians(ang))*R; A[1::2]=np.radians(ang)
    ds=(L/NS)[SEG]; da=(A/NS)[SEG]; th=np.cumsum(da)-da/2
    return np.cumsum(np.sin(th)*ds),np.cumsum(-np.cos(th)*ds),np.cumsum(ds)
def cost(v):
    x,z,s=coarse(v); T=s[-1]
    I=np.abs(s[:,None]-s[None]); I=np.minimum(I,T-I)
    D=np.sqrt((x[:,None]-x[None])**2+(z[:,None]-z[None])**2+1e-6)
    bad=np.clip(100-D,0,None)*(I>240)
    return (x[-1]**2+z[-1]**2)*2e-2+(bad**2).sum()*4e-3+(v**2).sum()*1.0+((T-4700)/300)**2*4
def solve(seed):
    rng=np.random.default_rng(seed); best=None; t0=time.time()
    while time.time()-t0<40:
        v=np.clip(rng.normal(0,.9,3*len(ang0)),-1.8,1.8); r=minimize(cost,v,method='L-BFGS-B',bounds=[(-2.5,2.5)]*len(v),options=dict(maxiter=120))
        if best is None or r.fun<best.fun: best=r
    return best
import time
from multiprocessing import Pool
with Pool(4) as p: rs=p.map(solve,range(4))
print([round(r.fun,1) for r in rs]); best=min(rs,key=lambda r:r.fun)
ang,R,st=unpack(best.x); k=curvature(ang,R,st); x,z,th=path(k)
n=len(x); f=np.arange(1,n+1)/n; print('error de cierre',np.hypot(x[-1],z[-1]),'longitud',n*DS); x=x-f*x[-1]; z=z-f*z[-1]
np.savez('/tmp/layout.npz',x=x,z=z,ang=ang,R=R,st=st)
print(np.round(ang),np.round(R),np.round(st))
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
plt.figure(figsize=(9,9)); plt.scatter(x,-z,c=np.abs(k),s=6,cmap='turbo'); 
for i in range(0,n,100): plt.text(x[i],-z[i],str(int(i*DS)),fontsize=7)
plt.axis('equal'); plt.savefig('/tmp/layout.png',dpi=80)
