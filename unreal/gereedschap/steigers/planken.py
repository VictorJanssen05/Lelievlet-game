"""Maakt van rechte stukken steiger echt timmerwerk: losse planken dwars op de looprichting, balken eronder en ronde palen.

uv 0 = meters op de foto van het hout (dwars op de nerf, langs de nerf), met voor elke plank een andere plek op de foto.
uv 1 = (eigen getal van 0 tot 1 voor de tint, soort: 0 dek, 1 balk, 2 paal); zie Python/plas/steigers.py.
"""
import math
import numpy as np
from shapely.geometry import LineString, Point, Polygon, box
from shapely import affinity

PLANK, KIER, DIK = 0.145, 0.010, 0.045      # m
LANGST = 3.6                                 # m, daarna een naad
RAND, RANDHOOG = 0.07, 0.19                  # balk langs de rand
FOTO = 0.85                                  # m die een foto beslaat


class Hout:
    def __init__(self, zaad=95):
        self.p, self.n, self.u, self.w, self.f, self.tel = [], [], [], [], [], 0
        self.r = np.random.default_rng(zaad)
        self.planken = self.palen = 0

    def _vlak(self, p, n, u, w):
        """Bol vlak, tegen de klok in gezien vanaf de kant waar n heen wijst."""
        k = len(p)
        (ax, ay, az), (bx, by, bz), m = (p[1] - p[0]).tolist(), (p[2] - p[0]).tolist(), n[0].tolist()
        if (ay * bz - az * by) * m[0] + (az * bx - ax * bz) * m[1] + (ax * by - ay * bx) * m[2] < 0:
            p, n, u = p[::-1], n[::-1], u[::-1]
        self.p.append(p)
        self.n.append(n)
        self.u.append(u)
        self.w.append(np.tile(w, (k, 1)))
        self.f.append(np.array([[0, i, i + 1] for i in range(1, k - 1)]) + self.tel)
        self.tel += k

    def prisma(self, om, onder, boven, nerf, soort, bodem=False, dicht=False):
        """Rechtopstaande plaat met omtrek om (n, 2). nerf: richting van het hout (x, z). dicht: de lange kanten liggen in een kier en gaan niet mee."""
        w, o = (self.r.random(), soort), self.r.random(2) * 7
        nerf = np.asarray(nerf, float)
        dw = np.array([-nerf[1], nerf[0]])
        c = om.mean(0)
        uv = lambda q, y: np.column_stack([(q - c) @ dw + y, (q - c) @ nerf]) / FOTO + o
        n = len(om)
        for y, op in ((boven, 1.0), (onder, -1.0))[:2 if bodem else 1]:
            self._vlak(np.column_stack([om[:, 0], np.full(n, y), om[:, 1]]), np.tile([0, op, 0], (n, 1)), uv(om, 0.0), w)
        for i in range(n):
            a, b = om[i], om[(i + 1) % n]
            l = math.dist(a, b)
            if l < 1e-4 or dicht and abs((b - a) @ nerf) > 0.9 * l:
                continue
            nn = np.array([b[1] - a[1], 0, a[0] - b[0]]) / l
            if nn[[0, 2]] @ ((a + b) / 2 - c) < 0:
                nn = -nn
            q = np.array([a, b, b, a])
            y = np.array([onder, onder, boven, boven])
            self._vlak(np.column_stack([q[:, 0], y, q[:, 1]]), np.tile(nn, (4, 1)), uv(q, y - boven), w)

    def balk(self, a, b, breed, onder, boven):
        a, b = np.asarray(a, float), np.asarray(b, float)
        l = math.dist(a, b)
        if l < 0.05:
            return
        e = (b - a) / l
        n = np.array([-e[1], e[0]]) * breed / 2
        self.prisma(np.array([a - n, b - n, b + n, a + n]), onder, boven, e, 1.0, True)

    def paal(self, p, straal, onder, boven, hoeken=16):
        """Ronde paal met een afgeschuinde kop."""
        w, o = (self.r.random(), 2.0), self.r.random(2) * 7
        h = np.arange(hoeken + 1) / hoeken * 2 * math.pi
        rond, k = np.column_stack([np.cos(h), np.sin(h)]), hoeken + 1
        for ring in (((onder, straal, 0.0), (boven - 0.025, straal, 0.0)), ((boven - 0.025, straal, 0.7), (boven, straal - 0.025, 0.7))):
            for y, r, op in ring:
                self.p.append(np.column_stack([rond[:, 0] * r + p[0], np.full(k, y), rond[:, 1] * r + p[1]]))
                self.n.append(np.column_stack([rond[:, 0] * math.sqrt(1 - op * op), np.full(k, op), rond[:, 1] * math.sqrt(1 - op * op)]))
                self.u.append(np.column_stack([h * straal, np.full(k, y)]) / FOTO + o)
                self.w.append(np.tile(w, (k, 1)))
            i = np.arange(hoeken)[:, None]
            self.f.append(np.concatenate([i + [0, k, 1], i + [1, k, k + 1]]).reshape(-1, 3) + self.tel)
            self.tel += 2 * k
        kop = rond[:-1] * (straal - 0.025) + p
        self._vlak(np.column_stack([kop[:, 0], np.full(hoeken, boven), kop[:, 1]]), np.tile([0, 1.0, 0], (hoeken, 1)), (kop - p) / FOTO + o, w)
        self.palen += 1

    def dek(self, stuk, top, langs=None):
        """Planken op een recht stuk (Polygon). langs: looprichting, anders de lange kant."""
        d = np.array(stuk.minimum_rotated_rectangle.exterior.coords)
        e = max((d[1] - d[0], d[2] - d[1]), key=lambda q: np.hypot(*q)) if langs is None else np.asarray(langs, float)
        e = e / np.hypot(*e)
        h = math.degrees(math.atan2(e[1], e[0]))
        q = affinity.rotate(stuk, -h, origin=(0, 0))
        x0, z0, x1, z1 = q.bounds
        n = max(1, round((x1 - x0) / (PLANK + KIER)))
        stap = (x1 - x0) / n      # precies passend, dus geen smal reststuk aan het eind
        rijen = max(1, math.ceil((z1 - z0) / LANGST))
        recht = q.area > 0.999 * (x1 - x0) * (z1 - z0)
        c, s = e
        for i in range(n):
            a, b = x0 + i * stap + KIER / 2, x0 + (i + 1) * stap - KIER / 2
            hoog = top - self.r.random() * 0.004      # nooit helemaal vlak
            for k in range(rijen):
                l0, l1 = z0 + (z1 - z0) * k / rijen, z0 + (z1 - z0) * (k + 1) / rijen
                p = box(a, l0 + (KIER / 4 if k else 0), b, l1 - (KIER / 4 if k < rijen - 1 else 0))
                p = p if recht else p.intersection(q)
                for g in getattr(p, 'geoms', [p]):
                    if g.geom_type != 'Polygon' or g.area < 0.002:
                        continue
                    v = np.array(g.exterior.coords)[:-1]
                    self.prisma(v @ np.array([[c, s], [-s, c]]), top - DIK, hoog, (-s, c), 0.0, dicht=0 < i < n - 1)
                    self.planken += 1
        # draagbalken in de lengte, onder de kieren
        m = max(1, math.ceil((z1 - z0) / 0.9))
        for k in range(1, m):
            z = z0 + (z1 - z0) * k / m
            for g in _lijnen(LineString([(x0 + 0.05, z), (x1 - 0.05, z)]).intersection(q.buffer(-0.02))):
                v = np.array(g.coords) @ np.array([[c, s], [-s, c]])
                self.balk(v[0], v[-1], 0.07, top - DIK - 0.15, top - DIK)

    def rand(self, omtrek, top):
        """Balk langs de hele buitenrand, net onder de planken en iets naar binnen."""
        for r in _ringen(omtrek.buffer(-RAND / 2 - 0.015, join_style='mitre')):
            v = np.array(r.coords)
            for a, b in zip(v, v[1:]):
                l = math.dist(a, b)
                if l > 0.1:
                    e = (b - a) / l * RAND / 2      # de hoeken sluiten
                    self.balk(a - e, b + e, RAND, top - DIK - RANDHOOG, top - DIK)

    def palen_langs(self, omtrek, top, straal, om, boven):
        """Palen tegen de buitenkant, gelijk verdeeld over elke rechte rand en op even hoogte."""
        buiten = omtrek.buffer(straal + 0.01, join_style='mitre')
        staat = []
        for r in _ringen(buiten):
            v = np.array(r.coords)
            for a, b in zip(v, v[1:]):
                l = math.dist(a, b)
                in_ = straal * 2 + 0.05      # niet op de punt van de hoek
                if l < 1.2:
                    continue
                n = max(1, round((l - 2 * in_) / om))
                for t in np.linspace(in_, l - in_, n + 1):
                    p = a + (b - a) / l * t
                    if omtrek.distance(Point(p)) > straal * 0.9 and all(math.dist(p, q) > 0.6 for q in staat):
                        staat.append(p)
                        self.paal(p, straal, -2.6, top + boven)
        return staat

    def deel(self, naam):
        p, n, u, w = (np.concatenate(q) for q in (self.p, self.n, self.u, self.w))
        return naam, p, n, u, np.concatenate(self.f), w


def _lijnen(g):
    return [q for q in getattr(g, 'geoms', [g]) if q.geom_type == 'LineString' and q.length > 0.1]


def _ringen(g):
    return [r for q in getattr(g, 'geoms', [g]) if q.geom_type == 'Polygon' for r in (q.exterior, *q.interiors)]


def rechthoek(s, langer=0.0):
    """Omtrek van een Steiger uit bronnen.py."""
    e = (s.b - s.a) / s.lang
    n = np.array([-e[1], e[0]]) * s.breed / 2
    return Polygon([s.a - n, s.b - n, s.b + n, s.a + n])
