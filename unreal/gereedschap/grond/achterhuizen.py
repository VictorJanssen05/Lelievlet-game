"""De huizen in het achterland van de vaarroute: Bron/route_huizen_*.glb. Hoort bij achterland.py.

Omtrek uit de gemeentekaart, hoogte uit de AHN. Smalle, lage huizen krijgen een schuin dak, de rest een plat dak. De gevels krijgen dezelfde uv's als
die van gevels.py, dus ramen, deuren en bakstenen van het materiaal M_gevel; daken gebruiken M_palet.
"""
import glob, json, os
import numpy as np
import shapely
from scipy import ndimage as nd
from PIL import Image, ImageDraw
from shapely.geometry import shape

import glb
from achterland_ophalen import CACHE, N, OX, OY, T, X0, Z0
from soortkaart import BRON

M = N * T
KLEINST = 25.0                  # m2
BLOK = 2500                     # m per bestand; weinig losse modellen scheelt werk voor de processor
# (stijl, kleur) zoals in Python/plas/gevel.py; dezelfde tinten als dichter bij het water
OUD = ((0, 422), (0, 422), (0, 532), (0, 532), (0, 643), (0, 322), (0, 321), (0, 522), (1, 532))
NIEUW = ((1, 653), (1, 532), (2, 543), (2, 654), (1, 654), (2, 765), (3, 433), (1, 432))
HOOG = ((4, 666), (4, 555), (3, 776), (4, 555), (3, 543), (4, 777), (2, 654))
PANNEN = ((5, 3, 3), (4, 4, 5), (6, 4, 3), (5, 5, 5))      # kleur op het palet, 0 tot 15
BITUMEN = (5, 5, 5)


def lees():
    with open(os.path.join(CACHE, 'bgt', 'pand.json'), encoding='utf8') as f:
        uit = []
        for p in json.load(f):
            g = shapely.make_valid(shapely.transform(shape(p['geometry']), lambda q: np.column_stack([q[:, 0] - OX, OY - q[:, 1]])))
            uit += [d for d in getattr(g, 'geoms', [g]) if d.geom_type == 'Polygon' and d.area > 4]
    return uit


def teken(vormen):
    im = Image.new('1', (M, M))
    d = ImageDraw.Draw(im)
    for g in vormen:
        d.polygon([(x - X0 - 0.5, z - Z0 - 0.5) for x, z, *_ in g.exterior.coords], fill=1)
    return np.asarray(im)


def al_gebouwd():
    """Waar al een huis staat in de modellen van de stad en de route: vlakken die meer dan 2,5 m boven het laagste punt van hun gevel liggen."""
    vol = np.zeros((M, M), bool)
    for pad in glob.glob(os.path.join(BRON, 'stad_*.glb')) + glob.glob(os.path.join(BRON, 'route_[0-9]*.glb')):
        for naam, v, f in glb.lees(pad):
            if naam not in ('gevel', 'palet'):
                continue
            q = v[f]
            if naam == 'palet':      # huizen vlak langs het water hebben losse ramen (route_ramen.py); kades en hekken zijn lager
                n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
                q = q[(np.abs(n[:, 1]) < 0.2 * np.linalg.norm(n, axis=1)) & (np.ptp(q[:, :, 1], axis=1) > 2.3)]
            q = q[:, :, [0, 2]]
            q = q[((q > np.array([X0, Z0]) + 1) & (q < np.array([X0, Z0]) + M - 1)).all((1, 2))]
            for t in np.linspace(0, 1, 12):
                for a, b in ((0, 1), (1, 2), (2, 0)):
                    k = (q[:, a] * (1 - t) + q[:, b] * t - (X0, Z0)).astype(int)
                    vol[k[:, 1], k[:, 0]] = True
    return vol


