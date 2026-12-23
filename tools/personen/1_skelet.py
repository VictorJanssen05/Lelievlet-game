import sys
import bpy,numpy as np,math
from mathutils import Vector,Matrix
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=sys.argv[1])
sc=bpy.context.scene
ms=[o for o in bpy.data.objects if o.type=='MESH']
for o in ms:
    m=o.matrix_world.copy();o.parent=None;o.data=o.data.copy();o.data.transform(m);o.matrix_world=Matrix()
for o in list(bpy.data.objects):
    if o.type!='MESH':bpy.data.objects.remove(o)
def sel(os,act=None):
    bpy.ops.object.select_all(action='DESELECT')
    for o in os:o.select_set(True)
    bpy.context.view_layer.objects.active=act or os[0]
# bones
J={'Hips':((0,.01,.93),(0,.01,1.03),None),'Spine':((0,.01,1.03),(0,.015,1.2),'Hips'),'Chest':((0,.015,1.2),(0,.005,1.455),'Spine'),
'Neck':((0,.005,1.455),(0,-.03,1.545),'Chest'),'Head':((0,-.03,1.545),(0,-.03,1.72),'Neck')}
for s,n in((1,'L'),(-1,'R')):
    p=lambda x,y,z:(s*x,y,z)
    J.update({n+'Shoulder':(p(.03,.01,1.42),p(.18,.015,1.375),'Chest'),n+'UpperArm':(p(.18,.015,1.375),p(.30,.012,1.165),n+'Shoulder'),
    n+'LowerArm':(p(.30,.012,1.165),p(.40,-.05,1.0),n+'UpperArm'),n+'Hand':(p(.40,-.05,1.0),p(.472,-.095,.928),n+'LowerArm'),
    n+'Fingers1':(p(.472,-.095,.928),p(.494,-.112,.89),n+'Hand'),n+'Fingers2':(p(.494,-.112,.89),p(.51,-.125,.852),n+'Fingers1'),
    n+'Thumb1':(p(.405,-.09,.975),p(.413,-.145,.945),n+'Hand'),n+'Thumb2':(p(.413,-.145,.945),p(.42,-.19,.925),n+'Thumb1'),
    n+'UpperLeg':(p(.09,.01,.90),p(.118,.04,.49),'Hips'),n+'LowerLeg':(p(.118,.04,.49),p(.145,.045,.085),n+'UpperLeg'),
    n+'Foot':(p(.145,.045,.085),p(.152,-.07,.03),n+'LowerLeg')})
arm=bpy.data.objects.new('Rig',bpy.data.armatures.new('Rig'));sc.collection.objects.link(arm)
sel([arm]);bpy.ops.object.mode_set(mode='EDIT')
for k,(h,t,p) in J.items():
    b=arm.data.edit_bones.new(k);b.head=h;b.tail=t
    if p:b.parent=arm.data.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT')
# solid voxel proxy: rasterise, close, flood-fill outside, geodesic distance per bone
h=.008;lo=np.array([-.56,-.24,-.05]);N=(np.array([1.12,.44,1.82])/h).astype(int)
occ=np.zeros(N,bool)
for o in ms:
    if o.name.startswith(('Hair',)):continue
    o.data.calc_loop_triangles();v=np.array([x.co for x in o.data.vertices]);t=v[np.array([x.vertices for x in o.data.loop_triangles])]
    n=14
    for i in range(n):
        for j in range(n-i):
            a,b=i/(n-1),j/(n-1);q=t[:,0]*(1-a-b)+t[:,1]*a+t[:,2]*b;I=((q-lo)/h).astype(int);occ[tuple(I.T)]=True
def dil(m):
    r=m.copy()
    for ax in range(3):
        for d in(1,-1):
            r|=np.roll(m,d,ax)
    return r
w=dil(dil(occ));out=np.zeros(N,bool);out[0]=out[-1]=True;out[:,0]=out[:,-1]=True;out[:,:,0]=out[:,:,-1]=True;out&=~w
while True:
    n=dil(out)&~w;n|=out
    if n.sum()==out.sum():break
    out=n
solid=~dil(dil(out));solid|=occ
print('solid',solid.sum(),'occ',occ.sum())
names=[k for k in J]
from heapq import heappush,heappop
D=[]
X=np.stack(np.meshgrid(*[np.arange(n) for n in N],indexing='ij'),-1)*h+lo+h/2
for k in names:
    a,b=map(np.array,J[k][:2]);d=b-a;ts=np.clip(((X-a)@d)/(d@d),0,1);e=np.linalg.norm(X-a-ts[...,None]*d,axis=-1)
    g=np.where(solid&(e<h*1.3),e,9.)   # geodesic by relaxation, 6+12 neighbours approximated by chamfer sweeps
    for it in range(200):
        o=g
        for ax in range(3):
            for s in(1,-1):o=np.minimum(o,np.roll(g,s,ax)+h)
        for ax,bx in((0,1),(0,2),(1,2)):
            for s in(1,-1):
                for u in(1,-1):o=np.minimum(o,np.roll(g,(s,u),(ax,bx))+h*1.414)
        o=np.where(solid,o,9.)
        if it>60 and np.array_equal(o,g):break
        if it>45:g=o;break
        g=o
    D.append(np.minimum(g,e+1.0).astype(np.float32))
D=np.array(D)
W=1/(D+.012)**4;W/=W.sum(0)
# smooth weights inside the solid
S=solid.astype(np.float32)
for it in range(5):
    A=W*S;c=S.copy();B=A.copy()
    for ax in range(3):
        for s in(1,-1):B+=np.roll(A,s,ax+1);c+=np.roll(S,s,ax)
    W=np.where(S>0,B/np.maximum(c,1),W)
hi_=names.index('Head')
for o in ms:
    v=np.array([x.co for x in o.data.vertices]);I=((v-lo)/h).astype(int);w=W[(slice(None),)+tuple(I.T)].T.copy()
    if o.name.startswith(('Hair','Eyes','Mouth')):w[:]=0;w[:,hi_]=1
    if o.name.startswith('Face'):
        f=np.clip((v[:,2]-1.50)/.05,0,1)[:,None];r=np.zeros_like(w);r[:,hi_]=1;w=w*(1-f)+r*f
    if o.name.startswith('Shoes') or 'Feet' in o.name:
        for s,n in((1,'L'),(-1,'R')):
            q=v[:,0]*s>0;f=np.clip((.115-v[q,2])/.03,0,1)[:,None];r=np.zeros((q.sum(),len(names)));r[:,names.index(n+'Foot')]=1;w[q]=w[q]*(1-f)+r*f
    if o.name.startswith(('Legs','Shorts','Shoes')):   # never the other leg, never arms
        for s,n in((1,'R'),(-1,'L')):
            f=np.clip(.5+v[:,0]*s/.02,0,1)
            for k in names:
                if k in(n+'UpperLeg',n+'LowerLeg',n+'Foot'):w[:,names.index(k)]*=1-f
        for i,k in enumerate(names):
            if any(q in k for q in('Arm','Hand','Finger','Thumb')):w[:,i]=0
    top=np.argsort(-w,1)[:,4:];np.put_along_axis(w,top,0,1);w/=w.sum(1,keepdims=True)
    for i,k in enumerate(names):
        g=o.vertex_groups.new(name=k)
        for x in np.nonzero(w[:,i]>.004)[0]:g.add([int(x)],float(w[x,i]),'REPLACE')
    md=o.modifiers.new('a','ARMATURE');md.object=arm;o.parent=arm
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2])
