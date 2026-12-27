"""Maakt Bron/bos.json: de bomen verder dan 90 m van het water die je vanaf de plas kunt zien, zodat er achter het strand bos staat en geen lege lucht.

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/bos.py
Dichter bij het water staan de bomen van scene.json (gereedschap/export/natuur.gd). Plek en hoogte: AHN, elke top in het groen boven de grond; daken
van de BGT en van stad_*.glb tellen niet mee. Te zien: vanaf punten op het water, op ooghoogte in de boot, over alles heen wat ervoor staat.
Rij: [soort, x, y, z, hoogte, breedte, draai], net als "bomen" in scene.json.
"""
import glob, json, os, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import shapely
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import glb
import plek
import raster as R
from hoogte import Hoogte
from masker import _bos

BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
HALF = 1990                    # m, zover is er een hoogtekaart
N = 2 * HALF
OOG = 1.8                      # m boven het water
VANAF = 90.0                   # m van het water; dichterbij staan de bomen van scene.json
SPEELT = 0.85                  # zo'n deel van de hoogte moet boven alles ervoor uitkomen (kleiner: ook wat er net achter staat)
LAAGST = 4.0                   # m
# soort: (nummer in scene.json, hoogte en straal van het model in m, van welke tot welke echte hoogte, hoe vaak)
SOORTEN = ((0, 10.1, 6.0, 7, 20, 1.6), (1, 18.9, 6.9, 13, 40, 1.3), (2, 16.7, 6.0, 10, 40, 1.2), (3, 15.7, 4.0, 6, 24, 1.0), (4, 14.1, 2.6, 7, 22, 0.6),
           (5, 17.5, 8.3, 8, 22, 0.35), (6, 4.2, 2.1, 0, 7, 1.0), (7, 5.1, 2.3, 0, 7, 0.8))


def cel(p):
    """Rij en kolom van plekken (x, z) op de hoogtekaart van 1 m."""
    q = np.clip((np.asarray(p) + HALF).astype(int), 0, N - 1)
    return q[..., 1], q[..., 0]


def daken():
    """Waar een huis staat, op de kaart of in het model van de stad."""
    im = Image.new('L', (N, N), 0)
    R.teken(im, [g for g, _ in R.lees_bgt('pand', 0)], 1, HALF, 1.0)
    huis = np.asarray(im) > 0
    for pad in glob.glob(os.path.join(BRON, 'stad_*.glb')):
        for _, v, f in glb.lees(pad):
            q = v[f][:, :, [0, 2]]
            q = q[np.abs(q).max((1, 2)) < HALF - 1]
            for a in np.linspace(0, 1, 9):
                for b in np.linspace(0, 1 - a, max(2, round(9 * (1 - a)))):
                    huis[cel(q[:, 0] * (1 - a - b) + q[:, 1] * a + q[:, 2] * b)] = True
    return nd.binary_dilation(huis, iterations=2)


def toppen(hoog):
    """De top van elke kroon: hoger dan alles binnen een straal die met de hoogte meegroeit."""
    glad = nd.gaussian_filter(hoog, 1.0)
    top = np.zeros(hoog.shape, bool)
    for van, tot, r in ((LAAGST, 8, 2), (8, 14, 3), (14, 99, 4)):
        m = np.hypot(*np.mgrid[-r:r + 1, -r:r + 1]) <= r + 0.3
        top |= (glad >= van) & (glad < tot) & (glad == nd.maximum_filter(glad, footprint=m))
    z, x = np.nonzero(top)
    return np.column_stack([x, z]) + 0.5 - HALF, hoog[z, x]


def horizon(oog, dak, per=1440, stap=4.0):
    """Per richting hoe steil je omhoog kijkt over alles tot op elke afstand; dak: hoogte van het model, m boven het water."""
    r = np.arange(12.0, 2 * HALF, stap)
    h = np.arange(per) * 2 * np.pi / per
    p = oog + np.stack([np.cos(h)[:, None] * r, np.sin(h)[:, None] * r], -1)
    d = np.where((np.abs(p) < HALF - 1).all(-1), dak[cel(p)], -9.0)
    return r, np.maximum.accumulate((d - OOG) / r, axis=1)


def te_zien(p, top, dak, punten):
    goed = np.zeros(len(p), bool)
    for oog in punten:
        r, s = horizon(oog, dak)
        d = p - oog
        a = np.hypot(*d.T)
        richting = np.round(np.arctan2(d[:, 1], d[:, 0]) / (2 * np.pi) * len(s)).astype(int) % len(s)
        voor = np.clip(((a - 8.0 - r[0]) / (r[1] - r[0])).astype(int), 0, len(r) - 1)      # zijn eigen kroon telt niet mee
        goed |= (top - OOG) / a > s[richting, voor]
    return goed


