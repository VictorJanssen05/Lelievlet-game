"""Maakt Bron/route_bruggen.glb: wat je vanaf het water van een brug ziet. Randbalken, spijlenhekken, vangrails op de viaducten en liggers onder het dek.

    python3 unreal/gereedschap/grond/bruggen.py
Het dek, de pijlers en de bovenste buizen van de leuning zitten al in route_<n>.glb (tools/route/maak_vakken.py). Plek en hoogte: data/route/route.json (hoogtes boven het water ter plekke).
De kleuren staan op het palet, het materiaal is M_palet (Python/plas/gevel.py).
"""
import json, os
import numpy as np
import shapely
from shapely.geometry import LineString, Point, Polygon

import glb
from achterhuizen import palet
from soortkaart import BRON, DATA, peil as peil_bij

BETON, LIGGER, HEK, RAIL = (10, 10, 9), (8, 8, 8), (3, 4, 3), (11, 11, 11)      # 0 tot 15
VIADUCT = 6.0              # m boven het water: hoger is een weg of spoor zonder voetgangers
SPIJL, OM = 0.022, 0.14    # m: dikte, en afstand tussen de spijlen
LIGGERS = 2.4              # m uit elkaar
DIEP = 0.18                # m onder het dek; meer kan niet, de mast moet er in het spel nog net zo goed onderdoor


