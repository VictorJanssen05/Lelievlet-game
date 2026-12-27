"""Haalt de echte omtrek van de steigers uit de gemeentekaart (BGT, CC0), met de gaten erin -> omtrek.json.

    python3 unreal/gereedschap/steigers/omtrek_ophalen.py      (nodig: numpy, shapely; alleen als bouwwerken.bin veranderd is)
bouwwerken.bin kent alleen de buitenkant: een rondlopend pad over het water werd daar een dichte plaat.
"""
import json, math, os, urllib.parse, urllib.request
import numpy as np
from shapely.geometry import Polygon, box, shape
from shapely import affinity

import bronnen

RD = 'http://www.opengis.net/def/crs/EPSG/0/28992'
OORSPRONG = {'': (95044.0, 438938.0), 'harderhaven': (170880.0, 486470.0)}      # RD, zie tools/omgeving/plek.py


def steigers(ox, oy, vak):
    """Alle steigers in een vak van het spel, in spelassen."""
    x0, z0, x1, z1 = vak
    url = 'https://api.pdok.nl/lv/bgt/ogc/v1/collections/kunstwerkdeel_vlak/items?' + urllib.parse.urlencode(
        {'f': 'json', 'limit': 1000, 'crs': RD, 'bbox-crs': RD, 'bbox': '%f,%f,%f,%f' % (ox + x0, oy - z1, ox + x1, oy - z0)})
    uit = {}
    while url:
        with urllib.request.urlopen(url, timeout=120) as r:
            d = json.load(r)
        for f in d['features']:
            if f['properties'].get('type') == 'steiger':
                g = affinity.affine_transform(shape(f['geometry']), [1, 0, 0, -1, -ox, oy])
                for k, q in enumerate(getattr(g, 'geoms', [g])):
                    uit[f['id'], k] = q
        url = next((l['href'] for l in d['links'] if l['rel'] == 'next'), None)
    return uit


def main():
    alles = {}
    for gebied, o in OORSPRONG.items():
        oud = [Polygon(p).buffer(0) for p in bronnen.bgt(gebied)[0]]
        echt = {}
        for i in range(4):
            for j in range(4):
                echt.update(steigers(*o, (-1400 + i * 700, -1400 + j * 700, -700 + i * 700, -700 + j * 700)))
        echt = list(echt.values())
        dicht = [Polygon(q.exterior).buffer(0) for q in echt]
        uit, mis = [], 0
        for p in oud:
            deel = [(p.intersection(d).area / p.union(d).area, q) for q, d in zip(echt, dicht) if d.intersects(p)]
            best = max(deel, key=lambda q: q[0], default=(0, None))
            mis += best[0] < 0.8
            q = best[1] if best[0] > 0.8 else p
            uit.append([np.round(np.array(r.coords)[:, :2], 3).tolist() for r in (q.exterior, *q.interiors)])
        print(gebied or 'plas', len(uit), 'steigers,', mis, 'niet teruggevonden,', sum(len(r) - 1 for r in uit), 'gaten')
        alles[gebied] = uit
    with open(os.path.join(bronnen.HIER, 'omtrek.json'), 'w') as f:
        json.dump(alles, f, separators=(',', ':'))


if __name__ == '__main__':
    main()
