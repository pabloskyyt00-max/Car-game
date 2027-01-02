"""Comprueba que la chapa cubre las ruedas de cada coche. Mide desde arriba, en trece puntos del arco y tres anchos del neumático, si hay carrocería
por encima de la goma. Uso: python tools/check_arches.py [carpeta con los .glb]   Sale con error si asoma alguna rueda que no debe."""
import struct,json,glob,os,sys
import numpy as np
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FREE={'brennard_fb24','brennard_special','dunmore_highboy','dunmore_ovalone','tarvos_monoposto'}       # ruedas descubiertas a propósito
CYCLE={'brennard_skiff','brennard_colossus','edelhorn_bergkonig'}      # guardabarros sueltos: la punta de atrás queda unos centímetros por debajo
T={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8}
N={'VEC3':3,'SCALAR':1,'VEC4':4,'VEC2':2}
def load(f,node='Body'):
    b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bb=b[20+n+8:]
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; o=v.get('byteOffset',0)+a.get('byteOffset',0)
        c=a['count']*N[a['type']]; r=np.frombuffer(bb,T[a['componentType']],c,o)
        return r.reshape(-1,N[a['type']]) if N[a['type']]>1 else r
    mats=[m['name'] for m in j['materials']]
    out=[]
    for nd in j['nodes']:
        if nd.get('name')==node:
            for p in j['meshes'][nd['mesh']]['primitives']:
                out.append((mats[p['material']],acc(p['attributes']['POSITION']).astype(float),acc(p['indices']).astype(int).reshape(-1,3)))
    return out
def top(tris,x,z):
    a,b,c=tris[:,0],tris[:,1],tris[:,2]
    d=(b[:,2]-c[:,2])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,2]-c[:,2])
    with np.errstate(all='ignore'):
        u=((b[:,2]-c[:,2])*(x-c[:,0])+(c[:,0]-b[:,0])*(z-c[:,2]))/d
        v=((c[:,2]-a[:,2])*(x-c[:,0])+(a[:,0]-c[:,0])*(z-c[:,2]))/d
    w=1-u-v
    k=(u>=-1e-6)&(v>=-1e-6)&(w>=-1e-6)&(np.abs(d)>1e-12)
    if not k.any(): return -1.0
    return float((u[k]*a[k,1]+v[k]*b[k,1]+w[k]*c[k,1]).max())
res=[]
for f in sorted(glob.glob((sys.argv[1] if len(sys.argv)>1 else ROOT+'/assets/car/gen')+'/*.glb')):
    id=os.path.basename(f)[:-4]
    s=json.load(open(f'{ROOT}/data/vehicles/{id}.json'))
    if s.get('bike'): continue
    g=s.get('geometry',s)
    res.append((id,f,s))

from multiprocessing import Pool
def one(q):
    id,f,s=q
    j=json.load(open(f[:-4]+'.json'))
    prim=load(f); R=s['wheel_radius']; tw=s['track_half']
    tris=np.concatenate([v[i] for m,v,i in prim if m!='Glass']); hw=max(v[:,0].max() for m,v,i in load(f,'Tyre'))
    out=[]
    for z0,k in ((s['wheelbase_front_z'],'del'),(s['wheelbase_rear_z'],'tras')):
        sel=tris[(tris[:,:,2].min(1)<z0+R*1.2)&(tris[:,:,2].max(1)>z0-R*1.2)]
        bad=0;n=0;gap=0
        for dz in np.linspace(-0.85,0.85,13)*R:
            for x in (tw-.75*hw,tw,tw+.75*hw):
                t=top(sel,x,z0+dz); y=R+(R*R-dz*dz)**.5
                n+=1
                if t<y: bad+=1; gap=max(gap,y-max(t,0))
        out.append((k,bad/n,gap))
    return id,s['category'],out
if __name__=='__main__':
    with Pool(3) as p: r=p.map(one,res)
    r.sort(key=lambda q:-max(a[1] for a in q[2]))
    bad=0
    for id,c,o in r:
        w=max(a[1] for a in o); g=max(a[2] for a in o)
        if w==0 or id in FREE or (id in CYCLE and g<.12): continue
        bad+=1; print('FALLO %-22s %-24s '%(id,c)+'  '.join('%s %3d%% %.2f'%(k,100*b,x) for k,b,x in o))
    print(f'{len(r)} coches, {bad} con ruedas que asoman por la chapa'); sys.exit(1 if bad else 0)
