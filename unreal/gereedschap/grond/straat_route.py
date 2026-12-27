"""Maakt Bron/straat_route.json: dezelfde straatspullen als straat.py, maar dan langs de vaarroute, van de Kralingse Plas tot en met de Coolhaven.

    ACHTERLAND_CACHE=<map> python3 unreal/gereedschap/grond/straat_route.py      (eerst achterland_ophalen.py; haalt de eerste keer zelf BGT en OSM op)
Plekken: BGT (CC0) en OpenStreetMap (ODbL). Alleen wat je vanaf het water ziet. Rij: [x, y, z, draai], net als in straat.json.
"""
import concurrent.futures as cf
import glob, json, os, sys, urllib.parse
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', q) for q in ('omgeving', 'route')]
import numpy as np
import pyproj
import shapely
import tifffile
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import lijn
import plek
import soortkaart as K
import straat as S
from achterland_ophalen import CACHE, OX, OY, RD, T
from ophalen import haal
from waterkant import bij_sluis

BGT = {'lantaarn': ('paal', 'lichtmast'), 'wijzer': ('bord', 'wegwijzer'), 'bak': ('bak', 'afvalbak')}
OSM = {'bank': ('amenity', 'bench'), 'stoplicht': ('highway', 'traffic_signals'), 'fietsen': ('amenity', 'bicycle_parking'), 'bak': ('amenity', 'waste_basket')}
VER = {'lantaarn': 90.0, 'bank': 60.0, 'bak': 50.0, 'wijzer': 80.0, 'stoplicht': 120.0, 'fietsen': 50.0}      # m van het water: in de stad kijk je minder ver
VAART = 60.0      # m van het hart van de vaarroute
PAD = [K.NR[q] for q in ('asfalt', 'klinkers', 'stoep', 'fietspad', 'pad', 'plein', 'parkeren', 'erf')]


