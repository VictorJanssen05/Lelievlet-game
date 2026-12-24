"""Het water rond sluis Kralingseverlaat in de kaart van de plas: de Boezem staat hoger dan de plas, en de vaargeul voor de
sluis is zo breed als in de BGT (data/route/route.json "geul", tools/route/maak_geul.py). Zelfde getallen als Vaarroute."""
import json, os
import numpy as np, shapely
from shapely.geometry import LineString, Polygon
import plek

PEIL = [0.0, 1.35, 1.95]                 # m boven de plas: plas, Boezem, Schie (Vaarroute.PEIL)
WAND = 2.2                               # m naast de kolk: daar liggen muur en kade, de grond blijft eronder


KADE = 2.2                               # m boven de plas: bovenkant van de kades (SluisBouw.KADE)
RAND = 7.6                               # m naast de kolk: tot daar blijft de grond net onder de kade, anders steekt hij door de tegels
BRUG = 15.5                              # m voorbij de deur aan de plaskant: tot daar ligt de Langepadbrug


def _sluis():
    s = json.load(open(os.path.join(plek.WORTEL, 'data', 'plas.json')))['poi']['sluis']
    a, b = (np.array(p, float) for p in s['as'])
    r = (b - a) / np.hypot(*(b - a))
    return a, r, float(np.hypot(*(b - a))), s['breed'] / 2


def langs(x, z):
    """(m langs de as vanaf de deur aan de Boezem, m naast de as)"""
    a, r, _, _ = _sluis()
    return (x - a[0]) * r[0] + (z - a[1]) * r[1], np.abs(-(x - a[0]) * r[1] + (z - a[1]) * r[0])


def peil(x, z):
    """Waterstand op de kaart van de plas: 0 of die van de Boezem."""
    if plek.PLEK != 'plas':
        return np.zeros_like(x)
    return np.where(langs(x, z)[0] < 0, PEIL[1], 0.0)


def geul(s, half):
    """Afstand tot de oever (n x n over 2*half m) met de echte vaargeul en de kolk erin."""
    if plek.PLEK != 'plas':
        return s
    p = os.path.join(plek.WORTEL, 'data', 'route', 'route.json')
    vormen = [Polygon(q) for q in json.load(open(p)).get('geul', [])]
    a, r, lang, breed = _sluis()
    n = s.shape[0]
    cel = 2 * half / n
    s = s.copy()
    for g in vormen + [LineString([a - r * 7, a + r * (lang + 5)]).buffer(breed + 1.6)]:
        x0, z0, x1, z1 = g.bounds
        i0, i1, j0, j1 = (int(np.clip((q + half) / cel, 0, n)) for q in (x0, x1 + cel, z0, z1 + cel))
        x, z = np.meshgrid((np.arange(i0, i1) + 0.5) * cel - half, (np.arange(j0, j1) + 0.5) * cel - half)
        pt = shapely.points(x, z)
        d = np.where(shapely.contains(g, pt), -shapely.distance(g.exterior, pt), 99.0)
        s[j0:j1, i0:i1] = np.minimum(s[j0:j1, i0:i1], d)
    return s


def bij_sluis(x, z):
    """(muur en kade, rand langs de kade, terrein vlak naast de sluis): masker"""
    if plek.PLEK != 'plas':
        return (np.zeros(x.shape, bool),) * 3
    l, q = langs(x, z)
    _, _, lang, half = _sluis()
    return (l > -5) & (l < lang + BRUG) & (q < half + WAND), (l > -7) & (l < lang + 2.6) & (q < half + RAND), (l > -8) & (l < lang + BRUG + 2) & (q < half + 16)
