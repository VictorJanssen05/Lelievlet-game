"""Maakt Bron/route_hekken.glb: hekken, muurtjes en geluidsschermen langs de vaarroute, tot 60 m van het water. Op de plas zitten ze al in stad_*.glb.

    ACHTERLAND_CACHE=<map> python3 unreal/gereedschap/grond/hekken.py      (na route_grond.py; haalt de lijnen zelf op)
Plek: gemeentekaart (BGT, CC0, laag scheiding). Hoogte van een geluidsscherm of muur: hoogtemeting (AHN). De kleur staat niet op de kaart en is een aanname.
Vlak bij het water krijgt een hek spijlen, verderop alleen palen en buizen. Niet op bruggen (bruggen.py), bij de sluizen en tegen huizen.
"""
import concurrent.futures as cf
import json, os, urllib.parse
import numpy as np
import shapely
from scipy import ndimage as nd
from shapely.geometry import Polygon, shape

import achterland as A
import glb
import soortkaart as K
from achterland_ophalen import CACHE, OX, OY, RD
from bruggen import HEK, SPIJL, Bak
from ophalen import haal
from waterkant import bij_sluis

T, VER, DICHTBIJ = 250, 60.0, 9.0       # m: tegel, hoe ver van het water, en tot waar een hek spijlen heeft
VAK, OM = 2.5, 0.16                     # m tussen de palen en tussen de spijlen
STEEN, BETON, SCHERM, PAAL = (8, 5, 5), (10, 10, 9), (7, 9, 8), (5, 5, 5)      # kleuren op het palet, 0 tot 15
LAGEN = ('scheiding_lijn', 'scheiding_vlak')


def tegel(w):
    laag, x, z = w
    a, d, uit, n = OX + x, OY - z, [], 0
    url = 'https://api.pdok.nl/lv/bgt/ogc/v1/collections/%s/items?' % laag + urllib.parse.urlencode(
        {'f': 'json', 'limit': 1000, 'crs': RD, 'bbox-crs': RD, 'bbox': '%d,%d,%d,%d' % (a, d - T, a + T, d)})
    while url:
        with open(haal(url, os.path.join(CACHE, 'bgt', 'deel_hek', '%s_%d_%d_%d.json' % (laag, x, z, n))), encoding='utf8') as f:
            q = json.load(f)
        uit += [p for p in q.get('features', []) if not p['properties'].get('eind_registratie')]
        url, n = next((l['href'] for l in q.get('links', []) if l['rel'] == 'next'), None), n + 1
    return laag, uit


