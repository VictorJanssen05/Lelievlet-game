"""Knipt de opnames uit assets/geluid/BRONNEN.md tot lussen zonder hoorbare naad en losse stappen en klappen.
Nodig: ffmpeg en numpy. Zet de freesound-bestanden als <nummer>.ogg in een map en draai: python knip.py <map> [naam ...]
Met namen erbij maakt hij alleen die bestanden (het deel voor _1, _2)."""
import os,subprocess,sys
import numpy as np
S=sys.argv[1].rstrip("/")+"/"
D=os.path.join(os.path.dirname(os.path.abspath(__file__)),"../../assets/geluid/")
R=44100
ALLEEN=set(sys.argv[2:])
def lees(i,af="anull"): return np.frombuffer(subprocess.run(["ffmpeg","-v","error","-i",f"{S}{i}.ogg","-af",af,"-ac","1","-ar",str(R),"-f","f32le","-"],capture_output=True).stdout,np.float32).copy()
def schrijf(n,x,q): subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(R),"-ac","1","-i","-","-map_metadata","-1","-c:a","libvorbis","-q:a",str(q),D+n+".ogg"],input=x.astype(np.float32).tobytes(),check=True)
def db(x): return 20*np.log10(np.sqrt((x**2).mean())+1e-9)
def lus(n,i,a,b,naad,rms,af="highpass=f=60",q=4):
    if ALLEEN and n not in ALLEEN: return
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
    if ALLEEN and naam not in ALLEEN: return
    x=lees(i,af)
    for j,(a,b) in enumerate(plekken,1):
        s=x[int(a*R):int(b*R)]; e=np.convolve(np.abs(s),np.ones(220)/220,"same"); top=int(e.argmax()); th=np.nonzero(e[:top+1]<e[top]*.12)[0]; st=int(a*R)+(th[-1] if len(th) else 0)-int(voor*R)
        y=x[max(st,0):max(st,0)+int(lang*R)].copy(); k=int(voor*R*.7); y[:k]*=np.linspace(0,1,k); m=int(lang*R*.45); y[-m:]*=np.linspace(1,0,m)**2
        y*=10**((piek-db(y))/20); y=np.tanh(y/.9)*.9; ruw=np.abs(y).max(); schrijf(f"{naam}_{j}",y,5); print(naam,j,f"start {st/R:.2f} piek {ruw:.3f} rms {db(y):.0f}")
