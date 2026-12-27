"""Haalt de open gegevens op voor het achterland van de vaarroute (achterland.py), tot 1 km van het water: hoogte (AHN, 1 m) en huizen (BGT).

    ACHTERLAND_CACHE=<map> python3 unreal/gereedschap/grond/achterland_ophalen.py      (ongeveer 2 minuten, 200 MB)
"""
import concurrent.futures as cf
import json, os, sys, urllib.parse
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
from scipy import ndimage as nd

import soortkaart
from ophalen import haal

CACHE = os.environ.get('ACHTERLAND_CACHE', os.path.join(HIER, 'cache_achterland'))      # niet in git
RD = 'http://www.opengis.net/def/crs/EPSG/0/28992'
OX, OY = 95044, 438938                      # de oorsprong van het spel in RD, zie tools/omgeving/plek.py
X0, Z0, N, T = -8544, -4062, 18, 500        # m: noordwesthoek, N x N tegels van T m
TOT = 1000.0                                # m van het water


def bij_water(g, tot):
    """Kaart van N*T/10 vakjes van 10 m: ligt dit binnen tot m van het water van de route?"""
    n = N * T // 10
    w = np.zeros((n, n), bool)
    z, x = np.nonzero(g.water[::10, ::10] <= 0)
    w[((z * 10 + g.z0 - Z0) // 10).astype(int), ((x * 10 + g.x0 - X0) // 10).astype(int)] = True
    return nd.distance_transform_edt(~w) * 10 < tot


def tegels(g):
    vol = bij_water(g, TOT).reshape(N, T // 10, N, T // 10).any((1, 3))
    return [(X0 + int(i) * T, Z0 + int(j) * T) for j, i in zip(*np.nonzero(vol))]


def hoogte(w):
    soort, x, z = w
    a, d = OX + x, OY - z
    haal('https://service.pdok.nl/rws/ahn/wcs/v1_0?service=WCS&version=2.0.1&request=GetCoverage&coverageId=%s_05m&format=image/tiff'
         '&subset=x(%d,%d)&subset=y(%d,%d)&scalefactor=0.5' % (soort, a, a + T, d - T, d), os.path.join(CACHE, soort, '%d_%d.tif' % (x, z)))


def panden(t):
    x, z = t
    a, d, uit, n = OX + x, OY - z, [], 0
    url = 'https://api.pdok.nl/lv/bgt/ogc/v1/collections/pand/items?' + urllib.parse.urlencode(
        {'f': 'json', 'limit': 1000, 'crs': RD, 'bbox-crs': RD, 'bbox': '%d,%d,%d,%d' % (a, d - T, a + T, d)})
    while url:
        with open(haal(url, os.path.join(CACHE, 'bgt', 'deel', '%d_%d_%d.json' % (x, z, n))), encoding='utf8') as f:
            q = json.load(f)
        uit += [p for p in q.get('features', []) if not (p['properties'].get('eind_registratie') or p['properties'].get('object_eind_tijd'))]
        url, n = next((l['href'] for l in q.get('links', []) if l['rel'] == 'next'), None), n + 1
    return uit


def main():
    t = tegels(soortkaart.route())
    with cf.ThreadPoolExecutor(6) as ex:
        list(ex.map(hoogte, [(s, *p) for p in t for s in ('dsm', 'dtm')]))
        alles = {f['id']: f for lijst in ex.map(panden, t) for f in lijst}
    with open(os.path.join(CACHE, 'bgt', 'pand.json'), 'w') as f:
        json.dump(list(alles.values()), f)
    print(len(t), 'tegels,', len(alles), 'panden')


if __name__ == '__main__':
    main()