class Bak:
    def __init__(self):
        self.V, self.N, self.U, self.F, self.n = [], [], [], [], 0

    def balk(self, a, b, breed, y0a, y1a, y0b, y1b, kleur, koppen=True):
        """Balk van a naar b (x, z), met onder- en bovenkant bij allebei."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        r = b - a
        lang = np.hypot(*r)
        if lang < 0.01:
            return
        r /= lang
        n = np.array([-r[1], r[0]]) * breed / 2
        q = lambda p, k, y: (p[0] + n[0] * k, y, p[1] + n[1] * k)
        v = [(q(a, 1, y0a), q(b, 1, y0b), q(b, 1, y1b), q(a, 1, y1a)), (q(a, -1, y0a), q(b, -1, y0b), q(b, -1, y1b), q(a, -1, y1a)),
             (q(a, 1, y1a), q(b, 1, y1b), q(b, -1, y1b), q(a, -1, y1a)), (q(a, 1, y0a), q(b, 1, y0b), q(b, -1, y0b), q(a, -1, y0a))]
        m = [(n[0], 0, n[1]), (-n[0], 0, -n[1]), (0, 1, 0), (0, -1, 0)]
        if koppen:
            v += [(q(p, 1, y), q(p, -1, y), q(p, -1, z), q(p, 1, z)) for p, y, z in ((a, y0a, y1a), (b, y0b, y1b))]
            m += [(-r[0], 0, -r[1]), (r[0], 0, r[1])]
        uv = palet(kleur)
        for vier, nor in zip(v, m):
            vier, nor = np.array(vier), np.array(nor, float)
            om = np.cross(vier[1] - vier[0], vier[2] - vier[0]) @ nor < 0
            self.V += list(vier)
            self.N += [nor / np.linalg.norm(nor)] * 4
            self.U += [uv] * 4
            i = self.n
            self.F += [(i, i + 2, i + 1), (i, i + 3, i + 2)] if om else [(i, i + 1, i + 2), (i, i + 2, i + 3)]
            self.n += 4


def randen(q, g, andere):
    """De zijkanten van een brug, zonder de stukken waar meteen een ander brugdek naast ligt."""
    e = np.array(g.exterior.coords)
    lijnen = [LineString([a, b]) for a, b in zip(e, e[1:])]
    if q['rand']:      # de zijkanten boven het water, in stukken: neem steeds de hele zijkant, ook boven de pijlers
        midden = [Point((r[0] + r[2]) / 2, (r[1] + r[3]) / 2) for r in q['rand']]
        lijnen = [l for l in lijnen if any(l.distance(m) < 0.3 for m in midden)]
    else:
        lang = max(l.length for l in lijnen)
        lijnen = [l for l in lijnen if l.length > min(6.0, lang * 0.5)]
    uit = []
    for l in lijnen:
        if l.length < 0.6:
            continue
        m, (a, b) = l.interpolate(0.5, normalized=True), np.array(l.coords)
        r = (b - a) / l.length
        n = np.array([-r[1], r[0]])
        if g.contains(Point(np.array(m.coords[0]) + n * 0.3)):
            n = -n                 # naar buiten
        if any(o.contains(Point(np.array(m.coords[0]) + n * 0.5)) for o in andere):
            continue
        uit.append((a, b, n))
    return uit


def brug(b, q, g, andere):
    viaduct = q['boven'] > VIADUCT
    peil = float(peil_bij(g.centroid.x))
    onder, boven = q['onder'] + peil, q['boven'] + peil
    kanten = randen(q, g, andere)
    for p, e, n in kanten:
        r = (e - p) / np.hypot(*(e - p))
        lang = np.hypot(*(e - p))
        uit = n * 0.10
        b.balk(p + uit, e + uit, 0.34, onder - 0.06, boven + (0.30 if viaduct else 0.14), onder - 0.06, boven + (0.30 if viaduct else 0.14), BETON)
        if viaduct:
            b.balk(p - n * 0.25, e - n * 0.25, 0.06, *[boven + 0.52, boven + 0.82] * 2, RAIL)
            for t in np.arange(0.5, lang, 2.0):
                m = p - n * 0.32 + r * t
                b.balk(m - r * 0.04, m + r * 0.04, 0.08, *[boven - 0.02, boven + 0.80] * 2, RAIL)
            continue
        b.balk(p, e, 0.045, *[boven + 0.24, boven + 0.28] * 2, HEK)
        b.balk(p, e, 0.07, *[boven + 1.04, boven + 1.09] * 2, HEK)
        aantal = max(1, round(lang / OM))
        for i in range(aantal + 1):
            m = p + r * lang * i / aantal
            dik = 0.06 if i % 14 == 0 else SPIJL
            b.balk(m - r * dik / 2, m + r * dik / 2, dik, *[boven + (0.12 if i % 14 == 0 else 0.26), boven + 1.06] * 2, HEK, False)
    # liggers in de lengte, zo te zien vanuit de boot
    langste = max(kanten, key=lambda k: np.hypot(*(k[1] - k[0])), default=None)
    if langste is None:
        return
    p, e, _ = langste
    r = (e - p) / np.hypot(*(e - p))
    n = np.array([-r[1], r[0]])
    hoek = np.array(g.exterior.coords)
    d = (hoek - p) @ n
    ver = np.ptp(hoek, axis=0).sum()
    kern = g.buffer(-0.45)
    for t in np.arange(d.min() + 0.9, d.max() - 0.5, LIGGERS):
        lijn = kern.intersection(LineString([p + n * t - r * ver, p + n * t + r * ver]))
        for l in getattr(lijn, 'geoms', [lijn]):
            if l.geom_type == 'LineString' and l.length > 2.0:
                c = np.array(l.coords)
                b.balk(c[0], c[-1], 0.45, *[onder - DIEP, onder + 0.05] * 2, LIGGER)


def main():
    with open(os.path.join(DATA, 'route', 'route.json')) as f:
        lijst = json.load(f)['bruggen']
    vormen = [shapely.make_valid(Polygon(q['vlak'])).buffer(0) for q in lijst]
    b = Bak()
    for i, (q, g) in enumerate(zip(lijst, vormen)):
        andere = [o for k, o in enumerate(vormen) if k != i and abs(lijst[k]['boven'] - q['boven']) < 0.6]
        for d in getattr(g, 'geoms', [g]):
            if d.geom_type == 'Polygon' and d.area > 8:
                brug(b, q, d, andere)
    n = glb.schrijf(os.path.join(BRON, 'route_bruggen.glb'), 'route_bruggen', [('palet', np.array(b.V), np.array(b.N), np.array(b.U), np.array(b.F))])
    print(len(lijst), 'bruggen,', len(b.F), 'driehoeken, %.1f MB' % (n / 1e6))


if __name__ == '__main__':
    main()