def roepen(naam,i,plekken,hard,af,rand=.06,q=4,uit=None):
    """Een vogelroep, plons of kraak van a tot b s; hard: de sterkste 50 ms in dB, zodat elke roep even hard is; uit: s uitklinken."""
    if ALLEEN and naam not in ALLEEN: return
    x=lees(i,af); n=int(.05*R)
    for j,(a,b) in enumerate(plekken,1):
        y=x[int(a*R):int(b*R)].copy(); k=min(int(rand*R),len(y)//3); y[:k]*=np.linspace(0,1,k)**2; u=min(int((uit or rand)*R),len(y)//2) if uit else k; y[-u:]*=np.linspace(1,0,u)**2
        y*=10**((hard-20*np.log10(np.sqrt((y[:len(y)//n*n].reshape(-1,n)**2).mean(1)).max()+1e-9))/20); p=np.abs(y).max()
        if p>.95: y=np.tanh(y/.95)*.95
        schrijf(f"{naam}_{j}",y,q); print(naam,j,f"{len(y)/R:.1f}s rms {db(y):.0f} piek {p:.2f}")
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
# --- de omgeving en de zeilen, sinds de Unreal-versie (unreal/zeilkern/spel/klanken.cpp) ---
lus("riet",559483,5,80,4,-26,"highpass=f=120")
lus("blad",751473,48,110,4,-26,"highpass=f=120")
lus("oever",451630,110,170,3,-27,"highpass=f=90")
lus("stad",833843,150,210,4,-26,"highpass=f=40",3)
lus("krekels",805466,2,58,2,-32,"highpass=f=1500")
lus("vallen",585388,20,80,3,-30,"highpass=f=350")
lus("kabbel",637206,2.5,33,2,-27,"highpass=f=70")
lus("vaart",690162,10,60,3,-23,"highpass=f=150")
lus("zeil_ritsel",554439,40,95,3,-28,"highpass=f=100,lowpass=f=3500")
lus("zeil_klapper",330638,1,29,1.5,-25,"highpass=f=50")
lus("schoot",394222,1.6,9.2,.4,-22,"highpass=f=150")
lus("zwem",438845,10,40,1.5,-26,"highpass=f=80")
lus("tuig",463373,35,49,2,-24,"highpass=f=400,lowpass=f=5000")
roepen("merel",873773,[(7.2,9.4),(13.2,15.1),(19.9,21.7),(30.3,32.8),(37.0,39.8)],-14,"highpass=f=900")
roepen("koolmees",389404,[(10.3,12.6),(26.1,29.1),(70.2,73.7)],-16,"highpass=f=3000",.1)
roepen("tjiftjaf",816325,[(26.3,33.0),(39.3,48.2)],-17,"highpass=f=2500",.15)
roepen("karekiet",572502,[(2.0,6.3),(10.9,14.6),(19.0,22.1),(26.8,29.2)],-17,"highpass=f=1800",.25)
roepen("meerkoet",207472,[(1.55,1.85),(3.05,3.40),(3.85,4.15),(6.15,6.45)],-14,"highpass=f=700",.03)
roepen("eend",188375,[(5.0,6.2),(8.5,10.5),(14.3,18.2),(22.6,24.2)],-15,"highpass=f=600",.08)
roepen("kokmeeuw",848876,[(20.4,22.4),(42.6,44.4),(47.0,50.3),(57.9,58.8)],-15,"highpass=f=600",.08)
roepen("zilvermeeuw",73497,[(0,3.6)],-15,"highpass=f=400",.08)
roepen("ganzen",407490,[(5.5,14.5)],-15,"highpass=f=250",1.5)
roepen("bosuil",688869,[(2.3,9.0),(14.4,21.4)],-15,"highpass=f=350,lowpass=f=3000",.2)
roepen("halsbandparkiet",384525,[(13.1,13.7),(24.9,27.1),(34.4,38.1)],-16,"highpass=f=2200",.08)
roepen("plons",585744,[(0,3.5),(5.1,8.2),(9.6,12.9)],-12,"highpass=f=50",.02)
roepen("golfklap",451630,[(6.8,8.1),(14.3,15.7),(77.4,78.5),(103.9,105.0)],-14,"highpass=f=60",.12)
roepen("touw",145721,[(31.1,34.4),(36.0,40.0),(53.0,57.0)],-17,"highpass=f=250",.2)
roepen("gijp_doek",428337,[(.15,.80)],-12,"highpass=f=50",.02)
roepen("giek",800060,[(0,.80)],-14,"highpass=f=40",.01)
# --- sluis, watervogels en werk aan boord, sinds 2026-12-28 ---
lus("sluis_lek",829021,100,160,3,-28,"highpass=f=150")
lus("wrik",525030,4.8,71,2,-31,"highpass=f=100")
lus("hijs",585410,1,18,.4,-29,"highpass=f=150")
roepen("zwaan",846652,[(.12,.50)],-18,"highpass=f=250,lowpass=f=5000",.05)
roepen("gans",474952,[(5.6,6.4),(8.1,8.8),(14.2,15.9),(23.3,24.1)],-14,"highpass=f=300",.06)
roepen("reiger",825293,[(5.0,5.6),(5.9,6.6),(7.1,7.8)],-15,"highpass=f=500",.08)
roepen("stootwil",528425,[(4.0,4.4),(13.7,14.1),(15.1,15.6),(20.3,20.8)],-20,"highpass=f=200,lowpass=f=3500",.05)
roepen("hoos",508178,[(.3,2.2),(10.7,12.3)],-16,"highpass=f=150",.06)
roepen("anker",675781,[(8.6,12.2)],-14,"highpass=f=60",.3)
lus("anker_uit",675781,1.8,8.0,.5,-20,"highpass=f=60")
lus("anker_op",477129,1,17,.6,-22,"highpass=f=60")
# --- motoren en bruggen ---
lus("viertakt_laag",637203,98,121,.25,-18,"highpass=f=50")
lus("viertakt_hoog",637203,398,428,.25,-16,"highpass=f=50")
roepen("start_buitenboord",637202,[(130.9,133.3)],-15,"highpass=f=50",.03,uit=.9)
roepen("uit_buitenboord",637202,[(89.8,92.2)],-16,"highpass=f=50",.2,uit=.5)
roepen("start_diesel",398416,[(.2,2.8)],-14,"highpass=f=35",.03,uit=1.0)
roepen("uit_diesel",398416,[(10.6,12.3)],-16,"highpass=f=35",.3,uit=.3)
roepen("start_schip",435656,[(1.6,6.2)],-14,"highpass=f=35",.05,uit=1.4)
roepen("uit_schip",500193,[(15.2,17.3)],-16,"highpass=f=35,lowpass=f=3000",.3,uit=.4)
lus("brug",413333,10,80,4,-26,"highpass=f=60")
# --- het strand en de kinderboerderij aan de plas ---
lus("kinderen",792476,64,136,4,-24,"highpass=f=200")
roepen("geit",581240,[(.35,1.2),(2.05,3.0)],-15,"highpass=f=200",.05)
roepen("schaap",692900,[(0,3.7)],-15,"highpass=f=150",.1,uit=.5)
roepen("haan",627335,[(2.1,3.9),(32.0,33.9),(46.8,48.7)],-15,"highpass=f=300",.08)
# de luidklokken van de Sint-Lambertuskerk in Kralingen zijn Fis' (370 Hz) en Cis'' (554 Hz); deze twee zijn 402 en 594 Hz, dus iets trager
roepen("kerkklok",390120,[(4,50)],-17,"asetrate=44100*.925,aresample=44100,highpass=f=150,lowpass=f=1900",3.0,uit=9.0)
# --- de N302 bij Harderhaven ---
lus("weg",632746,56,146,4,-26,"highpass=f=50,lowpass=f=5000")
lus("frituur",455653,8,30,1.0,-22,"highpass=f=120")
roepen("bami_klets",559768,[(6.68,7.0),(22.88,23.25),(42.1,42.5)],-14,"highpass=f=80",.02,uit=.12)
