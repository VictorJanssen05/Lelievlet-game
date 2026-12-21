"""Hulpjes voor OpenStreetMap-gegevens (Overpass-JSON met `out geom`) -> shapely-vormen in spelcoördinaten.

Spelassen: +X = oost, +Z = zuid (meter). Oorsprong = ORIGIN_RD (Rijksdriehoek, EPSG:28992).
"""
import gzip, json, os
import numpy as np
from pyproj import Transformer
from shapely.geometry import LineString, Polygon, MultiPolygon, Point
from shapely.ops import polygonize, unary_union, linemerge

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, 'bron')

# Oorsprong van de spelwereld in RD: het zwaartepunt van de plas (OSM-relatie 1825553). Daar viel ook
# het midden van de oude kaart (uit een schermafbeelding), dus parkoersen schuiven zo weinig mogelijk.
ORIGIN_RD = (95044.0, 438938.0)

_WGS2RD = Transformer.from_crs(4326, 28992, always_xy=True)


def lees_osm(naam):
    pad = os.path.join(BRON, naam)
    op = gzip.open if pad.endswith('.gz') else open
    with op(pad, 'rt', encoding='utf8') as f:
        return json.load(f)['elements']


def rd_naar_spel(x, y):
    """RD (x oost, y noord) -> spel (x oost, z zuid)."""
    return np.asarray(x) - ORIGIN_RD[0], -(np.asarray(y) - ORIGIN_RD[1])


def ll_naar_spel(lat, lon):
    x, y = _WGS2RD.transform(lon, lat)
    return rd_naar_spel(x, y)


def _pts(geom):
    lat = np.array([p['lat'] for p in geom])
    lon = np.array([p['lon'] for p in geom])
    x, z = ll_naar_spel(lat, lon)
    return list(zip(x.tolist(), z.tolist()))


def lijn(e):
    """Een way als LineString in spelcoördinaten."""
    p = _pts(e['geometry'])
    return LineString(p) if len(p) >= 2 else None


def vlak(e):
    """Een way of multipolygon-relatie als (Multi)Polygon in spelcoördinaten (None als het niet sluit)."""
    if e['type'] == 'way':
        p = _pts(e.get('geometry', []))
        if len(p) < 4 or p[0] != p[-1]:
            return None
        g = Polygon(p)
        return g if g.is_valid else g.buffer(0)
    buiten, binnen = [], []
    for m in e.get('members', []):
        if m['type'] != 'way' or 'geometry' not in m:
            continue
        ls = LineString(_pts(m['geometry']))
        (binnen if m.get('role') == 'inner' else buiten).append(ls)
    if not buiten:
        return None
    b = unary_union(list(polygonize(linemerge(buiten) if len(buiten) > 1 else buiten)))
    if binnen:
        b = b.difference(unary_union(list(polygonize(linemerge(binnen) if len(binnen) > 1 else binnen))))
    return b if not b.is_empty else None


def punt(e):
    if e['type'] == 'node':
        x, z = ll_naar_spel(e['lat'], e['lon'])
        return Point(float(x), float(z))
    if 'center' in e:
        x, z = ll_naar_spel(e['center']['lat'], e['center']['lon'])
        return Point(float(x), float(z))
    g = vlak(e) or lijn(e)
    return g.centroid if g is not None else None
