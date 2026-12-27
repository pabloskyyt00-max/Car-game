import sys,bisect,math
D,n=sys.argv[1],int(sys.argv[2]); own={}; seen=[]
for k in range(n):
    try: ls=open(f'{D}/r{k}.txt').read().split('\n')
    except OSError: continue
    for l in ls:
        q=l.split()
        if len(q)!=7: continue
        if q[0]=='yo': own.setdefault(int(q[1]),[]).append([float(x) for x in q[2:]])
        else: seen.append((k,int(q[1]),[float(x) for x in q[2:]]))
from collections import defaultdict
E=defaultdict(list)
for k,i,(t,x,y,z,fr) in seen:
    o=own.get(i,[]); j=bisect.bisect(o,[t])
    if j<1 or j>=len(o) or fr>1: continue
    a,b=o[j-1],o[j]; 
    if b[0]-a[0]>0.2: continue
    f=(t-a[0])/max(1e-6,b[0]-a[0]); p=[a[c]+(b[c]-a[c])*f for c in (1,2,3)]
    E[(k,i)].append((math.dist(p,(x,y,z)),t,a[4]))
for (k,i),v in sorted(E.items()):
    e=sorted(x[0] for x in v); m=len(e)
    # tirones: salto de la posición vista entre muestras respecto a la velocidad
    w=max(v)
    print(f'copia {k} ve a {str(i)[:6]}: {m} muestras · error medio {sum(e)/m:.2f} m · 95 % < {e[int(m*.95)]:.2f} · peor {e[-1]:.2f} m (a {w[2]*3.6:.0f} km/h)')
