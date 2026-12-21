"""Zoekt het vertrekpunt (poi "vertrek" in data/plas.json = LakeData.start_point x/z) zo dicht mogelijk bij de kade
van Maasgroep 18 waar ALLE parkoersen in data/courses/ op open water liggen: niet op het land, niet op het terrein
van de Maasgroep en niet tussen de echte jachthavensteigers (OpenStreetMap). Draai dit na een nieuw parkoers of
een nieuwe kaart en zet de uitkomst in maak_plas.py (VERTREK).

    python tools/kaart/zoek_vertrekpunt.py
"""
import base64, glob, json, math, os, sys
import numpy as np
from scipy import ndimage
from shapely import prepared
from shapely.geometry import Point
from shapely.ops import unary_union

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import osm

ROOT = os.path.abspath(os.path.join(osm.HIER, '..', '..'))
d = json.load(open(os.path.join(ROOT, 'data', 'plas.json')))
n = d['n']; cel = d['size'] / n
sdf = np.frombuffer(base64.b64decode(d['sdf']), np.float32).reshape(n, n)
pp = prepared.prep(unary_union([osm.lijn(e).buffer(8) for e in osm.lees_osm('osm_water.json.gz')
                                if e.get('tags', {}).get('man_made') == 'pier' and e['type'] == 'way' and len(e.get('geometry', [])) > 1]))


def S(pts):
    pts = np.asarray(pts, float)
    return ndimage.map_coordinates(sdf, [(pts[:, 1] + 1200) / cel - 0.5, (pts[:, 0] + 1200) / cel - 0.5], order=1, mode='nearest')


def rp(g):
    if 'brg' in g:
        b = math.radians(float(g['brg']))
        return np.array([math.sin(b), -math.cos(b)]) * float(g.get('dist', 0))
    return np.array([float(g.get('x', 0)), float(g.get('z', 0))])


courses = []
for f in sorted(glob.glob(os.path.join(ROOT, 'data', 'courses', '*.json'))):
    c = json.load(open(f, encoding='utf8'))
    pts = [(rp(c.get('start', {})), 8)]
    for g in c['gates']:
        pts.append((rp(g), {'dock': 18, 'mob': 8, 'mark': 10}.get(g.get('type'), float(g.get('width', 18)) / 2 + 4)))
    for j in c.get('jetties', []):
        pts.append((rp(j), float(j.get('length', 30)) / 2 + 5))
    courses.append(pts)

kx, kz = d['poi']['kade']
o = np.array([kx, kz])
g = np.array([S([[kx + 1, kz]])[0] - S([[kx - 1, kz]])[0], S([[kx, kz + 1]])[0] - S([[kx, kz - 1]])[0]])
u = -g / np.linalg.norm(g); v = np.array([-u[1], u[0]])


def vrij(P):
    a = (P - o) @ v; dd = (P - o) @ u
    return not ((a > -45) & (a < 55) & (dd < 70)).any() and not any(pp.intersects(Point(*p)) for p in P)


best = None
for x in np.arange(kx, kx + 700, 5):
    for z in np.arange(kz - 400, kz + 400, 5):
        a = np.array([x, z])
        if S([a])[0] > -30 or not vrij([a]):
            continue
        ok = True
        for pts in courses:
            P = np.array([a + p for p, _ in pts]); R = np.array([r for _, r in pts])
            if (S(P) > -R).any() or not vrij(P):
                ok = False; break
            for i in range(len(P) - 1):
                q = P[i] + (P[i + 1] - P[i]) * np.linspace(0, 1, 16)[:, None]
                if (S(q) > -5).any() or not vrij(q):
                    ok = False; break
            if not ok:
                break
        if ok:
            dd = math.hypot(x - kx, z - kz)
            if best is None or dd < best[0]:
                best = (dd, round(float(x), 1), round(float(z), 1))
print('vertrekpunt', best[1:], '(%.0f m van de kade)' % best[0] if best else 'geen gevonden')