def punten_water():
    g = np.arange(-1100, 1100, 140.0)
    w = np.stack(np.meshgrid(g, g), -1).reshape(-1, 2)
    return w[Hoogte(shapely.box(-9999, -9999, -9998, -9998)).sdf(w) < -12.0]


def kies(toeval, p, h):
    """Soort en maat. In vlekken van een paar bomen dezelfde soort, zoals in een echt bos."""
    vlek = toeval.integers(0, 1 << 30, 4096)[(np.floor(p[:, 0] / 28).astype(int) * 57 + np.floor(p[:, 1] / 28).astype(int) * 131) % 4096]
    rijen = []
    for i in range(len(p)):
        kan = [s for s in SOORTEN if s[3] <= h[i] < s[4]] or [SOORTEN[1]]
        w = np.cumsum([s[5] for s in kan])
        u = np.random.default_rng(vlek[i]).random() if toeval.random() < 0.6 else toeval.random()
        nr, maat, _, _, _, _ = kan[int(np.searchsorted(w, u * w[-1]))]
        f = h[i] / maat
        rijen.append((nr, f, f * toeval.uniform(1.0, 1.25)))
    return np.array(rijen)


def onderhout(toeval, p):
    """Struiken tussen de stammen waar de gemeentekaart bosplantsoen heeft: anders kijk je onder de kronen door naar de lucht. Geeft (plek, hoogte)."""
    bos = shapely.union_all([shapely.make_valid(g) for g, q in R.lees_bgt('begroeidterreindeel', 0) if _bos('', q)]).buffer(-1.0)
    shapely.prepare(bos)
    uit = np.concatenate([p + toeval.normal(0, 2.6, p.shape) for _ in range(2)])
    uit = uit[(np.hypot(*(uit - np.tile(p, (2, 1))).T) > 1.2) & (shapely.contains_xy(bos, uit[:, 0], uit[:, 1]) | (np.abs(uit) > plek.GROND).any(1))]
    return uit, toeval.uniform(2.2, 4.6, len(uit))


def main():
    toeval = np.random.default_rng(11)
    dsm = R.ahn('dsm_05m', HALF)
    dtm = R.vul(R.ahn('dtm_05m', HALF))[::2, ::2] - plek.PEIL_NAP
    hoog = np.nan_to_num(nd.maximum_filter(np.nan_to_num(dsm, nan=-99.0), 2)[::2, ::2] - plek.PEIL_NAP - dtm, nan=0.0)
    huis = daken()
    hoog = nd.median_filter(np.where(huis | (hoog > 38.0) | (hoog < 0.0), 0.0, hoog), 3)      # hoger is een mast of een kraan
    p, h = toppen(hoog)
    H = Hoogte(shapely.box(-9999, -9999, -9998, -9998))
    binnen = (np.abs(p) < plek.GROND - 5).all(1)
    ver = ~binnen | (H.sdf(p) > VANAF)
    with open(os.path.join(BRON, 'scene.json')) as f:
        al = cKDTree(np.array([(t[1], t[3]) for t in json.load(f)['bomen']]))
    ver &= al.query(p)[0] > 3.5
    p, h = p[ver], h[ver]
    grond = dtm[cel(p)]
    dak = np.where(huis, np.nan_to_num(dsm[::2, ::2] - plek.PEIL_NAP, nan=0.0), dtm + hoog * SPEELT)
    ziet = te_zien(p, grond + h, dak, punten_water())
    print(len(p), 'bomen verder dan', VANAF, 'm,', ziet.sum(), 'te zien vanaf het water')
    p, h = p[ziet], h[ziet]
    q, hq = onderhout(toeval, p)
    print(len(q), 'struiken onder de bomen')
    p, h = np.concatenate([p, q]), np.concatenate([h, hq])
    grond = dtm[cel(p)]
    op = (np.abs(p) < plek.GROND - 5).all(1)
    grond[op] = Hoogte.op(H.land, p[op])[0]      # precies op de grond van het spel
    k = kies(toeval, p, h)
    rijen = [[int(a[0])] + [round(float(q), 2) for q in (x, y - 0.15, z, a[1], a[2], toeval.uniform(0, 360))] for (x, z), y, a in zip(p, grond, k)]
    with open(os.path.join(BRON, 'bos.json'), 'w') as f:
        json.dump(rijen, f, separators=(',', ':'))
    print('soorten', np.bincount(k[:, 0].astype(int), minlength=8), 'buiten de kaart', (~op).sum())


if __name__ == '__main__':
    main()
