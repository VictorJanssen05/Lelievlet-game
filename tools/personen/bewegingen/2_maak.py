"""Maakt data/bewegingen.json: elke beweging als lus, met de heuphoogte op maat van Joe.

python 2_maak.py <werkmap> data/bewegingen.json
"""
from omzetten import *
uit={"botten":B,"klemmen":{}}
jb=np.linalg.norm(J['LLowerLeg']-J['LUpperLeg'])+np.linalg.norm(J['LFoot']-J['LLowerLeg'])
def bewaar(naam,R,mid,duur,pas):
    q=np.array([[quat(R[f,b]) for b in range(R.shape[1])] for f in range(len(R))])
    for f in range(1,len(q)):
        s=np.sum(q[f]*q[f-1],1)<0; q[f][s]*=-1
    uit["klemmen"][naam]={"beelden":len(q),"duur":round(float(duur),4),"pas":round(float(pas),4),
        "q":[int(round(x*10000)) for x in q.reshape(-1)],"heup":[int(round(x*10000)) for x in mid.reshape(-1)]}
    print(naam,len(q),'duur',round(duur,2),'pas',round(pas,2),'heup',mid.mean(0).round(3),mid.min(0).round(3),mid.max(0).round(3))
def loop(naam,bron,stap=1):
    Q,H,P=laad(bron); R=zet_om(Q,H,P)
    s=jb/(np.linalg.norm(P[B.index('LLowerLeg')]-P[B.index('LUpperLeg')])+np.linalg.norm(P[B.index('LFoot')]-P[B.index('LLowerLeg')]))
    mid=(H[:,B.index('LUpperLeg')]+H[:,B.index('RUpperLeg')])/2*s
    n=len(R)-1; reis=(mid[-1]-mid[0]); mid=mid-np.arange(n+1)[:,None]/n*reis
    mid[:,0]-=mid[:,0].mean(); mid[:,2]-=mid[:,2].mean()
    voet=(H[:,B.index('LFoot')]-H[:,0])[:n,2]; k=int(np.argmax(voet)) if reis[2]>.5 else 0
    ix=(np.arange(0,n,stap)+k)%n
    bewaar(naam,R[ix],mid[ix],n/30,reis[2])
loop('staan','m_idle_neutral_01',3)
loop('wandel','m_walk_neutral'); loop('stap','m_walk_fast_02'); loop('jog','m_run_neutral_02'); loop('ren','m_run_fast_01')
# borstcrawl: beste herhaling zoeken en de naad wegwerken
Q,H,P=laad('126_12'); R=zet_om(Q,H,P); best=None
for a in range(60,330):
    for n in range(56,76):
        if a+n+8>=len(R): continue
        e=np.abs(R[a:a+8]-R[a+n:a+n+8]).mean()
        if best is None or e<best[0]: best=(e,a,n)
e,a,n=best; print('crawl lus',best)
from math import atan2
kop=(H[a:a+n,4]-H[a:a+n,0]).mean(0); yaw=atan2(kop[0],kop[2]); c,s=np.cos(-yaw),np.sin(-yaw); Y=np.array([[c,0,s],[0,1,0],[-s,0,c]]); print('koers',yaw)
R=np.einsum('ij,fbjk->fbik',Y,R)
def orth(m): u,_,v=np.linalg.svd(m); return u@v
K=8; S=R[a:a+n].copy()
for i in range(K):
    w=(i+1)/(K+1)      # begin vloeit over uit wat er na het eind kwam
    for b in range(S.shape[1]): S[i,b]=orth((1-w)*R[a+n+i,b]+w*R[a+i,b])
ix=np.arange(0,n,2); bewaar('crawl',S[ix],np.zeros((len(ix),3)),n/30,2.6)
json.dump(uit,open(sys.argv[2],'w'),separators=(',',':'))
