"""Gebouwen rond de haven van de zeilschool -> data/harderhaven/haven.json: hun omtrek (BAG/BGT) om niet doorheen te lopen."""
import json, os, sys
from shapely.geometry import Point
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'omgeving'))
import plek, raster as R

MIDDEN = Point(-400, -420)
STRAAL = 420.0      # m lopen vanaf de steiger

uit = []
for g, p in R.lees_bgt('pand'):
    if g.distance(MIDDEN) > STRAAL or g.area < 4:
        continue
    for q in getattr(g, 'geoms', [g]):
        uit.append([round(v, 2) for x, z, *_ in q.simplify(0.15).exterior.coords[:-1] for v in (x, z)])
json.dump({'bron': 'BGT panden (CC0)', 'panden': uit}, open(os.path.join(plek.UIT, 'haven.json'), 'w'), separators=(',', ':'))
print(len(uit), 'panden')
