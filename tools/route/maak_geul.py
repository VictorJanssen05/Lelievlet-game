"""Stap 2b: het water vlak voor en achter sluis Kralingseverlaat, uit de BGT -> "geul" en "wal" in data/route/route.json.

Daar is de kaart van de plas (OpenStreetMap) te smal. Vaarroute maakt er bij het laden water van; tools/omgeving/maak_grond.py ook.
"""
import json, os
from shapely.geometry import box
from shapely.ops import unary_union
import gedeeld as G
import raster as R
from lijn import UIT

VAK = box(-900, 85, -745, 200)


def main():
    w = [g.buffer(0).intersection(VAK) for g, _ in R.lees_bgt('waterdeel') if g.intersects(VAK)]
    w = [p for g in w for p in G.delen(g) if p.geom_type == 'Polygon' and p.area > 200]
    rond = lambda c: [[round(x, 1), round(z, 1)] for x, z in c]
    wal = []
    for l in G.delen(unary_union([p.boundary for p in w]).intersection(VAK.buffer(-0.5))):
        if l.length > 1.5:
            wal.append(rond(l.simplify(0.25).coords))
    pad = os.path.join(UIT, 'route.json')
    r = json.load(open(pad))
    r['geul'] = [rond(p.simplify(0.15).exterior.coords) for p in w]
    r['wal'] = wal
    json.dump(r, open(pad, 'w'), separators=(',', ':'))
    print(len(w), 'stukken water', [round(p.area) for p in w], len(wal), 'oeverlijnen', round(sum(l.length for l in G.delen(unary_union(w).boundary))), 'm')


if __name__ == '__main__':
    main()