def tegels(g, tot):
    z, x = np.nonzero((g.water[::10, ::10] > 0) & (g.water[::10, ::10] < tot))
    return sorted({(int(a), int(b)) for a, b in np.unique(np.column_stack([(x * 10 + g.x0) // T, (z * 10 + g.z0) // T]).astype(int), axis=0) * T})


def bgt(w):
    naam, (x, z) = w
    a, d, uit, n = OX + x, OY - z, [], 0
    url = 'https://api.pdok.nl/lv/bgt/ogc/v1/collections/%s/items?' % naam + urllib.parse.urlencode(
        {'f': 'json', 'limit': 1000, 'crs': RD, 'bbox-crs': RD, 'bbox': '%d,%d,%d,%d' % (a, d - T, a + T, d)})
    while url:
        with open(haal(url, os.path.join(CACHE, 'bgt', naam, '%d_%d_%d.json' % (x, z, n))), encoding='utf8') as f:
            q = json.load(f)
        for p in q.get('features', []):
            e = p['properties']
            if not (e.get('eind_registratie') or e.get('object_eind_tijd')):
                c = p['geometry']['coordinates']
                while isinstance(c[0], list):
                    c = c[0]
                uit.append((naam, e.get('plus_type'), *plek.naar_spel(*c[:2])))
        url, n = next((l['href'] for l in q.get('links', []) if l['rel'] == 'next'), None), n + 1
    return uit


def osm(t):
    om = pyproj.Transformer.from_crs(28992, 4326, always_xy=True)
    vak = ['%.5f,%.5f,%.5f,%.5f' % (*om.transform(OX + x, OY - z - T), *om.transform(OX + x + T, OY - z)) for x, z in t]
    plek.CACHE = CACHE      # de kaarten van de route bij de andere gegevens van de route
    return S.osm(vak, 'route_%d.xml')


def hoogtekaart(g):
    """Bovenkant van alles (m boven de plas), 1 punt per m, over het hele gebied. De tegels liggen op het rooster van achterland_ophalen.py."""
    uit = np.full(g.water.shape, -9.0, 'f4')
    paden = glob.glob(os.path.join(CACHE, 'dsm', '*.tif'))
    if not paden:
        sys.exit('geen hoogtetegels in %s: eerst achterland_ophalen.py' % CACHE)
    for pad in paden:
        x, z = map(int, os.path.basename(pad)[:-4].split('_'))
        if x + T <= g.x0 or z + T <= g.z0 or x >= g.x0 + g.water.shape[1] or z >= g.z0 + g.water.shape[0]:
            continue
        a = np.nan_to_num(tifffile.imread(pad), nan=-9.0)
        a = np.where(np.abs(a) > 500, -9.0, a) - plek.PEIL_NAP
        r, k = int(z - g.z0), int(x - g.x0)
        r0, k0 = max(r, 0), max(k, 0)
        deel = uit[r0:r + T, k0:k + T]
        deel[:] = a[r0 - r:r0 - r + deel.shape[0], k0 - k:k0 - k + deel.shape[1]]
    return uit


def vaarwater(g):
    """Punten (x, z) op de vaarroute om de zes meter: vanaf hier kijk je naar de kant."""
    nat = nd.distance_transform_edt(g.water <= 0)
    z, x = np.nonzero(nat > 3)
    k = (z % 6 == 0) & (x % 6 == 0)
    water = np.column_stack([x[k] + g.x0 + 0.5, z[k] + g.z0 + 0.5])
    return water[shapely.distance(lijn.ROUTE_SPEL, shapely.points(water)) < VAART]      # niet vanuit singels waar je niet komt


def main():
    g = K.route()
    t = tegels(g, max(VER.values()))
    with cf.ThreadPoolExecutor(6) as ex:
        punten = [q for lijst in ex.map(bgt, [(n, w) for n in ('paal', 'bord', 'bak') for w in t]) for q in lijst]
    kaart = osm(t)
    dsm = hoogtekaart(g)
    water = vaarwater(g)
    z, x = np.nonzero(np.isin(g.soort[::2, ::2], PAD))      # 1 punt per m
    pad = np.column_stack([x + g.x0 + 0.5, z + g.z0 + 0.5])
    pad_boom = cKDTree(pad)
    uit = {'bron': 'BGT (CC0), (c) OpenStreetMap-bijdragers (ODbL)'}
    for soort, ver in VER.items():
        p = [q[2:] for q in punten if q[:2] == BGT.get(soort)]
        p += [q[1:] for q in kaart if soort in OSM and q[0].get(OSM[soort][0]) == OSM[soort][1]]
        p = np.array(p, float).reshape(-1, 2)
        n0 = len(p)
        p = p[(np.abs(p) >= plek.GROND - 5).any(1)]      # de plas zelf: straat.py
        p = p[np.unique((p / 1.5).round(), axis=0, return_index=True)[1]]
        d = g.op(g.water, p[:, 0], p[:, 1], 1)
        p = p[(d > 0.8) & (d < ver) & ~(bij_sluis(p) & (d < 8))]
        p = p[cKDTree(water).query(p)[0] < ver + 12]
        y, peil = g.land(p[:, 0], p[:, 1]), K.peil(p[:, 0])
        ziet = S.zichtbaar(p, y, S.SOORTEN[soort][0], water, dsm, (g.x0, g.z0), 1, peil) & (y > peil)
        p, y = p[ziet], y[ziet]
        # voorkant naar het midden van het pad dichtbij
        r = np.array([pad[i].mean(0) if len(i) else q + [1, 0] for q, i in zip(p, pad_boom.query_ball_point(p, 4.0))]).reshape(-1, 2) - p
        uit[soort] = [[round(float(q), 2) for q in rij] for rij in np.column_stack([p[:, 0], y, p[:, 1], np.degrees(np.arctan2(-r[:, 1], r[:, 0]))])]
        print(soort, n0, 'op de kaart,', len(p), 'te zien vanaf het water')
    with open(os.path.join(S.BRON, 'straat_route.json'), 'w') as f:
        json.dump(uit, f, separators=(',', ':'))


if __name__ == '__main__':
    main()
