"""Stap 6 (los te draaien): de Nieuwe Maas en de havens bij de Kop van Zuid (BRT TOP10NL, CC BY 4.0) -> data/omgeving/maas.json.

Alleen het vlakke water onder de bruggen in de verte. Je kunt er niet varen; de Coolhaven en Parkhaven horen bij de vaarroute.
"""
import json, os, urllib.parse
import mapbox_earcut as earcut
import numpy as np
from shapely.geometry import box, shape
from shapely.ops import unary_union
import plek
from ophalen import haal

NAMEN = {'Nieuwe Maas', 'Koningshaven', 'Rijnhaven', 'Maashaven', 'Leuvehaven'}
VAK = (90000, 434000, 96500, 438200)      # RD
RD = 'http://www.opengis.net/def/crs/EPSG/0/28992'


def main():
    url = 'https://api.pdok.nl/kadaster/brt-top10nl/ogc/v1/collections/waterdeel_vlak/items?' + urllib.parse.urlencode(
        {'f': 'json', 'limit': 1000, 'crs': RD, 'bbox-crs': RD, 'bbox': '%d,%d,%d,%d' % VAK})
    vl, n = [], 0
    while url:
        d = json.load(open(haal(url, os.path.join(plek.CACHE, 'top10', 'water_%03d.json' % n)), encoding='utf8'))
        vl += [shape(f['geometry']).buffer(0) for f in d['features'] if f['properties'].get('naamnl') in NAMEN]
        url = next((l['href'] for l in d.get('links', []) if l['rel'] == 'next'), None)
        n += 1
    g = unary_union(vl).intersection(box(*VAK)).buffer(3).buffer(-3).simplify(3.0)
    punten, drie = [], []
    for p in getattr(g, 'geoms', [g]):
        if p.area < 5000:
            continue
        ringen = [np.array(r.coords)[:-1] for r in [p.exterior, *[i for i in p.interiors if i.length > 80]]]
        a = np.concatenate(ringen)
        t = earcut.triangulate_float64(a - a.mean(0), np.cumsum([len(r) for r in ringen]).astype(np.uint32))
        drie += [int(i) + len(punten) for i in t]
        punten += [[round(float(c), 1) for c in plek.naar_spel(*q)] for q in a]
    json.dump(dict(bron='BRT TOP10NL (Kadaster), CC BY 4.0', punten=punten, driehoeken=drie),
              open(os.path.join(plek.UIT, 'maas.json'), 'w'), separators=(',', ':'))
    print(len(vl), 'waterdelen,', len(punten), 'punten,', len(drie) // 3, 'driehoeken')


if __name__ == '__main__':
    main()
