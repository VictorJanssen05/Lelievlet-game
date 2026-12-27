"""Knipt de opnames uit assets/geluid/BRONNEN.md tot lussen zonder hoorbare naad en losse stappen en klappen.
Nodig: ffmpeg en numpy. Zet de freesound-bestanden als <nummer>.ogg in een map en draai: python knip.py <map>"""
import os,subprocess,sys
import numpy as np
S=sys.argv[1].rstrip("/")+"/"
D=os.path.join(os.path.dirname(os.path.abspath(__file__)),"../../assets/geluid/")
R=44100
def lees(i,af="anull"): return np.frombuffer(subprocess.run(["ffmpeg","-v","error","-i",f"{S}{i}.ogg","-af",af,"-ac","1","-ar",str(R),"-f","f32le","-"],capture_output=True).stdout,np.float32).copy()
def schrijf(n,x,q): subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(R),"-ac","1","-i","-","-map_metadata","-1","-c:a","libvorbis","-q:a",str(q),D+n+".ogg"],input=x.astype(np.float32).tobytes(),check=True)
def db(x): return 20*np.log10(np.sqrt((x**2).mean())+1e-9)
def lus(n,i,a,b,naad,rms,af="highpass=f=60",q=4):
    x=lees(i,af); a,b,k=int(a*R),int(b*R),int(naad*R); y=x[a:b].copy()
    if naad<=.3:   # motor/hoorn: naad op de best passende golf
        kop=x[a:a+k]; best=max(range(0,int(.12*R),2),key=lambda d:float(np.dot(kop,x[b-k-d:b-d])/(np.linalg.norm(x[b-k-d:b-d])+1e-9))); y=x[a:b-best].copy()
        cc=float(np.dot(kop,y[-k:])/(np.linalg.norm(kop)*np.linalg.norm(y[-k:])+1e-9))
    else: cc=0
    t=np.linspace(0,1,k); f=(t,1-t) if cc>.5 else (np.sin(t*np.pi/2),np.cos(t*np.pi/2))
    y[:k]=y[:k]*f[0]+y[-k:]*f[1]; y=y[:-k]
    y*=10**((rms-db(y))/20); p=np.abs(y).max()
    if p>.95: y=np.tanh(y/.95*1.0)*.95
    schrijf(n,y,q); print(n,f"{len(y)/R:.1f}s rms {db(y):.0f} piek {p:.2f} cc {cc:.2f}")
def tikken(naam,i,plekken,lang,piek,af,voor=.012):
    x=lees(i,af)
    for j,(a,b) in enumerate(plekken,1):
        s=x[int(a*R):int(b*R)]; e=np.convolve(np.abs(s),np.ones(220)/220,"same"); top=int(e.argmax()); th=np.nonzero(e[:top+1]<e[top]*.12)[0]; st=int(a*R)+(th[-1] if len(th) else 0)-int(voor*R)
        y=x[max(st,0):max(st,0)+int(lang*R)].copy(); k=int(voor*R*.7); y[:k]*=np.linspace(0,1,k); m=int(lang*R*.45); y[-m:]*=np.linspace(1,0,m)**2
        y*=10**((piek-db(y))/20); y=np.tanh(y/.9)*.9; ruw=np.abs(y).max(); schrijf(f"{naam}_{j}",y,5); print(naam,j,f"start {st/R:.2f} piek {ruw:.3f} rms {db(y):.0f}")
lus("wind",376443,8,60,4,-22,"highpass=f=70,lowpass=f=2600")
lus("water",851577,30,75,3,-22,"highpass=f=90")
lus("rib_laag",637743,20,34,.25,-18,"highpass=f=50")
lus("rib_hoog",637744,20,34,.25,-16,"highpass=f=50")
lus("diesel_klein",325298,8,22,.25,-17,"highpass=f=35")
lus("diesel_groot_laag",435656,6,27,.25,-17,"highpass=f=35")
lus("diesel_groot_hoog",264864,8,22,.25,-17,"highpass=f=35")
lus("hoorn_klein",577494,1.5,5.8,.25,-14)
lus("hoorn_groot",573826,1.2,3.8,.25,-14)
tikken("bots_zacht",445775,[(.5,1.0),(2.4,2.9),(4.3,4.8)],.60,-20,"highpass=f=45,lowpass=f=1800",.004)
tikken("bots_hard",865175,[(0,.4)],1.20,-19,"highpass=f=35,lowpass=f=6000",.004)
tikken("stap_hout",798870,[(1.6,2.1),(2.5,3.0),(3.3,3.9),(14.2,14.8)],.32,-21,"highpass=f=60")
tikken("stap_steen",640531,[(1.2,1.7),(2.4,3.0),(3.0,3.6),(3.8,4.4)],.28,-23,"highpass=f=90")
tikken("stap_gras",343696,[(.2,.75),(.8,1.3),(1.4,2.0),(2.0,2.7)],.40,-24,"highpass=f=120")
lus("klus_schuren",496287,2.6,14,.3,-22,"highpass=f=120")
lus("klus_spons",337769,40,60,.4,-29,"highpass=f=120")
lus("klus_kwast",415518,14,28,.3,-34,"highpass=f=120,lowpass=f=9000")
lus("klus_brander",244230,1,14,1.0,-20,"highpass=f=60")
tikken("klus_hamer",450874,[(.85,1.0),(1.65,1.85),(2.05,2.25),(3.15,3.4)],.19,-20,"highpass=f=60",.004)
tikken("klus_bel",452379,[(0,.5)],1.6,-26,"highpass=f=200",.002)
lus("sluis_water",547231,1.5,31,3,-20,"highpass=f=60")
lus("sluis_deur",693568,1,12.5,1.2,-23,"highpass=f=40")
tikken("sluis_klap",693568,[(33.8,35.6)],1.60,-19,"highpass=f=35,lowpass=f=6000",.01)
