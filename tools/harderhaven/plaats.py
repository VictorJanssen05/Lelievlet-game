"""Wat het spel in Harderhaven zelf bouwt; tools/omgeving laat dat weg."""
import json, os
import numpy as np, shapely
from shapely.geometry import LineString, Polygon, shape
import plek

EIGEN = [
    Polygon([(-700, 130), (-650, 130), (-540, 225), (-540, 270), (-590, 270), (-700, 175)]),                 # Harderbrug
    LineString([(-330, 425), (-125, 550), (130, 715)]).buffer(24, cap_style='flat'),                         # tunnelbak, aquaduct en fietsviaduct
    Polygon([(-430, -425), (-355, -470), (-312, -425), (-318, -385), (-400, -350)]),                         # steigers van de zeilschool
]


def weglijnen():
    """Hartlijnen van wegen met twee rijstroken (TOP10NL)"""
    uit = []
    for f in json.load(open(os.path.join(plek.CACHE, 'rws', 'wegdeel_hartlijn.json'))):
        p = f['properties']
        if 'autoverkeer' not in str(p.get('hoofdverkeersgebruik')) and 'snelverkeer' not in str(p.get('hoofdverkeersgebruik')):
            continue
        g = shapely.transform(shape(f['geometry']), lambda q: np.column_stack(plek.naar_spel(q[:, 0], q[:, 1])))
        uit += [q for q in getattr(g, 'geoms', [g]) if q.geom_type == 'LineString' and q.length > 5]
    return uit
