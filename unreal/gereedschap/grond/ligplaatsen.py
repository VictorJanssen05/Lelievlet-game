"""Waar woonboten langs de vaarroute liggen en hoe groot ze zijn. Hoort bij woonboten.py.

De plekken zijn de officiele ligplaatsen uit de BAG (CC0), de maten komen uit de hoogtemeting (AHN). Meestal is de ligplaats een stip, geen omtrek.
"""
import json, os, urllib.parse
import numpy as np
import shapely
from scipy.spatial import cKDTree
from shapely.geometry import shape

import lijn
import plek
import soortkaart as K
from achterland_ophalen import CACHE, OX, OY
from ophalen import haal
from straat_route import hoogtekaart
from waterkant import bij_sluis

LANGS = 70.0                # m van het hart van de vaarroute
ROND = 15.0                 # m rond de stip waar de boot moet liggen
VRIJ = 4.5                  # m tussen de boot en het hart van de vaarroute: daar varen de stuurautomaat en de pijlen
LENGTE, BREEDTE, HOOGTE = (9.0, 24.0), (3.6, 6.2), (2.5, 3.5)      # kleinste en grootste; hoogte boven het water
BOOM = 4.2                  # m boven het water: hoger is een boom die eroverheen hangt


def ligplaatsen(g):
    h, b = g.water.shape
    vak = '%d,%d,%d,%d' % (OX + g.x0, OY - g.z0 - h, OX + g.x0 + b, OY - g.z0)
    url = 'https://service.pdok.nl/kadaster/bag/wfs/v2_0?' + urllib.parse.urlencode(
        dict(service='WFS', version='2.0.0', request='GetFeature', typeName='bag:ligplaats', outputFormat='application/json', srsName='EPSG:28992', bbox=vak, count=1000))
    with open(haal(url, os.path.join(CACHE, 'bag', 'ligplaats.json')), encoding='utf8') as f:
        p = np.array([plek.naar_spel(*shape(q['geometry']).centroid.coords[0]) for q in json.load(f)['features']])
    af = shapely.distance(lijn.ROUTE_SPEL, shapely.points(p))
    return p[(af < LANGS) & ~bij_sluis(p) & (np.abs(p) > plek.GROND).any(1)]


def bruggen():
    """De bruggen over de vaarroute, met een meter eromheen: in de hoogtemeting lijkt een laag brugdek op een boot."""
    with open(os.path.join(K.BRON, 'route.json'), encoding='utf8') as f:
        return shapely.union_all([shapely.Polygon(b['vlak']).buffer(1.0) for b in json.load(f)['bruggen'] if len(b['vlak']) > 2])


def oever(g):
    """Punten op de waterkant, met de richting naar het land."""
    s, land = g.muren
    lang = np.hypot(s[:, 2] - s[:, 0], s[:, 3] - s[:, 1])
    nr = np.repeat(np.arange(len(s)), np.maximum(1, np.ceil(lang)).astype(int))
    t = np.concatenate([(np.arange(n) + 0.5) / n for n in np.maximum(1, np.ceil(lang)).astype(int)])[:, None]
    return s[nr, :2] * (1 - t) + s[nr, 2:4] * t, land[nr]


def boten(g):
    """Per boot: midden (x, z), richting langs de wal, richting naar de wal, lengte, breedte, hoogte en afstand tot de wal (m)."""
    p = ligplaatsen(g)
    wal, land = oever(g)
    boom = cKDTree(wal)
    hoog = hoogtekaart(g) - K.peil(np.arange(g.water.shape[1]) + g.x0)[None]
    z, x = np.nonzero((g.fijn[::2, ::2] < 0) & (hoog > 0.9) & (hoog < BOOM))
    cel = np.column_stack([x + g.x0 + 0.5, z + g.z0 + 0.5])
    open_water = ~shapely.contains_xy(bruggen(), cel)
    cel, maat = cel[open_water], hoog[z, x][open_water]
    van = cKDTree(p).query(cel)
    uit, te_klein, in_de_weg = [], 0, 0
    for i, q in enumerate(p):
        k = (van[1] == i) & (van[0] < ROND)
        if k.sum() < 25:
            te_klein += 1
            continue
        c, h = cel[k], maat[k]
        bij = boom.query_ball_point(np.median(c, 0), 12.0) or [boom.query(np.median(c, 0))[1]]
        n = np.median(land[bij], 0)                             # de richting van de meeste wal: een hoekje draait de boot niet
        n /= np.linalg.norm(n)
        r = np.array([-n[1], n[0]])
        rand = ((wal[bij] - q) @ n).min()                      # tot waar het water loopt, gezien vanaf de stip
        a, b = (c - q) @ r, (c - q) @ n
        a0, a1 = np.percentile(a, [4, 96]) + [-0.5, 0.5]
        b0, b1 = np.percentile(b, [8, 92]) + [-0.5, 0.5]
        b1 = min(b1, rand - 0.4)
        lang, breed = np.clip(a1 - a0, *LENGTE), np.clip(b1 - b0, *BREEDTE)
        b1 = min(max(b1, b0 + breed), rand - 0.4)
        m = q + r * (a0 + a1) / 2 + n * (b1 - breed / 2)
        uit.append([m, r, n, lang, breed, float(np.clip(np.median(h), *HOOGTE)), rand - b1])
    uit = zonder_overlap(uit)
    vrij = [shapely.distance(lijn.ROUTE_SPEL, vlak(u)) > VRIJ for u in uit]
    print(len(p), 'ligplaatsen langs de route,', te_klein, 'zonder boot in de hoogtemeting,', len(vrij) - sum(vrij), 'te dicht op de vaarlijn')
    return [u for u, v in zip(uit, vrij) if v]


def vlak(u, extra=0.0):
    m, r, n, lang, breed = u[:5]
    return shapely.Polygon([m + r * a * (lang / 2 + extra) + n * b * breed / 2 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])


def zonder_overlap(uit):
    """Buren die elkaar raken worden korter; blijft er te weinig over, dan gaat de kortste weg."""
    for _ in range(30):
        raak = [(i, j) for i in range(len(uit)) for j in range(i) if np.hypot(*(uit[i][0] - uit[j][0])) < 30 and vlak(uit[i], 0.6).intersects(vlak(uit[j], 0.6))]
        if not raak:
            break
        weg = set()
        for i, j in raak:
            for a, b in ((i, j), (j, i)):
                u = uit[a]
                kant = np.sign((uit[b][0] - u[0]) @ u[1])
                u[3] -= 0.8
                u[0] = u[0] - u[1] * kant * 0.4
                if u[3] < LENGTE[0] - 1:
                    weg.add(a)
        uit = [u for i, u in enumerate(uit) if i not in weg]
    return uit