def scheidingen(g):
    """Alles wat land van land of water scheidt bij de vaarroute: [(laag, soort, vorm in m van het spel)]."""
    z, x = np.nonzero(np.abs(g.water[::5, ::5]) < 40)
    t = {(int((a * 5 + g.x0) // T) * T, int((b * 5 + g.z0) // T) * T) for a, b in zip(x, z)}
    with cf.ThreadPoolExecutor(6) as ex:
        alles = {f['id']: (laag, f) for laag, lijst in ex.map(tegel, [(n, *q) for n in LAGEN for q in sorted(t)]) for f in lijst}
    naar = lambda p: np.column_stack([p[:, 0] - OX, OY - p[:, 1]])
    return [(laag, f['properties'].get('type') or f['properties'].get('plus_type'), shapely.transform(shape(f['geometry']), naar)) for laag, f in alles.values()]


def kademuren(g):
    """Waar de gemeente echt een stenen kademuur heeft staan (groene_oever.py)."""
    return shapely.union_all([shapely.make_valid(q) for _, soort, q in scheidingen(g) if soort == 'kademuur'])


def stukken(lijn, maat):
    c = np.array(lijn.simplify(0.1).coords)[:, :2]
    for a, b in zip(c, c[1:]):
        n = max(1, round(np.hypot(*(b - a)) / maat))
        for i in range(n):
            yield a + (b - a) * i / n, a + (b - a) * (i + 1) / n


def hek(b, p, q, y, spijlen):
    for hoog in (0.12, 1.12):
        b.balk(p, q, 0.04, *[w for e in y for w in (e + hoog - 0.02, e + hoog + 0.02)], HEK, False)
    if not spijlen:
        b.balk(p, q, 0.03, *[w for e in y for w in (e + 0.6, e + 0.63)], HEK, False)
    r = (q - p) / max(np.hypot(*(q - p)), 0.01)
    n = max(1, round(np.hypot(*(q - p)) / OM))
    for i in range(n if spijlen else 1):
        m, dik, e = p + (q - p) * i / n, SPIJL if i else 0.06, y[0] + (y[1] - y[0]) * i / n
        b.balk(m - r * dik / 2, m + r * dik / 2, dik, *[e + (0.12 if i else -0.2), e + (1.12 if i else 1.18)] * 2, HEK, False)


def scherm(b, p, q, y, hoog):
    """Betonnen voet, panelen en een stalen paal om de 4 m."""
    b.balk(p, q, 0.22, y[0] - 0.4, y[0] + 0.6, y[1] - 0.4, y[1] + 0.6, BETON)
    b.balk(p, q, 0.10, y[0] + 0.6, y[0] + hoog, y[1] + 0.6, y[1] + hoog, SCHERM)
    r = (q - p) / max(np.hypot(*(q - p)), 0.01) * 0.1
    b.balk(p - r, p + r, 0.26, *[y[0] - 0.4, y[0] + hoog + 0.08] * 2, PAAL)


def main():
    g = K.route()
    grond = nd.minimum_filter(np.nan_to_num(A.raster('dtm'), nan=99.0), 3)
    top = nd.maximum_filter(np.nan_to_num(A.raster('dsm'), nan=-9.0), 3)
    with open(os.path.join(K.DATA, 'route', 'route.json')) as f:
        dicht = [shapely.make_valid(Polygon(q['vlak'])).buffer(1.0) for q in json.load(f)['bruggen']]
    with open(os.path.join(CACHE, 'bgt', 'pand.json')) as f:
        huizen = [shapely.transform(shape(q['geometry']), lambda p: np.column_stack([p[:, 0] - OX, OY - p[:, 1]])) for q in json.load(f)]
    dicht = shapely.union_all(dicht + [shapely.make_valid(q).buffer(0.3) for q in huizen])
    shapely.prepare(dicht)
    b, tel = Bak(), {}
    for laag, soort, vorm in scheidingen(g):
        if soort not in ('hek', 'muur', 'geluidsscherm') or laag != 'scheiding_lijn':
            continue
        for lijn in getattr(vorm, 'geoms', [vorm]):
            delen = list(stukken(lijn, 4.0 if soort == 'geluidsscherm' else VAK))
            m = np.array([(p + q) / 2 for p, q in delen])
            w = g.op(g.water, *m.T, 1)
            goed = (w > 0.4) & (w < VER) & (g.op(g.soort, *m.T, 2) != K.NIETS) & ~shapely.contains_xy(dicht, *m.T) & ~bij_sluis(m)
            c = A.cel(m)
            gemeten = np.clip(np.nan_to_num(np.median((top[c] - grond[c])[goed]) if goed.any() else 0.0), 0, 30)
            for (p, q), ja, af in zip(delen, goed, w):
                if not ja:
                    continue
                y = [float(w) for w in g.land(*np.array([p, q]).T)]
                if soort == 'hek':
                    hek(b, p, q, y, af < DICHTBIJ)
                elif soort == 'muur':
                    hoog = gemeten if 0.5 < gemeten < 2.4 else 1.2      # hoger is het huis ernaast gemeten
                    b.balk(p, q, 0.22, y[0] - 0.3, y[0] + hoog, y[1] - 0.3, y[1] + hoog, STEEN)
                else:
                    scherm(b, p, q, y, float(np.clip(gemeten, 2.0, 6.0)))
                tel[soort] = tel.get(soort, 0) + np.hypot(*(q - p))
    n = glb.schrijf(os.path.join(K.BRON, 'route_hekken.glb'), 'route_hekken', [('palet', np.array(b.V), np.array(b.N), np.array(b.U), np.array(b.F))])
    print({k: round(v) for k, v in tel.items()}, 'm,', len(b.F), 'driehoeken, %.1f MB' % (n / 1e6))


if __name__ == '__main__':
    main()
