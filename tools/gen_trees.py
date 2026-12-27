"""Árboles y personas: malla cercana (GLB) + impostores renderizados con Cycles para la distancia."""
import numpy as np, sys, os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from meshlib import Mesh, write_glb
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/assets/track/'
def rot(v,ax,a): ax=ax/np.linalg.norm(ax); return v*np.cos(a)+np.cross(ax,v)*np.sin(a)+ax*np.dot(ax,v)*(1-np.cos(a))
def card(m,c,x,y,s,nrm,ao):
    P=[c-x*s-y*s,c+x*s-y*s,c+x*s+y*s,c-x*s+y*s]; m.add(P,[nrm]*4,[(0,1),(1,1),(1,0),(0,0)],[0,1,2,0,2,3],None,[(ao,ao,ao,1)]*4)
def broad(seed):
    r=np.random.default_rng(seed); w,l=Mesh(),Mesh(); tips=[]; Ht=9.5; cen=np.array([0,Ht*.62,0])
    def br(p,d,L,rad,lv):
        q=p; seg=3
        for s in range(seg):
            d2=d+r.normal(0,.13,3); d2/=np.linalg.norm(d2); e=q+d2*L/seg; w.tube(q,e,rad*(1-.22*s),rad*(1-.22*(s+1)),n=max(4,8-lv*2),uvs=.6); q=e; d=d2
            if lv>=2 or (lv==1 and s>0): tips.append(q)
        if lv<3:
            for b in range(4 if lv<2 else 3):
                ax=np.cross(d,r.normal(size=3)); n=rot(d,ax,r.uniform(.5,1.05)); n[1]+=.22; br(q if b<2 else p+(q-p)*r.uniform(.55,.95),n/np.linalg.norm(n),L*r.uniform(.62,.80),rad*.52,lv+1)
        else: tips.append(q)
    br(np.array([0,-.3,0.]),np.array([.04,1,0.]),3.6,.24,0)
    for t in tips:
        for _ in range(2):
            c=t+r.normal(0,.42,3)*np.array([1,.8,1]); a=r.normal(size=3); a/=np.linalg.norm(a); b=np.cross(a,r.normal(size=3)); b/=np.linalg.norm(b); o=c-cen; dist=np.linalg.norm(o/np.array([3.6,3.6,3.6])); nr=o/np.linalg.norm(o)*.85+np.array([0,.45,0]); card(l,c,a,b,r.uniform(.62,.95),nr/np.linalg.norm(nr),np.clip(.35+.65*dist,.35,1))
    return {'bark':w,'leaf_broad':l}
def pine(seed):
    r=np.random.default_rng(seed); w,l=Mesh(),Mesh(); Ht=13.; w.tube([0,-.3,0],[0,Ht,0],.2,.03,n=7,uvs=.6); y=1.5
    while y<Ht-.3:
        t=(y-1.5)/(Ht-1.5); L=3.0*(1-t)**.85+.35; n=int(5+4*(1-t)); a0=r.uniform(0,6.28)
        for q in range(n):
            a=a0+q*2*np.pi/n+r.normal(0,.15); d=np.array([np.cos(a),-.22-.18*(1-t)+r.normal(0,.05),np.sin(a)]); d/=np.linalg.norm(d); side=np.cross(d,[0,1,0]); side/=np.linalg.norm(side); c=np.array([0,y,0])+d*L*.52
            u=np.cross(side,d); nr=np.array([np.cos(a)*.6,.75,np.sin(a)*.6]); nr/=np.linalg.norm(nr)
            P=[c-side*L*.42-d*L*.5,c+side*L*.42-d*L*.5,c+side*L*.42+d*L*.5,c-side*L*.42+d*L*.5]; l.add(P,[nr]*4,[(0,1),(1,1),(1,0),(0,0)],[0,1,2,0,2,3],None,[(.45,.45,.45,1)]*2+[(1,1,1,1)]*2)
            P=[c-u*L*.26-d*L*.5,c+u*L*.26-d*L*.5,c+u*L*.26+d*L*.5,c-u*L*.26+d*L*.5]; l.add(P,[nr]*4,[(0,1),(1,1),(1,0),(0,0)],[0,1,2,0,2,3],None,[(.4,.4,.4,1)]*2+[(.9,.9,.9,1)]*2)
        y+=.27+.17*(1-t)
    return {'bark':w,'leaf_pine':l}
