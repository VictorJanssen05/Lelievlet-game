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
# wilgen en elzen die als struik tot in het water hangen: een boom die zo diep staat dat de kroon bij de grond begint.
# (nummer, hoogte van het model, straal van de kroon, welk deel onder de grond zit); alleen waar het echte groen hoger is dan LAAG
KROON = ((5, 17.5, 8.4, 0.42), (5, 17.5, 8.4, 0.46), (3, 15.7, 4.0, 0.34))
LAAG, OM_DE = 2.8, 3.4         # m; en zoveel m uit elkaar
OPEN = -0.25                   # onder deze waarde van vlekken() geen wilgen: ongeveer een derde van de oever
# Het eiland voor de Maasgroep was net gesnoeid toen de hoogtes werden gemeten. Hoogte dus van de foto van Victor: overal struik, met een bult in het midden.
EILAND = (-506.0, -472.0, -52.0, -11.0)      # x van, x tot, z van, z tot
# De landtong met gras links daarvan: gras tot aan de beschoeiing, met af en toe een klein bosje op de rand
TONG = (-486.0, -452.0, -61.0, -43.0)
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


def eiland(p):
    """Hoe hoog de struiken op het eiland zijn in m, en 0 daarbuiten."""
    x0, x1, z0, z1 = EILAND
    op = (p[:, 0] > x0) & (p[:, 0] < x1) & (p[:, 1] > z0) & (p[:, 1] < z1) & ~((p[:, 0] > -479.0) & (p[:, 1] < -45.0))
    return op * (5.0 + 6.0 * np.exp(-((p[:, 1] + 35.0) / 5.0) ** 2))


def lage_rand(toeval, H, vrij):
    """Lage wilgentakken die rond het eiland tot in het water hangen, en de kleine bosjes op de rand van de landtong."""
    x, z = np.meshgrid(np.arange(-512, -448, 0.5), np.arange(-66, -6, 0.5))
    p = np.column_stack([x.ravel(), z.ravel()]) + toeval.uniform(-0.25, 0.25, (x.size, 2))
    s = H.sdf(p)
    x0, x1, z0, z1 = TONG
    tong = (p[:, 0] > x0) & (p[:, 0] < x1) & (p[:, 1] > z0) & (p[:, 1] < z1) & (eiland(p) == 0)
    rijen, bezet = [], []
    for i in toeval.permutation(np.flatnonzero((s > 0.25) & (s < 1.5) & ((eiland(p) > 0) | tong) & vrij(p))):
        ruim = 4.6 if tong[i] else toeval.uniform(1.1, 2.6)
        if bezet and np.hypot(*(np.array(bezet) - p[i]).T).min() < ruim:
            continue
        bezet.append(p[i])
        for k in range(3 if tong[i] else 1):      # een bosje is een paar struikjes bij elkaar
            q = p[i] + (toeval.uniform(-0.9, 0.9, 2) if k else 0)
            if H.sdf(q[None])[0] < 0.2:
                continue
            h = toeval.uniform(0.9, 1.9) if tong[i] else toeval.uniform(1.4, 2.8)
            f = h / (17.5 * 0.54)
            rijen.append([5] + [round(float(w), 2) for w in (q[0], 0.1 - 17.5 * f * 0.46, q[1], f, f * toeval.uniform(0.85, 1.15), toeval.uniform(0, 360))])
    return rijen


def kronen(toeval, p, s, h, y, nauw):
    """De dichte rij wilgen en elzen aan het water: [soort, x, y, z, hoogte, breedte, draai]. Per kandidaat: plek p, afstand tot het water s, hoogte van het groen h,
    hoogte van de grond y, en nauw (waar ze dichter op elkaar en hoger mogen, zoals op het eiland)."""
    rijen, plek_ = [], {}
    for i in toeval.permutation(len(p)):
        a = tuple((p[i] // OM_DE).astype(int))
        buren = [q for dx in (-1, 0, 1) for dz in (-1, 0, 1) for q in plek_.get((a[0] + dx, a[1] + dz), ())]
        if any(np.hypot(*(p[i] - q)) < (2.6 if nauw[i] else OM_DE) for q in buren):
            continue
        plek_.setdefault(a, []).append(p[i])
        nr, maat, straal, diep = KROON[toeval.integers(len(KROON))]
        f = min(h[i], 11.0 if nauw[i] else 8.5) * toeval.uniform(0.8, 1.05) / (maat * (1 - diep))
        breed = min(f * toeval.uniform(1.0, 1.25), (s[i] + 1.6) / straal * 1.15)      # niet verder dan ongeveer 1,5 m over het water
        rijen.append([nr] + [round(float(q), 2) for q in (p[i][0], y[i] - maat * f * diep, p[i][1], f, max(breed, f * 0.55), toeval.uniform(0, 360))])
    return rijen


def vlekken(p):
    """Groepjes van ongeveer 8 tot 20 m langs de oever, -1 tot 1: daarmee wordt de rij wilgen geen muur."""
    x, z = p[:, 0], p[:, 1]
    return 0.5 * np.sin(x * 0.23 + 1.7 * np.sin(z * 0.11)) + 0.5 * np.sin(z * 0.29 + 1.3 * np.sin(x * 0.13) + 2.0)


def kronen_plas(toeval, H, bos, echt, vrij):
    g = np.arange(-1190, 1190, 0.9)
    x, z = np.meshgrid(g, g)
    p = np.column_stack([x.ravel(), z.ravel()]) + toeval.uniform(-0.4, 0.4, (x.size, 2))
    s = H.sdf(p)
    p = p[(s > 1.6) & (s < 7.0)]
    p = p[shapely.contains_xy(bos, p[:, 0], p[:, 1]) | (eiland(p) > 0)]
    h = echt(p)
    groepje, op = vlekken(p), eiland(p) > 0
    goed = (h > LAAG) & vrij(p) & (op | (groepje > OPEN))      # in de gaten staan alleen lage struiken, daar kijk je het bos in
    h = np.where(op, h, h * np.interp(groepje, (OPEN, 0.6), (0.5, 1.05)))
    p, h = p[goed], h[goed]
    return kronen(toeval, p, H.sdf(p), h, Hoogte.op(H.land, p)[0], eiland(p) > 0)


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


    def echt(p):
        q = ((p + plek.GROND) * 2).astype(int)
        return np.maximum(hoog[q[:, 1], q[:, 0]], eiland(p))

    rijen = kronen_plas(np.random.default_rng(11), H, bos, echt, lambda p: steiger.query(p)[0] > STEIGER + 1.5)
    laag = lage_rand(np.random.default_rng(12), H, lambda p: steiger.query(p)[0] > STEIGER)
    print(len(rijen), 'wilgen en elzen tot in het water,', len(laag), 'lage rond het eiland en op de landtong')
    rijen += laag
    for p, (van, tot) in zip(plekken(toeval), ((0.35, VOOR), (VOOR, 6.0), (6.0, VER))):
        s = H.sdf(p)
        p = p[(s > van) & (s < tot)]
        p = p[shapely.contains_xy(bos, p[:, 0], p[:, 1]) | (eiland(p) > 0)]
        h = echt(p)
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
    daar = int((eiland(np.array([[r[1], r[3]] for r in rijen])) > 0).sum())
    print(len(rijen), 'struiken', n[[3, 5, 6, 7]], 'waarvan op het eiland', daar)


if __name__ == '__main__':
    main()
