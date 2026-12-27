"""Het land achter de oever van de vaarroute, zodat je langs het Schiekanaal en de Schie geen lege vlakte ziet: Bron/bos_route.json, route_huizen_*.glb en route_ver.glb.

    ACHTERLAND_CACHE=<map> python3 unreal/gereedschap/grond/achterland.py      (eerst achterland_ophalen.py)
Dicht bij het water staan de bomen van scene.json en de huizen van route_*.glb al (tools/route/maak_vakken.py: tot 85 of 190 m). Hier komt de rest, tot 1 km,
maar alleen wat je vanaf het water kunt zien over alles heen wat ervoor staat. Plek en hoogte: AHN (CC0); huizen: omtrek uit de BGT (CC0), zie achterhuizen.py.
"""
import glob, json, os
import numpy as np
import tifffile
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import achterhuizen, bos, glb, soortkaart
from achterland_ophalen import CACHE, N, T, X0, Z0, bij_water
from soortkaart import BRON

PEIL_NAP = -2.4
M = N * T                       # m, kant van het gebied
G = 2                           # m per vakje voor het zicht
OOG = 1.8                       # m boven het water
BOOM_VANAF, BOOM_TOT = 58.0, 1000.0      # m van het water
SPEELT = 0.5                    # zoveel van een boom houdt het zicht tegen: onder en door de kroon kijk je er langs
VER = (-9200, -1200, -3500, 5500)        # m: x van, x tot, z van, z tot; zo ver ligt er land
STAP = 50                       # m, vakjes van dat verre land


def raster(soort):
    """AHN op 1 m, m boven de plas; nan waar niets gemeten is."""
    uit = np.full((M, M), np.nan, np.float32)
    for f in glob.glob(os.path.join(CACHE, soort, '*.tif')):
        x, z = map(int, os.path.basename(f)[:-4].split('_'))
        t = tifffile.imread(f).astype(np.float32)
        t[t > 1e5] = np.nan
        uit[z - Z0:z - Z0 + T, x - X0:x - X0 + T] = t - PEIL_NAP
    return uit


