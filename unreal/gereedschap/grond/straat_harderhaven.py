"""Maakt Bron/harderhaven/straat.json: lantaarns, banken, bakken, borden en fietsenrekken in Harderhaven die je vanaf het water ziet, net als straat.py.

    PLEK=harderhaven VER_CACHE=<map> python3 unreal/gereedschap/grond/straat_harderhaven.py      (eerst harderhaven_ver.py; haalt de eerste keer zelf BGT en OSM op)
Plekken: BGT (CC0) en OpenStreetMap (ODbL). Rij: [x, y, z, draai], net als in straat.json.
"""
import glob as bestanden
import json, os, sys, urllib.parse
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import pyproj
import tifffile
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import glb
import plek
import soortkaart as K
import straat as S
from ophalen import haal

CACHE = os.environ['VER_CACHE']
RD = 'http://www.opengis.net/def/crs/EPSG/0/28992'
BGT = {'lantaarn': ('paal', 'lichtmast'), 'wijzer': ('bord', 'wegwijzer'), 'bak': ('bak', 'afvalbak')}
OSM = {'bank': ('amenity', 'bench'), 'stoplicht': ('highway', 'traffic_signals'), 'fietsen': ('amenity', 'bicycle_parking'), 'bak': ('amenity', 'waste_basket')}
VER = {'lantaarn': 250.0, 'bank': 120.0, 'bak': 100.0, 'wijzer': 120.0, 'stoplicht': 300.0, 'fietsen': 100.0}      # m van het water
STEIGER = 1.5
ZEILSCHOOL = (-475.0, -325.0, -475.0, -365.0)      # x van, x tot, z van, z tot: bakken en banken daar horen bij harderhaven/zeilschool.json
PAD = [K.NR[q] for q in ('asfalt', 'klinkers', 'stoep', 'fietspad', 'pad', 'plein', 'parkeren', 'erf')]
TEGEL, STAP = 1000, 2      # m, zoals in harderhaven_ver.py


def bgt(naam):
    """[(soort, x, z)] van de hele kaart."""
    uit, n = [], 0
    url = 'https://api.pdok.nl/lv/bgt/ogc/v1/collections/%s/items?' % naam + urllib.parse.urlencode(
        {'f': 'json', 'limit': 1000, 'crs': RD, 'bbox-crs': RD, 'bbox': '%d,%d,%d,%d' % plek.rd_vak(plek.GROND)})
    while url:
        with open(haal(url, os.path.join(CACHE, 'bgt', '%s_%d.json' % (naam, n))), encoding='utf8') as f:
            q = json.load(f)
        for p in q.get('features', []):
            e, c = p['properties'], p['geometry']['coordinates']
            if not (e.get('eind_registratie') or e.get('object_eind_tijd')):
                while isinstance(c[0], list):
                    c = c[0]
                uit.append((e.get('plus_type'), *plek.naar_spel(*c[:2])))
        url, n = next((l['href'] for l in q.get('links', []) if l['rel'] == 'next'), None), n + 1
    return uit


def osm():
    om = pyproj.Transformer.from_crs(28992, 4326, always_xy=True)
    x0, y0, _, _ = plek.rd_vak(plek.GROND)
    h = plek.GROND
    plek.CACHE = CACHE
    return S.osm(['%.5f,%.5f,%.5f,%.5f' % (*om.transform(x0 + i * h, y0 + j * h), *om.transform(x0 + (i + 1) * h, y0 + (j + 1) * h)) for i in (0, 1) for j in (0, 1)], 'harderhaven_%d.xml')


def hoogtekaart():
    """Bovenkant van alles (m boven het water), 1 punt per 2 m."""
    n = int(2 * plek.GROND / STAP)
    uit = np.full((n, n), -9.0, 'f4')
    for pad in bestanden.glob(os.path.join(CACHE, 'dsm', '*.tif')):
        x, z = map(int, os.path.basename(pad)[:-4].split('_'))
        i, j = int((x + plek.GROND) // STAP), int((z + plek.GROND) // STAP)
        a = np.nan_to_num(tifffile.imread(pad), nan=-9.0)
        a = np.where(np.abs(a) > 500, -9.0, a) - plek.PEIL_NAP
        i0, j0, i1, j1 = max(i, 0), max(j, 0), min(i + a.shape[1], n), min(j + a.shape[0], n)
        if i0 < i1 and j0 < j1:
            uit[j0:j1, i0:i1] = a[j0 - j:j1 - j, i0 - i:i1 - i]
    if (uit > -9).mean() < 0.3:
        sys.exit('te weinig hoogtetegels in ' + CACHE)
    return uit


def main():
    g = K.harderhaven()
    kaart, punten = osm(), {n: bgt(n) for n in ('paal', 'bord', 'bak')}
    dsm = hoogtekaart()
    z, x = np.nonzero(nd.distance_transform_edt(g.water <= 0) > 5)
    k = (z % 10 == 0) & (x % 10 == 0)
    water = np.column_stack([x[k] + g.x0 + 0.5, z[k] + g.z0 + 0.5])
    z, x = np.nonzero(np.isin(g.soort[::2, ::2], PAD))
    pad = np.column_stack([x + g.x0 + 0.5, z + g.z0 + 0.5])
    pad_boom = cKDTree(pad)
    steiger = cKDTree(np.concatenate([v[:, [0, 2]] for n in ('haven', 'steigers') for _, v, _ in glb.lees(os.path.join(K.BRON, 'harderhaven', n + '.glb'))]))
    uit = {'bron': 'BGT (CC0), (c) OpenStreetMap-bijdragers (ODbL)'}
    for soort, ver in VER.items():
        p = [q[1:] for q in punten.get(BGT.get(soort, ('',))[0], []) if q[0] == BGT[soort][1]]
        p += [q[1:] for q in kaart if soort in OSM and q[0].get(OSM[soort][0]) == OSM[soort][1]]
        p = np.array(p, float).reshape(-1, 2)
        n0 = len(p)
        p = p[(np.abs(p) < plek.GROND - 5).all(1)]
        p = p[np.unique((p / 1.5).round(), axis=0, return_index=True)[1]]
        d = g.op(g.water, p[:, 0], p[:, 1], 1)
        p = p[(d > 0.8) & (d < ver) & (g.op(g.soort, p[:, 0], p[:, 1], 2) != K.NR['zand']) & (steiger.query(p)[0] > STEIGER)]
        if soort in ('bak', 'bank'):
            x0, x1, z0, z1 = ZEILSCHOOL
            p = p[~((p[:, 0] > x0) & (p[:, 0] < x1) & (p[:, 1] > z0) & (p[:, 1] < z1))]
        y = g.land(p[:, 0], p[:, 1])
        ziet = S.zichtbaar(p, y, S.SOORTEN[soort][0], water, dsm, (g.x0, g.z0), 1 / STAP) & (y > 0.1)
        p, y = p[ziet], y[ziet]
        r = np.array([pad[i].mean(0) if len(i) else q + [1, 0] for q, i in zip(p, pad_boom.query_ball_point(p, 4.0))]).reshape(-1, 2) - p
        uit[soort] = [[round(float(q), 2) for q in rij] for rij in np.column_stack([p[:, 0], y, p[:, 1], np.degrees(np.arctan2(-r[:, 1], r[:, 0]))])]
        print(soort, n0, 'op de kaart,', len(p), 'te zien vanaf het water')
    with open(os.path.join(K.BRON, 'harderhaven', 'straat.json'), 'w') as f:
        json.dump(uit, f, separators=(',', ':'))


if __name__ == '__main__':
    main()
