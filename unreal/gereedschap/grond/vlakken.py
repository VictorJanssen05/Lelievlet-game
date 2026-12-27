"""De gemeentekaart (BGT, CC0) als vlakken met een materiaal: de kaart dekt elke meter grond precies een keer."""
import numpy as np
import shapely

import plek
import raster as R

HALF = plek.GROND
# Zachte grond loopt in elkaar over (masker.py). De rest heeft een harde rand en ligt in de richting van zijn eigen vlak.
ZACHT = 'natuur'
RICHTING = ('klinkers', 'stoep', 'parkeren', 'plein')      # stenen: elk vlak apart, want hun naden lopen met de weg mee


def _kaal(p):
    if p.get('plus_fysiek_voorkomen') == 'kunststof':
        return 'kunststof'
    return {'gesloten verharding': 'plein', 'open verharding': 'plein'}.get(p['fysiek_voorkomen'], ZACHT)


def _weg(p):
    f, v = p.get('functie') or '', p['fysiek_voorkomen']
    if v in ('half verhard', 'onverhard') or f in ('ruiterpad', 'spoorbaan'):
        return ZACHT
    if f == 'fietspad':
        return 'fietspad'
    if v != 'open verharding':
        return 'asfalt'
    return 'parkeren' if f == 'parkeervlak' else 'stoep' if f.startswith('voetpad') else 'klinkers'


def _berm(p):
    return {'open verharding': 'stoep', 'gesloten verharding': 'asfalt'}.get(p['fysiek_voorkomen'], ZACHT)


LAGEN = {'onbegroeidterreindeel': _kaal, 'begroeidterreindeel': lambda p: ZACHT, 'ondersteunendwegdeel': _berm, 'ondersteunendwaterdeel': lambda p: ZACHT,
         'wegdeel': _weg, 'pand': lambda p: ZACHT, 'waterdeel': lambda p: 'water'}


def vlakken(sdf):
    """{materiaal: vlakken}; water van de plas zelf heet 'bodem'. sdf(punten): afstand tot de oever volgens het spel."""
    g, soort = [], []
    for laag, kies in LAGEN.items():
        for v, p in R.lees_bgt(laag, None if laag == 'pand' else 0):
            g.append(v)
            soort.append(kies(p))
    g = shapely.coverage_simplify(np.array(g), 0.04)
    g = shapely.intersection(g, shapely.box(-HALF, -HALF, HALF, HALF))
    soort = np.array(soort, object)
    goed = shapely.area(g) > 0.01
    g, soort = g[goed], soort[goed]
    for i in np.nonzero(soort == 'water')[0]:
        x = shapely.get_coordinates(shapely.point_on_surface(shapely.get_parts(shapely.segmentize(g[i], 50.0))))
        if g[i].area > 1.0 and np.min(sdf(x)) < -1.0:
            soort[i] = 'bodem'
    uit = {}
    for s in sorted(set(soort)):
        v = shapely.get_parts(g[soort == s])
        v = v[shapely.get_type_id(v) == 3]
        uit[s] = v if s in RICHTING else shapely.get_parts(shapely.union_all(v, grid_size=0.001))
    gat = shapely.box(-HALF, -HALF, HALF, HALF).difference(shapely.union_all(np.concatenate(list(uit.values())), grid_size=0.001))
    uit[ZACHT] = shapely.get_parts(shapely.union_all(np.append(uit[ZACHT], gat), grid_size=0.001))
    return {s: v[(shapely.get_type_id(v) == 3) & (shapely.area(v) > 0.01)] for s, v in uit.items()}


def hoek(v):
    """Richting van de langste kant van een vlak (rad), voor het leggen van de stenen."""
    c = shapely.get_coordinates(shapely.minimum_rotated_rectangle(v))
    if len(c) < 4:
        return 0.0
    d = np.diff(c[:3], axis=0)
    d = d[np.argmax(np.hypot(*d.T))]
    return float(np.arctan2(d[1], d[0]))
