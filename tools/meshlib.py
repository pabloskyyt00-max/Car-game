"""Utilidades de malla: acumulador por material y escritor GLB mínimo (sin dependencias de Blender)."""
import numpy as np, json, struct
class Mesh:
    def __init__(s): s.p=[];s.n=[];s.u=[];s.u2=[];s.c=[];s.i=[];s.k=0
    def add(s,p,n,u,i,u2=None,c=None):
        p=np.asarray(p,np.float32).reshape(-1,3); m=len(p)
        s.p.append(p); s.n.append(np.asarray(n,np.float32).reshape(-1,3)); s.u.append(np.asarray(u,np.float32).reshape(-1,2))
        s.u2.append(np.zeros((m,2),np.float32) if u2 is None else np.asarray(u2,np.float32).reshape(-1,2))
        s.c.append(np.ones((m,4),np.float32) if c is None else np.asarray(c,np.float32).reshape(-1,4))
        s.i.append(np.asarray(i,np.uint32).reshape(-1)+s.k); s.k+=m
    def grid(s,P,U,U2=None,C=None,N=None,flip=False):
        """Rejilla [a,b,3]. Cara visible: normal = d/da x d/db (o la contraria con flip)."""
        P=np.asarray(P,float); a,b=P.shape[:2]
        if N is None: N=gridnormals(P); N=-N if flip else N
        ii=np.arange(a*b).reshape(a,b); q=np.stack([ii[:-1,:-1],ii[1:,:-1],ii[1:,1:],ii[:-1,1:]],-1).reshape(-1,4)
        t=np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]]) if not flip else np.concatenate([q[:,[0,2,1]],q[:,[0,3,2]]])
        s.add(P,N,U,t,U2,C)
    def quad(s,a,b,c,d,uv=((0,1),(1,1),(1,0),(0,0)),col=None):
        a,b,c,d=map(lambda v:np.asarray(v,float),(a,b,c,d)); n=np.cross(b-a,d-a); n/=np.linalg.norm(n)+1e-12
        s.add([a,b,c,d],[n]*4,uv,[0,1,2,0,2,3],None,None if col is None else [col]*4)
    def box(s,center,size,X=(1,0,0),Y=(0,1,0),Z=(0,0,1),uvs=1.0,skip=(),col=None):
        c=np.asarray(center,float); X,Y,Z=[np.asarray(v,float) for v in (X,Y,Z)]; hx,hy,hz=[v/2 for v in size]
        F={'+x':(X,-Z,Y,hx,hz,hy),'-x':(-X,Z,Y,hx,hz,hy),'+y':(Y,X,-Z,hy,hx,hz),'-y':(-Y,X,Z,hy,hx,hz),'+z':(Z,X,Y,hz,hx,hy),'-z':(-Z,-X,Y,hz,hx,hy)}
        for k,(n,r,u,dn,dr,du) in F.items():
            if k in skip: continue
            o=c+n*dn; w=2*dr*uvs; h=2*du*uvs
            s.quad(o-r*dr-u*du,o+r*dr-u*du,o+r*dr+u*du,o-r*dr+u*du,((0,h),(w,h),(w,0),(0,0)),col)
    def tube(s,a,b,r0,r1=None,n=8,col=None,cap=False,uvs=1.0):
        a=np.asarray(a,float);b=np.asarray(b,float); r1=r0 if r1 is None else r1; d=b-a; L=np.linalg.norm(d); d/=L
        t=np.array([1,0,0]) if abs(d[0])<.9 else np.array([0,1,0]); x=np.cross(d,t); x/=np.linalg.norm(x); y=np.cross(d,x)
        th=np.linspace(0,2*np.pi,n+1); ring=np.cos(th)[:,None]*x+np.sin(th)[:,None]*y
        P=np.stack([a+ring*r0,b+ring*r1],1); N=np.stack([ring,ring],1); U=np.stack([np.stack([th/(2*np.pi)*2*np.pi*r0*uvs,np.zeros(n+1)],-1),np.stack([th/(2*np.pi)*2*np.pi*r0*uvs,np.full(n+1,L*uvs)],-1)],1)
        s.grid(P,U,None,None if col is None else np.tile(col,(n+1,2,1)),N)
        if cap: s.add(np.vstack([[b],b+ring*r1]),[d]*(n+2),np.zeros((n+2,2)),np.array([[0,i+1,i+2] for i in range(n)]),None,None if col is None else [col]*(n+2))
    def arrays(s): return [np.concatenate(v) for v in (s.p,s.n,s.u,s.u2,s.c,s.i)]
def gridnormals(P):
    da=np.gradient(P,axis=0); db=np.gradient(P,axis=1); n=np.cross(da,db); return n/(np.linalg.norm(n,axis=-1,keepdims=True)+1e-12)
def write_glb(path,nodes):
    """nodes: {nombre: {material: Mesh}}"""
    buf=bytearray(); views=[]; acc=[]; mats=[]; meshes=[]; ns=[]
    def put(arr,comp,typ,target,mm=False):
        while len(buf)%4: buf.append(0)
        o=len(buf); b=arr.tobytes(); buf.extend(b); views.append(dict(buffer=0,byteOffset=o,byteLength=len(b),target=target))
        a=dict(bufferView=len(views)-1,componentType=comp,count=len(arr),type=typ)
        if mm: a['min']=[float(v) for v in arr.min(0)]; a['max']=[float(v) for v in arr.max(0)]
        acc.append(a); return len(acc)-1
    tris=0
    for name,ms in nodes.items():
        prims=[]
        for mat,m in ms.items():
            if m.k==0: continue
            p,n,u,u2,c,i=m.arrays()
            if mat not in mats: mats.append(mat)
            tris+=len(i)//3
            at=dict(POSITION=put(p,5126,'VEC3',34962,True),NORMAL=put(n,5126,'VEC3',34962),TEXCOORD_0=put(u,5126,'VEC2',34962))
            if np.any(u2): at['TEXCOORD_1']=put(u2,5126,'VEC2',34962)      # lo que vale lo de siempre no se guarda
            if np.any(c!=1): at['COLOR_0']=put(c,5126,'VEC4',34962)
            prims.append(dict(attributes=at,indices=put(i.astype(np.uint32),5125,'SCALAR',34963),material=mats.index(mat)))
        if not prims: continue
        meshes.append(dict(name=name,primitives=prims)); ns.append(dict(name=name,mesh=len(meshes)-1))
    g=dict(asset=dict(version='2.0',generator='vertice'),scene=0,scenes=[dict(nodes=list(range(len(ns))))],nodes=ns,meshes=meshes,accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(buf))],materials=[dict(name=m) for m in mats])
    j=json.dumps(g).encode(); j+=b' '*(-len(j)%4); b=bytes(buf)+b'\0'*(-len(buf)%4)
    with open(path,'wb') as f: f.write(struct.pack('<III',0x46546C67,2,28+len(j)+len(b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(b),0x004E4942)+b)
    print(f'{path}: {len(ns)} nodos, {tris} triángulos, {len(buf)/1e6:.1f} MB')
