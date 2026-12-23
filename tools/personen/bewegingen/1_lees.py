"""Leest opnames van bewegingen en bewaart per beeldje de draaiing van elk bot t.o.v. rust, in de assen van Joe (npz).

python 1_lees.py rb  <werkmap> <Male_Adult_10.fbx> <beweging.fbx> ...    # Microsoft Rocketbox; de avatar geeft de rusthouding
python 1_lees.py cmu <werkmap> <126_12.bvh>                              # CMU Motion Capture
"""
import bpy,sys,json,numpy as np
from mathutils import Matrix
RB={'Hips':'Bip01 Pelvis','Spine':'Bip01 Spine1','Chest':'Bip01 Spine2','Neck':'Bip01 Neck','Head':'Bip01 Head'}
CM={'Hips':'Hips','Spine':'Spine','Chest':'Spine1','Neck':'Neck1','Head':'Head'}
for k,s,c in (('L','L','Left'),('R','R','Right')):
    for j,b,m in (('Shoulder','Clavicle','Shoulder'),('UpperArm','UpperArm','Arm'),('LowerArm','Forearm','ForeArm'),('Hand','Hand','Hand'),('UpperLeg','Thigh','UpLeg'),('LowerLeg','Calf','Leg'),('Foot','Foot','Foot')):
        RB[k+j]='Bip01 %s %s'%(s,b); CM[k+j]=c+m
C=Matrix(((1,0,0),(0,0,1),(0,-1,0)))
def arm():
    return [o for o in bpy.data.objects if o.type=='ARMATURE'][0]
def leeg(): bpy.ops.wm.read_factory_settings(use_empty=True)
def rot(m): return m.to_3x3().normalized()
def rust(o,kaart):
    M=o.matrix_world; R={};P={}
    for j,b in kaart.items():
        bb=o.data.bones[b]; R[j]=rot(M@bb.matrix_local); P[j]=np.array(C@(M@bb.head_local))
    return R,P
def lees(o,kaart,R,frames):
    sc=bpy.context.scene; Q=[];H=[]
    for f in frames:
        sc.frame_set(int(f)); M=o.matrix_world; q=[];h=[]
        for j,b in kaart.items():
            pb=o.pose.bones[b]; D=rot(M@pb.matrix)@R[j].inverted(); D=C@D@C.inverted()
            q.append([list(r) for r in D]); h.append(list(C@(M@pb.head)))
        Q.append(q);H.append(h)
    return np.array(Q),np.array(H)
uit,MAP,bron=sys.argv[1],sys.argv[2],sys.argv[3]
if uit=='rb':
    leeg(); bpy.ops.import_scene.fbx(filepath=bron); o=arm(); R,P=rust(o,RB)
    R={k:v.copy() for k,v in R.items()}
    for f in sys.argv[4:]:
        leeg(); bpy.ops.import_scene.fbx(filepath=f); o=arm(); a=[x for x in bpy.data.actions]
        r=(int(min(x.frame_range[0] for x in a)),int(max(x.frame_range[1] for x in a)))
        Q,H=lees(o,RB,R,range(r[0],r[1]+1)); n=f.split('/')[-1].split('.')[0]
        np.savez('%s/%s.npz'%(MAP,n),Q=Q,H=H,P=np.array(list(P.values())),namen=list(RB),fps=bpy.context.scene.render.fps)
        print('KLAAR',n,len(Q),'reis',(H[-1,0]-H[0,0]).round(2),'snelheid',round(float(np.linalg.norm((H[-1,0]-H[0,0])[[0,2]])/((len(Q)-1)/30)),2),'lus-fout',np.abs(Q[0]-Q[-1]).max().round(3))
else:
    leeg(); bpy.ops.import_anim.bvh(filepath=bron,global_scale=0.056444,use_fps_scale=False,axis_forward='-Z',axis_up='Y'); o=arm(); R,P=rust(o,CM)
    n0=int(o.animation_data.action.frame_range[1]); Q,H=lees(o,CM,R,range(1,n0+1,4)); n=bron.split('/')[-1].split('.')[0]
    np.savez('%s/%s.npz'%(MAP,n),Q=Q,H=H,P=np.array(list(P.values())),namen=list(CM),fps=30); print('KLAAR',n,len(Q))