def palet(rgb):
    nr = rgb[0] + rgb[1] * 16 + rgb[2] * 256
    return (nr % 64 + 0.5) / 64, (nr // 64 + 0.5) / 64


class Bak:
    def __init__(self):
        self.gevel, self.dak = [], []

    def muur(self, a, b, y0, ya, yb, stijl, kleur, toeval, goot):
        """Een stuk muur van a naar b (x, z) met de buitenkant rechts; ya en yb: bovenkant bij a en b."""
        a, b = np.array(a[:2], float), np.array(b[:2], float)
        lang = np.hypot(*(b - a))
        if lang < 0.4:
            return
        r = (b - a) / lang
        n = np.array([r[1], -r[0]])                # buitenkant; z wijst naar het zuiden, dus dat is links op de kaart
        langs = np.array([n[1], -n[0]])            # zo telt het materiaal naar rechts
        aantal = max(1, round(lang / (2.0 if stijl == 0 else 2.7)))
        lagen = max(1, round((goot - y0) / 3.0))
        breed, hoog = lang / aantal, (goot - y0) / lagen
        s = np.sign(langs @ r)
        for p, y in ((a, y0), (b, yb), (b, y0), (a, y0), (a, ya), (b, yb)):      # Unreal tekent alleen de kant waar deze volgorde tegen de klok in gaat
            u = (p - a) @ r / breed
            self.gevel.append((p[0], y, p[1], n[0], 0, n[1], u, (y - y0) / hoog, s * breed, hoog, kleur, stijl * 200 + toeval, aantal, lagen))

    def vlak(self, punten, kleur):
        """Bol vlak, tegen de klok in van buiten gezien."""
        p = np.array(punten, float)
        n = np.cross(p[1] - p[0], p[2] - p[0])
        if n[1] < 0:
            p, n = p[::-1], -n
        n /= max(np.linalg.norm(n), 1e-9)
        uv = palet(kleur)
        for i in range(1, len(p) - 1):
            self.dak += [(*q, *n, *uv) for q in (p[0], p[i], p[i + 1])]

    def schrijf(self, naam):
        g = np.array(self.gevel, '<f4')
        d = np.array(self.dak, '<f4')
        p, f = np.unique(g, axis=0, return_inverse=True)
        q, e = np.unique(d, axis=0, return_inverse=True)
        pad = os.path.join(BRON, naam + '.glb')
        n = glb.schrijf(pad, naam, [('gevel', p[:, :3], p[:, 3:6], p[:, 6:8], f.reshape(-1, 3), p[:, 8:10], p[:, 10:12], p[:, 12:14]),
                                    ('palet', q[:, :3], q[:, 3:6], q[:, 6:8], e.reshape(-1, 3))])
        print('%s: %d driehoeken, %.1f MB' % (naam, (len(g) + len(d)) // 3, n / 1e6))


def rechthoek(g):
    """Vier hoeken (lange kant eerst) als de omtrek bijna een rechthoek is, anders niets."""
    r = shapely.minimum_rotated_rectangle(g)
    if r.geom_type != 'Polygon' or g.area < 0.86 * r.area:
        return None
    p = np.array(shapely.geometry.polygon.orient(r, 1.0).exterior.coords)[:4, :2]
    return p if np.hypot(*(p[1] - p[0])) >= np.hypot(*(p[2] - p[1])) else np.roll(p, -1, axis=0)


def huis(b, g, y0, goot, nok, toeval):
    laag, opp = goot - y0, g.area
    stijl, kleur = (HOOG if laag > 16 else NIEUW if opp > 350 else OUD if toeval.random() < 0.7 else NIEUW)[toeval.integers(7)]
    nr = int(toeval.integers(200))
    p = rechthoek(g) if nok - goot > 1.2 and laag < 13 else None
    if p is None:
        g = shapely.simplify(g, 0.4)
        ring = np.array(shapely.geometry.polygon.orient(g, 1.0).exterior.coords)[:, :2]
        top = max(goot, nok - 0.5)
        for a, c in zip(ring, ring[1:]):
            b.muur(a, c, y0, top, top, stijl, kleur, nr, top)
        for t in shapely.constrained_delaunay_triangles(shapely.Polygon(ring)).geoms:
            b.vlak([(x, top - 0.1, z) for x, z, *_ in t.exterior.coords[:3]], BITUMEN)
        return
    m1, m2 = (p[1] + p[2]) / 2, (p[3] + p[0]) / 2      # de nok loopt over de lange kant, van m2 naar m1
    b.muur(p[0], p[1], y0, goot, goot, stijl, kleur, nr, goot)
    b.muur(p[2], p[3], y0, goot, goot, stijl, kleur, nr, goot)
    pan = PANNEN[toeval.integers(len(PANNEN))]
    h = lambda q, y: (q[0], y, q[1])
    b.vlak([h(p[0], goot), h(p[1], goot), h(m1, nok), h(m2, nok)], pan)
    b.vlak([h(p[2], goot), h(p[3], goot), h(m2, nok), h(m1, nok)], pan)
    for a, m, c in ((p[1], m1, p[2]), (p[3], m2, p[0])):
        b.muur(a, m, y0, goot, nok, stijl, kleur, nr, goot)
        b.muur(m, c, y0, nok, goot, stijl, kleur, nr, goot)


def maak(vormen, dsm, grond, zicht, cel):
    toeval = np.random.default_rng(5)
    vol = al_gebouwd()
    breed = nd.binary_dilation(vol, iterations=2)
    dubbel = 0
    keus = []
    for g in vormen:
        if g.area < KLEINST:
            continue
        x0, z0, x1, z1 = g.bounds
        x, z = np.meshgrid(np.arange(np.floor(x0) + 0.5, x1), np.arange(np.floor(z0) + 0.5, z1))
        p = np.column_stack([x.ravel(), z.ravel()])
        p = p[shapely.contains_xy(g, p[:, 0], p[:, 1])]
        if len(p) < 12:
            continue
        j = cel(p)
        if vol[j].mean() > 0.12:      # de muren van een huis dat er al staat lopen door deze omtrek
            continue
        rand = shapely.get_coordinates(shapely.segmentize(g.exterior, 1.0))[:, :2]      # bij een groot gebouw vullen de muren maar een klein deel van de omtrek
        if breed[cel(rand)].mean() > (0.4 if g.area > 300 else 0.9):      # een klein huis kan ook tussen de muren van de buren staan
            dubbel += 1
            continue
        h, y = dsm[j], float(np.percentile(grond[j], 20))
        laag, hoog = np.percentile(h, (25, 93))
        if hoog - y > 2.6:
            keus.append((g, y - 0.4, max(float(laag), y + 2.3), float(hoog)))
    midden = np.array([(g.centroid.x, g.centroid.y) for g, *_ in keus])
    ruim = np.sqrt([g.area for g, *_ in keus])
    ziet = zicht.ziet(midden, np.array([k[3] for k in keus]), ruim * 0.7 + 3.0, 0.3)
    print(dubbel, 'grote gebouwen staan er al;', len(keus), 'huizen in het achterland,', ziet.sum(), 'te zien vanaf het water')
    bakken = {}
    for (g, y0, goot, nok), m, z in zip(keus, midden, ziet):
        if z:
            huis(bakken.setdefault(tuple((m // BLOK).astype(int)), Bak()), g, y0, goot, nok, toeval)
    for oud in glob.glob(os.path.join(BRON, 'route_huizen_*.glb')):
        os.remove(oud)
    for nr, k in enumerate(sorted(bakken)):
        bakken[k].schrijf('route_huizen_%d' % nr)
