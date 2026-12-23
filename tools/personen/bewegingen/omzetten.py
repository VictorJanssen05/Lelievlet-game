"""Gedeeld door 2_maak.py: draaiingen van een opname overzetten op het skelet van Joe. sys.argv[1] = werkmap."""
import sys,json
import numpy as np
MAP=sys.argv[1]
J=json.load(open(MAP+'/joe.json'));J={k:np.array(v) for k,v in J.items()}
B=['Hips','Spine','Chest','Neck','Head']+[s+j for s in 'LR' for j in ('Shoulder','UpperArm','LowerArm','Hand','UpperLeg','LowerLeg','Foot')]
VOLG={'UpperArm':'LowerArm','LowerArm':'Hand','UpperLeg':'LowerLeg','LowerLeg':'Foot'}
def boog(a,b):
    a=a/np.linalg.norm(a);b=b/np.linalg.norm(b);v=np.cross(a,b);c=a@b;K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]);return np.eye(3)+K+K@K/(1+c)
def quat(m):
    # w x y z
    t=np.trace(m)
    K=np.array([[m[0,0]-m[1,1]-m[2,2],0,0,0],[m[0,1]+m[1,0],m[1,1]-m[0,0]-m[2,2],0,0],[m[0,2]+m[2,0],m[1,2]+m[2,1],m[2,2]-m[0,0]-m[1,1],0],[m[2,1]-m[1,2],m[0,2]-m[2,0],m[1,0]-m[0,1],t]])/3
    w,v=np.linalg.eigh(K);q=v[:,-1];return q if q[3]>=0 else -q   # x y z w
def laad(n):
    d=np.load('%s/%s.npz'%(MAP,n));nm=list(d['namen']);ix=[nm.index(b) for b in B];return d['Q'][:,ix],d['H'][:,ix],d['P'][ix]
def zet_om(Q,H,P):
    A={}
    for i,b in enumerate(B):
        k=b[1:]
        if b[0] in 'LR' and k in VOLG:
            j=B.index(b[0]+VOLG[k]);A[b]=boog(J[b[0]+VOLG[k]]-J[b],P[j]-P[i])
        elif k=='Hand': A[b]=A[b[0]+'LowerArm']
        else: A[b]=np.eye(3)
    R=np.stack([Q[:,i]@A[b] for i,b in enumerate(B)],1)
    return R