def person():
    m=Mesh(); sk=(1,0,0,1); sh=(0,1,0,1); pa=(0,0,1,1)       # r piel, g camiseta, b pantalón
    def ball(c,s,col,n=7,k=5):
        th=np.linspace(0,2*np.pi,n+1); ph=np.linspace(.0,np.pi,k); T,Pp=np.meshgrid(th,ph,indexing='ij'); N=np.stack([np.cos(T)*np.sin(Pp),np.cos(Pp),np.sin(T)*np.sin(Pp)],-1); m.grid(N*np.array(s)+c,np.zeros(N.shape[:2]+(2,)),None,np.tile(col,N.shape[:2]+(1,)),N,flip=True)
    ball((0,1.02,.02),(.085,.115,.10),sk); ball((0,1.075,-.015),(.092,.09,.105),(0,0,0,1),6,4); ball((0,.68,0),(.19,.27,.125),sh)
    for e in (-1,1):
        m.tube((e*.2,.84,0),(e*.27,.62,.10),.05,.045,n=5,col=sh); m.tube((e*.27,.62,.10),(e*.17,.55,.30),.04,.035,n=5,col=sk,cap=True); m.tube((e*.09,.46,0),(e*.10,.47,.40),.078,.065,n=5,col=pa); m.tube((e*.10,.47,.40),(e*.10,.05,.42),.06,.05,n=5,col=pa,cap=True)
    return {'person':m}
write_glb(R+'props.glb',{'tree_broad':broad(5),'tree_pine':pine(3),'person':person()})
if '--impostor' in sys.argv:
    import bpy, math
    for nm in ('tree_broad','tree_pine'):
        bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=R+'props.glb'); sc=bpy.context.scene
        for o in list(sc.objects):
            if o.name!=nm: bpy.data.objects.remove(o)
        o=sc.objects[nm]
        for m in o.data.materials:
            m.use_nodes=True; nt=m.node_tree; nt.nodes.clear(); out=nt.nodes.new('ShaderNodeOutputMaterial'); em=nt.nodes.new('ShaderNodeEmission'); im=nt.nodes.new('ShaderNodeTexImage'); im.image=bpy.data.images.load(R+'../tex/'+{'bark':'bark_a.png'}.get(m.name.split('.')[0],m.name.split('.')[0]+'.png')); tr=nt.nodes.new('ShaderNodeBsdfTransparent'); mx=nt.nodes.new('ShaderNodeMixShader'); vc=nt.nodes.new('ShaderNodeVertexColor'); mu=nt.nodes.new('ShaderNodeMixRGB'); mu.blend_type='MULTIPLY'; mu.inputs[0].default_value=1
            nt.links.new(im.outputs[0],mu.inputs[1]); nt.links.new(vc.outputs[0],mu.inputs[2]); nt.links.new(mu.outputs[0],em.inputs[0]); nt.links.new(tr.outputs[0],mx.inputs[1]); nt.links.new(em.outputs[0],mx.inputs[2]); nt.links.new(mx.outputs[0],out.inputs[0])
            if m.name.startswith('leaf'): nt.links.new(im.outputs[1],mx.inputs[0])
            else: mx.inputs[0].default_value=1
        S=15.; cd=bpy.data.cameras.new('c'); cd.type='ORTHO'; cd.ortho_scale=S; c=bpy.data.objects.new('c',cd); sc.collection.objects.link(c); c.location=(0,-40,S/2-.4); c.rotation_euler=(math.pi/2,0,0); sc.camera=c
        sc.render.engine='CYCLES'; sc.cycles.samples=24; sc.cycles.transparent_max_bounces=64; sc.render.film_transparent=True; sc.render.resolution_x=sc.render.resolution_y=512; sc.view_settings.view_transform='Standard'; sc.render.image_settings.color_mode='RGBA'; sc.render.filepath=R+'../tex/imp_'+nm+'.png'; bpy.ops.render.render(write_still=True)
