"""Steigers rechtzetten: haakse hoeken echt haaks, en ingemeten omtrekken zonder knikjes in rechte stukken."""
import math
import numpy as np
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import nearest_points, split

HAAKS = 5.0      # graden: minder scheef dan dit was haaks of evenwijdig bedoeld


def _draai(v, h):
    c, s = math.cos(h), math.sin(h)
    return np.array([c * v[0] - s * v[1], s * v[0] + c * v[1]])


def zet_haaks(groep):
    """Elk stuk komt haaks op, of evenwijdig aan, het langere stuk waar het aan vastzit. Het draait om de plek waar ze elkaar raken."""
    klaar = []
    for s in sorted(groep, key=lambda q: -q.lang * (q.breed > 1.0) - q.lang * 1e-3):
        lijn = LineString([s.a, s.b])
        raakt = [k for k in klaar if lijn.distance(LineString([k.a, k.b])) < (k.breed + s.breed) / 2 + 0.3 and k.breed >= s.breed * 0.6]
        if raakt:
            k = min(raakt, key=lambda q: lijn.distance(LineString([q.a, q.b])))
            e, f = k.b - k.a, s.b - s.a
            scheef = (math.degrees(math.atan2(f[1], f[0]) - math.atan2(e[1], e[0])) + 45) % 90 - 45
            if 1e-6 < abs(scheef) < HAAKS:
                as_ = LineString([k.a, k.b])
                om = np.array(min((Point(p) for p in (s.a, s.b, (s.a + s.b) / 2)), key=as_.distance).coords[0])
                s.a, s.b = (om + _draai(p - om, -math.radians(scheef)) for p in (s.a, s.b))
        klaar.append(s)


def omtrek_recht(ringen):
    """Ingemeten omtrek, eerst de buitenkant en dan de gaten."""
    q = _ring_recht(ringen[0])
    for r in ringen[1:]:
        q = q.difference(_ring_recht(r))
    return q


def _ring_recht(p):
    """Haast evenwijdige randen worden evenwijdig, schuine hoekjes en knikjes gaan eruit."""
    q0 = Polygon(p).buffer(0)
    q = q0.simplify(0.25)
    if q.geom_type != 'Polygon' or q.area < 1.0:
        return q0
    v = np.array(q.exterior.coords)[:-1]
    e = np.roll(v, -1, 0) - v
    lang = np.hypot(*e.T)
    hoek = np.degrees(np.arctan2(e[:, 1], e[:, 0]))
    z = (lang ** 2 * np.exp(4j * np.radians(hoek))).sum()
    as_ = math.degrees(np.angle(z)) / 4
    lijnen = []      # (punt, richting)
    for i in range(len(v)):
        af = (hoek[i] - as_ + 45) % 90 - 45
        if abs(af) > 12 and lang[i] < 1.0:
            continue      # afgesneden hoekje
        h = math.radians(hoek[i] - af if abs(af) < HAAKS else hoek[i])
        r, m = np.array([math.cos(h), math.sin(h)]), v[i] + e[i] / 2
        if lijnen and abs(np.cross(np.append(r, 0), np.append(lijnen[-1][1], 0))[2]) < 0.02 and r @ lijnen[-1][1] > 0:
            n = np.array([-r[1], r[0]])
            if abs((m - lijnen[-1][0]) @ n) < 0.4:      # zelfde rand, met een knikje
                if lang[i] > lijnen[-1][2]:
                    lijnen[-1] = (m, r, lang[i])
                continue
            mid = (v[i] + v[i - 1]) / 2
            lijnen.append((mid, n, 0.0))
        lijnen.append((m, r, lang[i]))
    uit = []
    for i in range(len(lijnen)):
        (p0, r0, _), (p1, r1, _) = lijnen[i - 1], lijnen[i]
        d = r0[0] * r1[1] - r0[1] * r1[0]
        if abs(d) < 0.02:
            return q0.simplify(0.1)
        t = ((p1 - p0)[0] * r1[1] - (p1 - p0)[1] * r1[0]) / d
        uit.append(p0 + r0 * t)
    if len(uit) < 3:
        return q0.simplify(0.1)
    r = Polygon(uit)
    if not r.is_valid or r.intersection(q0).area < 0.9 * r.union(q0).area or r.hausdorff_distance(q0) > 1.2:
        return q0.simplify(0.1)
    return r


def stukken(q, diep=0):
    """Knipt een steiger met hoeken en vingers in rechte stukken, zodat de planken overal dwars liggen."""
    if q.geom_type != 'Polygon':
        return [r for g in getattr(q, 'geoms', []) for r in stukken(g, diep)]
    if q.area < 0.05:
        return []
    if q.interiors:      # een rondje: dwars door het gat, van buitenkant naar buitenkant
        a, b = (np.array(p.coords[0]) for p in nearest_points(q.exterior, q.interiors[0]))
        r = (b - a) / math.dist(a, b)
        return [w for g in split(q, LineString([a - r * 0.01, a + r * 400])).geoms for w in stukken(g, diep + 1)]
    doos = q.minimum_rotated_rectangle
    v = np.array(q.exterior.coords)[:-1]
    if not q.exterior.is_ccw:
        v = v[::-1]
    if diep > 60 or q.area > 0.93 * doos.area:
        return [q]
    best = None
    for i in range(len(v)):
        a, b, c = v[i - 1], v[i], v[(i + 1) % len(v)]
        e, f = b - a, c - b
        if e[0] * f[1] - e[1] * f[0] >= -1e-6 * np.hypot(*e) * np.hypot(*f):
            continue      # alleen inspringende hoeken
        kan = [b + (b - a) / np.hypot(*e) * 400, b + (b - c) / np.hypot(*f) * 400]
        kan += [w for w in v if 0.05 < math.dist(w, b) < 8]      # naar een andere hoek: de verstekken in een bocht
        for w in kan:
            r = (w - b) / math.dist(w, b)
            snee = LineString([b - r * 1e-3, b + r * 400]).intersection(q)
            snee = min(getattr(snee, 'geoms', [snee]), key=lambda g: g.distance(Point(b)))
            if snee.length < 0.05:
                continue
            d = [g for g in _deel(q, snee) if g.area > 0.02]
            if len(d) < 2:
                continue
            leeg = sum(g.minimum_rotated_rectangle.area - g.area for g in d) + 0.25 * snee.length
            if best is None or leeg < best[0]:
                best = (leeg, d)
    if best is None or best[0] > doos.area - q.area + 0.5:
        return [q]
    return [r for g in best[1] for r in stukken(g, diep + 1)]


def _deel(q, snee):
    c = np.array(snee.coords)
    r = (c[-1] - c[0]) / snee.length * 0.01
    return list(split(q, LineString([c[0] - r, c[-1] + r])).geoms)