def cel(p, per=1):
    q = np.clip(((np.asarray(p) - (X0, Z0)) / per).astype(int), 0, M // per - 1)
    return q[..., 1], q[..., 0]


def ogen(g):
    """Punten op het vaarwater met de hoogte van je oog."""
    z, x = np.nonzero(g.water[::40, ::40] < -3.0)
    p = np.column_stack([x * 40 + g.x0 + 0.5, z * 40 + g.z0 + 0.5])
    peil = np.where((p[:, 0] > -3300) & (p[:, 1] < 0), 1.35, 1.95)      # Boezem, Schie
    return p, peil + OOG


class Zicht:
    def __init__(self, dak, p, oog, per=1080, stap=4.0, tot=1100.0, cel=cel):
        self.p, self.oog, self.stap, self.van, self.tot = p, oog, stap, 10.0, tot
        r = np.arange(self.van, tot, stap)
        h = np.arange(per) * 2 * np.pi / per
        s = np.stack([np.cos(h)[:, None] * r, np.sin(h)[:, None] * r], -1)
        self.steil = np.stack([np.maximum.accumulate((dak[cel(a + s, G)] - o) / r, axis=1) for a, o in zip(p, oog)]).astype(np.float32)

    def ziet(self, q, top, ruim, over=0.0):
        """Steekt de top op plek q ergens boven alles uit wat er meer dan ruim m voor staat?"""
        goed = np.zeros(len(q), bool)
        n, m = self.steil.shape[1:]
        for a, o, s in zip(self.p, self.oog, self.steil):
            d = q - a
            r = np.hypot(*d.T)
            i = np.round(np.arctan2(d[:, 1], d[:, 0]) / (2 * np.pi) * n).astype(int) % n
            j = np.clip(((r - ruim - self.van) / self.stap).astype(int), 0, m - 1)
            goed |= (r < self.tot - 10) & ((top - over - o) / r > s[i, j])
        return goed


def bomen(toeval, hoog, grond, huis, zicht, dicht):
    p, h = bos.toppen(nd.median_filter(np.where(huis | (hoog > 36) | (hoog < 0), 0, hoog), 3))
    p = p + bos.HALF + (X0, Z0)
    # eerst op afstand, dan pas het zicht: dat is het meeste werk
    j, i = cel(p, 10)
    goed = ~dicht[j, i] & (h > 4.5)
    with open(os.path.join(BRON, 'scene.json')) as f:
        s = json.load(f)
    al = [(t[1], t[3]) for t in s['route_bomen'] + s['bomen']]
    with open(os.path.join(BRON, 'bos.json')) as f:
        al += [(t[1], t[3]) for t in json.load(f)]
    goed &= cKDTree(np.array(al)).query(p)[0] > 4.0
    p, h = p[goed], h[goed]
    y = grond[cel(p)]
    ziet = zicht.ziet(p, y + h, 8.0)
    print(len(p), 'bomen in het achterland,', ziet.sum(), 'te zien vanaf het water')
    p, h, y = p[ziet], h[ziet], y[ziet]
    k = bos.kies(toeval, p, h)
    return [[int(a[0])] + [round(float(q), 2) for q in (x, b - 0.15, z, a[1], a[2], toeval.uniform(0, 360))] for (x, z), b, a in zip(p, y, k)]


def verre_grond(g, grond):
    """Het land voorbij de vakken van de route, met echte hoogtes. Aan de rand van een vak ligt het precies op de hoogte van dat vak."""
    delen = {(int((a + X) // STAP), int(b // STAP)) for (i, j) in g.vakken for X in range(0, 250, STAP) for b in range((j - 100) * 250, (j - 99) * 250, STAP)
             for a in [(i - 100) * 250 + 50]}
    x = np.arange(VER[0], VER[1], STAP)
    z = np.arange(VER[2], VER[3], STAP)
    glad = nd.gaussian_filter(grond, 4)

    def hoogte(px, pz):
        binnen = (px >= X0) & (px < X0 + M) & (pz >= Z0) & (pz < Z0 + M)
        h = np.where(binnen, glad[cel(np.column_stack([px, pz]))], 1.0)
        i, j = np.floor((px - 50) / 250).astype(int) + 100, np.floor(pz / 250).astype(int) + 100
        raakt = np.array([any((a, b) in g.vakken for a in {q, q - (w % 250 == 50)} for b in {r, r - (v % 250 == 0)}) for q, r, w, v in zip(i, j, px, pz)])
        return np.where(raakt, g.land(px, pz) - 0.03, h - 0.15)
    vier = [(a, b) for a in x for b in z if (int(a // STAP), int(b // STAP)) not in delen]
    p = np.array([[(a, b), (a, b + STAP), (a + STAP, b + STAP), (a + STAP, b)] for a, b in vier], float).reshape(-1, 2)
    u, nr = np.unique(p, axis=0, return_inverse=True)
    V = np.column_stack([u[:, 0], hoogte(u[:, 0], u[:, 1]), u[:, 1]])
    q = nr.reshape(-1, 4)
    F = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    n = np.zeros_like(V)
    np.add.at(n, F.ravel(), np.repeat(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), 3, axis=0))
    n /= np.linalg.norm(n, axis=1)[:, None]
    glb.schrijf(os.path.join(BRON, 'route_ver.glb'), 'route_ver', [('verre_grond', V, n, u / 100.0, F)])
    print('ver land:', len(F), 'driehoeken, hoogte', V[:, 1].min().round(1), 'tot', V[:, 1].max().round(1))


def main():
    toeval = np.random.default_rng(23)
    g = soortkaart.route()
    dsm, dtm = raster('dsm'), raster('dtm')
    gat = np.isnan(dtm)
    grond = dtm[tuple(nd.distance_transform_edt(gat, return_distances=False, return_indices=True))]
    grond = np.where(gat, nd.gaussian_filter(grond, 6), grond)
    dsm = np.where(np.isnan(dsm), grond, dsm)
    vormen = achterhuizen.lees()
    huis = achterhuizen.teken(vormen)
    hoog = dsm - grond
    blok = lambda a: a.reshape(M // G, G, M // G, G).max((1, 3))
    zicht = Zicht(blok(np.where(huis, dsm, grond + np.clip(hoog, 0, 36) * SPEELT)), *ogen(g))
    print(len(zicht.p), 'plekken op het water')
    rijen = bomen(toeval, hoog, grond, nd.binary_dilation(huis, iterations=2), zicht, bij_water(g, BOOM_VANAF))
    with open(os.path.join(BRON, 'bos_route.json'), 'w') as f:
        json.dump(rijen, f, separators=(',', ':'))
    achterhuizen.maak(vormen, dsm, grond, zicht, cel)
    verre_grond(g, grond)


if __name__ == '__main__':
    main()
