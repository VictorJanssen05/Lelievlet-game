"""Maakt Bron/struiken.json: dichte struiken langs de waterkant, op de plekken en zo hoog als ze echt zijn.

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/struiken.py
Waar: bosplantsoen en heesters op de gemeentekaart, hooguit VER meter van het water. Hoogte: AHN, bovenkant van het groen min de grond.
Geen struiken bij steigers, op paden en op het strand. Rij: [soort, x, y, z, hoogte, breedte, draai], net als "bomen" in scene.json.
"""
import json, os, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import shapely
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import glb
import plek
import raster as R
from hoogte import Hoogte
from masker import _bos

BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
VOOR = 2.6                     # m: de voorste rij, brede struiken die over de beschoeiing hangen
VER = 14.0                     # m van het water; verder naar achteren staan de bomen van scene.json al dicht genoeg
STEIGER = 3.0                  # m vrij rond steigers en boten
# soort: (nummer in scene.json, hoogte van het model in m, vanaf welke echte hoogte, tot welke, hoe vaak)
SOORTEN = ((3, 15.7, 4.0, 9.0, 1.0), (5, 17.5, 3.0, 8.0, 1.6), (6, 4.2, 0.8, 4.5, 1.0), (7, 5.1, 0.8, 5.0, 0.6))


def plekken(toeval):
    """Een los rooster: vlak aan het water om de 1,2 m, daarachter om de 1,9 m en naar achteren om de 3 m."""
    uit = []
    for maat in (1.2, 1.9, 3.0):
        g = np.arange(-1190, 1190, maat)
        x, z = np.meshgrid(g, g)
        uit.append(np.column_stack([x.ravel(), z.ravel()]) + toeval.uniform(-0.38, 0.38, (x.size, 2)) * maat)
    return uit


def main():
    toeval = np.random.default_rng(7)
    H = Hoogte(shapely.box(-9999, -9999, -9998, -9998))
    lagen = ('begroeidterreindeel', 'onbegroeidterreindeel', 'ondersteunendwegdeel')
    bos = shapely.union_all([shapely.make_valid(g) for q in lagen for g, p in R.lees_bgt(q, 0) if _bos(q, p)]).buffer(-0.25)
    shapely.prepare(bos)
    hoog = np.nan_to_num(R.ahn('dsm_05m', plek.GROND) - R.vul(R.ahn('dtm_05m', plek.GROND)), nan=0.0)
    hoog = nd.maximum_filter(nd.median_filter(hoog, 3), 3)
    steiger = np.concatenate([v for n in ('haven_0', 'haven_1', 'haven_2', 'steigers') for _, v, _ in glb.lees(os.path.join(BRON, n + '.glb'))])
    steiger = cKDTree(np.unique(steiger[(steiger[:, 1] > -0.5) & (steiger[:, 1] < 1.6)][:, [0, 2]].round(0), axis=0))
    with open(os.path.join(BRON, 'scene.json')) as f:
        al = cKDTree(np.array([(t[1], t[3]) for t in json.load(f)['bomen']]))
    rijen, bezet = [], np.zeros((0, 2))
    for p, (van, tot) in zip(plekken(toeval), ((0.35, VOOR), (VOOR, 6.0), (6.0, VER))):
        s = H.sdf(p)
        p = p[(s > van) & (s < tot)]
        p = p[shapely.contains_xy(bos, p[:, 0], p[:, 1])]
        q = ((p + plek.GROND) * 2).astype(int)
        h = hoog[q[:, 1], q[:, 0]]
        goed = (h > 0.8) & (steiger.query(p)[0] > STEIGER) & (al.query(p)[0] > 0.8)
        p, h = p[goed], h[goed]
        y = Hoogte.op(H.land, p)[0]
        for (x, z), h1, y1 in zip(p, h, y):
            kans = np.array([k if van <= h1 else 0.0 for nr, _, van, _, k in SOORTEN if tot > VOOR or nr > 5])
            soorten = SOORTEN if tot > VOOR else SOORTEN[2:]
            nr, maat, _, hoogst, _ = soorten[toeval.choice(len(soorten), p=kans / kans.sum())]
            f = min(h1, hoogst) * toeval.uniform(0.75, 1.05) / maat
            b = min(f * toeval.uniform(1.0, 1.35), 1.3) if tot > VOOR else toeval.uniform(0.75, 1.15) * min(1.0, 0.4 + 0.2 * h1)
            rijen.append([nr] + [round(float(q), 2) for q in (x, y1 - 0.1, z, f, b, toeval.uniform(0, 360))])
    with open(os.path.join(BRON, 'struiken.json'), 'w') as f:
        json.dump(rijen, f, separators=(',', ':'))
    n = np.bincount([r[0] for r in rijen], minlength=8)
    eiland = sum(abs(r[1] + 490) < 20 and abs(r[3] + 31) < 25 for r in rijen)
    print(len(rijen), 'struiken', n[[3, 5, 6, 7]], 'waarvan op het eiland', eiland)


if __name__ == '__main__':
    main()
