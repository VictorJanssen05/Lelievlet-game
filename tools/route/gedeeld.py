"""Hulpjes voor de vaarroute: rasters over het hele gebied, waterpeil en de vorm van het water."""
import json, os
import numpy as np, shapely, tifffile
from PIL import Image, ImageDraw
from shapely import STRtree
from shapely.geometry import shape, Point, LineString, box
from shapely.ops import unary_union, substring
import lijn, plek
import raster as R
from sluis_peil import PEIL
from lijn import CACHE, VAK, X0, Z0, X1, Z1, ROUTE_SPEL

plek.CACHE = CACHE          # raster.lees_bgt leest dan onze BGT


def vak_vlak(rand=0.0):
    return unary_union([box(x - rand, z - rand, x + VAK + rand, z + VAK + rand) for x, z in (lijn.hoek(*v) for v in lijn.vakken())])


# ------------------------------------------------------------------ peil
_S = {n: ROUTE_SPEL.project(Point(lijn.spel(p))) for n, p in (('oost', (91549, 439308)), ('west', (91473, 439263)))}
_NAAD = min(s for s in np.arange(0, 2000, 5.0) if ROUTE_SPEL.interpolate(s).x < -1200.0)      # hier begint de kaart van de route


def peil(x, z):
    """m NAP van het water bij (x, z) (rijen): Boezem of Schie, met de overgang in de Bergsluis. Bij de naad 5 cm lager, want de kaart
    van de plas rekent met NAP -2,40 en de Boezem ligt in het spel 1,35 m boven de plas."""
    s = shapely.line_locate_point(ROUTE_SPEL, shapely.points(x, z))
    return np.interp(s, [_NAAD, _NAAD + 150.0, _S['oost'], _S['west']], [lijn.PEIL_PLAS + PEIL[1], lijn.PEIL_ROTTE, lijn.PEIL_ROTTE, lijn.PEIL_SCHIE])


def hoog(x, z):
    """m van dat water boven de plas (de hoogte in het spel)"""
    s = shapely.line_locate_point(ROUTE_SPEL, shapely.points(x, z))
    return np.interp(s, [_S['oost'], _S['west']], PEIL[1:])


# ------------------------------------------------------------------ AHN en luchtfoto
class Raster:
    """AHN over een rechthoek in spelassen, 0,5 m, m NAP (nan = niets gemeten); buiten de tegels nan."""
    def __init__(self, soort, x0, z0, x1, z1):
        self.x0, self.z0 = x0, z0
        self.a = np.full((int(round((z1 - z0) * 2)), int(round((x1 - x0) * 2))), np.nan, np.float32)
        ox, oy = plek.OORSPRONG
        for a in range(int((x0 + ox) // 500), int((x1 + ox) // 500) + 1):
            for b in range(int((oy - z1) // 500), int((oy - z0) // 500) + 1):
                p = os.path.join(CACHE, soort, '%d_%d.tif' % (a * 500, b * 500))
                if not os.path.exists(p):
                    continue
                t = tifffile.imread(p).astype(np.float32)
                t[t > 1e5] = np.nan
                c, r = int(round((a * 500 - ox - x0) * 2)), int(round((oy - (b + 1) * 500 - z0) * 2))
                n, m = self.a.shape
                r0, c0, r1, c1 = max(r, 0), max(c, 0), min(r + 1000, n), min(c + 1000, m)
                if r1 > r0 and c1 > c0:
                    self.a[r0:r1, c0:c1] = t[r0 - r:r1 - r, c0 - c:c1 - c]

    def lees(self, x, z):
        r = np.clip(((np.asarray(z) - self.z0) * 2).astype(int), 0, self.a.shape[0] - 1)
        c = np.clip(((np.asarray(x) - self.x0) * 2).astype(int), 0, self.a.shape[1] - 1)
        return self.a[r, c]


def foto(x0, z0, x1, z1):
    """Luchtfoto, 1 pixel per meter"""
    ox, oy = plek.OORSPRONG
    uit = Image.new('RGB', (int(x1 - x0), int(z1 - z0)), (110, 110, 100))
    for a in range(int((x0 + ox) // 500), int((x1 + ox) // 500) + 1):
        for b in range(int((oy - z1) // 500), int((oy - z0) // 500) + 1):
            p = os.path.join(CACHE, 'foto', '%d_%d.jpg' % (a * 500, b * 500))
            if os.path.exists(p):
                uit.paste(Image.open(p).resize((500, 500), Image.LANCZOS), (int(a * 500 - ox - x0), int(oy - (b + 1) * 500 - z0)))
    return uit


# ------------------------------------------------------------------ water
def delen(g):
    return [p for p in getattr(g, 'geoms', [g]) if not p.is_empty]


def water():
    """Het vaarwater als één vlak: BGT-water dat aan de route vastzit, met de stukken onder bruggen en sluisdeuren dichtgemaakt."""
    zone = ROUTE_SPEL.buffer(700)
    w = [g.buffer(0) for g, _ in R.lees_bgt('waterdeel') if g.intersects(zone)]
    W = unary_union(w)
    # onder viaducten en sluisdeuren tekent de BGT geen water: vul op met de omhulling van de oevers aan beide kanten
    for _ in range(3):
        gat = [g for g in delen(ROUTE_SPEL.difference(W)) if g.length > 0.01]
        if not gat:
            break
        extra = []
        for g in gat:
            m = g.interpolate(0.5, normalized=True)
            nabij = [p for p in delen(W.intersection(m.buffer(g.length / 2 + 6.0))) if p.area > 1.0]
            nabij = [p for p in nabij if p.distance(g) < 1.0]
            extra.append(unary_union(nabij + [g.buffer(0.5)]).convex_hull)
        W = unary_union([W] + extra)
    # smalle naden tussen kaartvlakken
    W = W.buffer(0.4).buffer(-0.4)
    return max(delen(W), key=lambda p: p.intersection(ROUTE_SPEL).length)


class Oever:
    """Afstand tot de waterlijn, + op het land"""
    def __init__(self, W, zone):
        self.W = W
        rand = W.boundary.intersection(zone.buffer(80))
        s = []
        for l in delen(rand):
            c = np.array(l.coords)
            s += [LineString(c[k:k + 2]) for k in range(len(c) - 1)]
        self.boom = STRtree(s)
        shapely.prepare(W)

    def sdf(self, x, z):
        p = shapely.points(np.ravel(x), np.ravel(z))
        i, d = self.boom.query_nearest(p, return_distance=True, all_matches=False)
        uit = np.full(len(p), 60.0)
        uit[i[0]] = d
        return np.where(shapely.contains_xy(self.W, np.ravel(x), np.ravel(z)), -uit, uit).reshape(np.shape(x))
