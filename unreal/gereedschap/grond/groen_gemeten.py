"""Groen langs de vaarroute dat wel op de hoogtemeting (AHN) staat maar niet op de gemeentekaart: wilgen en struiken op bedrijfsterreinen, in bermen en op
grasoevers. Vult Bron/struiken_route.json aan waar in het spel nog niets staat.

    ACHTERLAND_CACHE=<map van achterland_ophalen.py> python3 unreal/gereedschap/grond/groen_gemeten.py
Draai dit na groen_buiten.py; nog een keer draaien voegt bijna niets toe.
"""
import json, os
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from shapely import contains_xy, prepare, union_all
from shapely.geometry import shape

import achterland as A
import luchtfoto
import soortkaart as K
from groen_buiten import bouwsels, gevels, lees, nabij, schrijf
from struiken import KROON

VAN, TOT = 0.8, 32.0        # m van het water; verder weg staan de bomen van achterland.py
LAAG, HOOG = 1.2, 7.0       # m, zo hoog is het groen; hogere bomen staan al in het level
RUW = 0.22                  # m: bladeren zijn grillig, het dak van een schuur, een container of een auto is vlak
SOORTEN = ('gras', 'bosgrond', 'planten', 'erf', 'plein', 'pad')      # niet op straat en stoep: daar is het een auto of de kroon van een boom ernaast


def groen():
    """Hoogte van alles wat op groen lijkt, 1 vakje per m."""
    grond = A.raster('dtm')
    hoog = A.raster('dsm') - nd.maximum_filter(np.nan_to_num(grond, nan=-99.0), 5)      # onder een struik mist de grond soms
    hoog = np.where((hoog > 0) & (hoog < 40), hoog, 0.0)
    ruw = nd.median_filter(np.abs(hoog - nd.uniform_filter(hoog, 3)), 3)
    los = nd.maximum_filter(nd.median_filter(hoog, 3), 7) < HOOG + 1.0      # niet de rand van een hoge boom
    return np.where(los & (ruw > RUW) & (nd.uniform_filter((hoog > LAAG).astype(np.float32), 3) > 0.6), nd.median_filter(hoog, 3), 0.0)


def panden():
    with open(os.path.join(A.CACHE, 'bgt', 'pand.json')) as f:
        v = [shape(q['geometry']) for q in json.load(f)]
    p = union_all([q.buffer(3.5) for q in v if q.is_valid])
    prepare(p)
    return p


def kandidaten(g, hoog, r):
    z, x = np.nonzero((g.water > VAN) & (g.water < TOT))
    x, z = x + g.x0 + r.uniform(0, 1, len(x)), z + g.z0 + r.uniform(0, 1, len(z))
    h = hoog[A.cel(np.column_stack([x, z]))]
    goed = (h > LAAG) & (h < HOOG) & np.isin(g.op(g.soort, x, z, 2), [K.NR[n] for n in SOORTEN])
    vloer = nd.binary_dilation(g.soort == K.NR['vloer'], iterations=5)      # daken die niet op de kaart met panden staan
    goed &= ~g.op(vloer, x, z, 2)
    boot = nd.uniform_filter(luchtfoto.kaarten(g)[1], 7) > 0.10      # witte jachten op de kant en daken
    goed &= ~g.op(boot, x, z, 1)
    return x[goed], z[goed], h[goed]


def plant(r, g, al, x, z, h):
    """Struiken en volle wilgen op de plekken x, z met hoogte h, waar van al nog niets staat. Rijen zoals in struiken.py."""
    staat, plek, rijen = cKDTree(np.array([(t[1], t[3]) for t in al])), {}, []
    vrij = staat.query(np.column_stack([x, z]))[0]
    y, nat = g.land(x, z), g.op(g.water, x, z, 1)
    for i in np.argsort(-h + r.uniform(0, 1.5, len(h))):      # het hoogste eerst, de rest eromheen
        ruim = np.clip(0.6 * h[i], 1.7, 4.0)
        if vrij[i] < ruim:
            continue
        a, b = int(x[i] // 4), int(z[i] // 4)
        if any(np.hypot(x[i] - p, z[i] - q) < min(ruim, w) for c in (-1, 0, 1) for d in (-1, 0, 1) for p, q, w in plek.get((a + c, b + d), ())):
            continue
        plek.setdefault((a, b), []).append((x[i], z[i], ruim))
        if h[i] > 3.0:      # een volle wilg of els met takken tot de grond
            nr, maat, straal, diep = KROON[r.integers(len(KROON))]
            f = h[i] * r.uniform(0.9, 1.05) / (maat * (1 - diep))
            breed = max(min(f * r.uniform(1.0, 1.25), (nat[i] + 1.6) / straal * 1.15), f * 0.55)
        else:
            nr, maat, diep = (6, 4.2, 0.02) if r.random() < 0.6 else (7, 5.1, 0.02)
            f = h[i] * r.uniform(0.9, 1.1) / maat
            breed = min(f * r.uniform(1.0, 1.4), 1.3)
        rijen.append([nr] + [round(float(q), 2) for q in (x[i], y[i] - maat * f * diep, z[i], f, breed, r.uniform(0, 360))])
    return rijen


def main():
    r, g = np.random.default_rng(41), K.route()
    al = lees('struiken_route.json')
    x, z, h = kandidaten(g, groen(), r)
    s = lees('scene.json')
    bomen = np.array([(t[1], t[3]) for t in s['route_bomen'] + s['bomen'] + lees('bos.json') + lees('bos_route.json')])
    vast = np.concatenate([bouwsels(('route_sluis',), 4.0), gevels('route_*.glb')])
    af = cKDTree(bomen).query(np.column_stack([x, z]))[0]      # onder de kroon van een boom die er al staat groeit in het echt meestal gras
    goed = (af > np.maximum(4.5, 0.8 * h)) & ~nabij(vast, x, z, 2.5) & ~contains_xy(panden(), x, z)
    x, z, h = x[goed], z[goed], h[goed]
    rijen = plant(r, g, al, x, z, h)
    schrijf('struiken_route.json', al + rijen)
    print(len(al), 'stonden er al,', len(rijen), 'erbij uit de hoogtemeting, waarvan', int(sum(q[0] not in (6, 7) for q in rijen)), 'wilgen en elzen')


if __name__ == '__main__':
    main()
