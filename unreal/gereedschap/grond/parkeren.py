"""Maakt Bron/autos.json: plekken voor geparkeerde auto's langs de vaarroute, in de parkeervakken van de gemeentekaart.

    ACHTERLAND_CACHE=<map> python3 unreal/gereedschap/grond/parkeren.py      (na route_grond.py; haalt de vakken zelf op)
Plekken: BGT (CC0), wegdeel met functie parkeervlak. Alleen wat je vanaf het water ziet. Rij: [x, y, z, draai, keuze]; keuze (0 tot 1) kiest model en kleur.
Welke vakken bezet zijn weten we niet: zeven van de tien, elke keer dezelfde.
"""
import concurrent.futures as cf
import json, os, urllib.parse
import numpy as np
import shapely
from shapely.geometry import shape

import soortkaart as K
import straat as S
import plek
from achterland_ophalen import CACHE, OX, OY, RD, T
from ophalen import haal
from straat_route import hoogtekaart, tegels, vaarwater

VER, BEZET = 60.0, 0.7
LANG, BREED = 4.4, 1.8        # m: maat van een gewone auto
LANGS, HAAKS = 5.6, 2.5       # m per auto: achter elkaar langs de stoep, of naast elkaar
WEG = ('rijbaan lokale weg', 'rijbaan regionale weg', 'inrit', 'woonerf')


def wegdelen(w):
    x, z = w
    a, d, uit, n = OX + x, OY - z, [], 0
    url = 'https://api.pdok.nl/lv/bgt/ogc/v1/collections/wegdeel/items?' + urllib.parse.urlencode(
        {'f': 'json', 'limit': 1000, 'crs': RD, 'bbox-crs': RD, 'bbox': '%d,%d,%d,%d' % (a, d - T, a + T, d)})
    while url:
        with open(haal(url, os.path.join(CACHE, 'bgt', 'wegdeel', '%d_%d_%d.json' % (x, z, n))), encoding='utf8') as f:
            q = json.load(f)
        uit += [p for p in q.get('features', []) if not p['properties'].get('eind_registratie') and p['properties'].get('functie') in (*WEG, 'parkeervlak')]
        url, n = next((l['href'] for l in q.get('links', []) if l['rel'] == 'next'), None), n + 1
    return uit


def in_vak(vak, weg):
    """Auto's in een parkeervak: [(x, z, richting van de neus)]."""
    h = np.array(shapely.minimum_rotated_rectangle(vak).exterior.coords)[:4]
    a, b = h[1] - h[0], h[3] - h[0]
    if np.hypot(*a) < np.hypot(*b):
        a, b = b, a
    lang, kort = np.hypot(*a), np.hypot(*b)
    if kort < 1.6 or lang < 4.5 or kort > 7:
        return []
    u, v = a / lang, b / kort
    haaks = kort > 3.8
    maat = HAAKS if haaks else LANGS
    n = max(1, int(lang // maat))
    for i in range(n):
        m = h.mean(0) + u * (i - (n - 1) / 2) * lang / n
        r = v if haaks else u
        s = np.array([-r[1], r[0]])
        auto = shapely.Polygon([m + r * LANG / 2 * p + s * BREED / 2 * q for p, q in ((1, 1), (1, -1), (-1, -1), (-1, 1))])
        if auto.intersection(vak).area < 0.8 * auto.area:
            continue
        w = np.array(shapely.shortest_line(shapely.Point(m), weg).coords)[1] - m
        # haaks: neus van de weg af; langs: rechts van de weg, dus de weg links van de auto (z wijst naar het zuiden)
        if (r @ w if haaks else r[0] * w[1] - r[1] * w[0]) > 0:
            r = -r
        yield m[0], m[1], np.degrees(np.arctan2(-r[1], r[0]))


def main():
    g = K.route()
    with cf.ThreadPoolExecutor(6) as ex:
        delen = {f['id']: f for lijst in ex.map(wegdelen, tegels(g, VER + 10)) for f in lijst}
    naar = lambda p: np.column_stack([p[:, 0] - OX, OY - p[:, 1]])
    vorm = lambda f: shapely.make_valid(shapely.transform(shape(f['geometry']), naar))
    weg = shapely.union_all([vorm(f) for f in delen.values() if f['properties'].get('functie') in WEG])
    shapely.prepare(weg)
    vakken = [q for f in delen.values() if f['properties'].get('functie') == 'parkeervlak' for q in shapely.get_parts(vorm(f)) if q.geom_type == 'Polygon']
    p = np.array([a for v in vakken for a in in_vak(v, weg)])
    n0 = len(p)
    p = p[(np.abs(p[:, :2]) >= plek.GROND - 5).any(1)]
    d = g.op(g.water, p[:, 0], p[:, 1], 1)
    p = p[(d > 2.5) & (d < VER)]
    y, peil = g.land(p[:, 0], p[:, 1]), K.peil(p[:, 0])
    ziet = S.zichtbaar(p[:, :2], y, 1.5, vaarwater(g), hoogtekaart(g), (g.x0, g.z0), 1, peil) & (y > peil)
    p, y = p[ziet], y[ziet]
    lot = np.random.default_rng(7).random((len(p), 2))
    rij = np.column_stack([p[:, 0], y, p[:, 1], p[:, 2], lot[:, 1]])[lot[:, 0] < BEZET]
    with open(os.path.join(S.BRON, 'autos.json'), 'w') as f:
        json.dump({'bron': 'BGT (CC0)', 'autos': [[round(float(q), 2) for q in r] for r in rij]}, f, separators=(',', ':'))
    print(len(vakken), 'vakken,', n0, 'plaatsen,', len(p), 'te zien vanaf het water,', len(rij), "auto's")


if __name__ == '__main__':
    main()
