"""Stap 6: kleine bouwwerken uit de BGT -> data/omgeving/bouwwerken.bin: steigers, bruggetjes met leuning, beschoeiing, hekken en lantaarnpalen.
Wat het spel zelf al maakt (jachthavens, scoutingterrein, sluis) blijft weg."""
import gzip, json, math, os, sys
import numpy as np
from shapely import STRtree
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union
import pak, plek, raster as R

if plek.PLEK != 'plas':
    sys.path.insert(0, os.path.join(plek.WORTEL, 'tools', plek.PLEK))
from maak_gebouwen import Bak, eigen_bouw, STIJL, normaal

HOUT, BETON, STAAL = (112, 92, 70), (168, 164, 154), (58, 66, 62)
VAK = 400.0


def rd(q):
    return np.column_stack([q[:, 0] + plek.OORSPRONG[0], plek.OORSPRONG[1] - q[:, 1]])


class Bouw:
    def __init__(self):
        self.vak = {}
        self.rnd = np.random.default_rng(4)

    def bak(self, x, z):
        return self.vak.setdefault((math.floor(x / VAK), math.floor(z / VAK)), Bak())

    def blok(self, omtrek, onder, boven, kleur, hout=True):
        """Rechte plaat: omtrek (n, 2) in spelassen, hoogtes boven het water."""
        q = rd(np.asarray(omtrek, float))
        if Polygon(q).exterior.is_ccw is False:
            q = q[::-1]
        b = self.bak(*np.mean(omtrek, 0))
        k = np.array(kleur, float) * self.rnd.uniform(0.85, 1.12)
        k1 = [self.rnd.integers(256), 1, STIJL['schuur' if hout else 'hal'] * 16, 0]
        p = plek.PEIL_NAP
        for i in range(len(q)):
            a, c = q[i], q[(i + 1) % len(q)]
            if np.hypot(*(c - a)) < 0.02:
                continue
            r = np.array([[*a, onder + p], [*c, onder + p], [*c, boven + p], [*a, boven + p]])
            b.vlak([r], normaal(r)[0], lambda a_, t_, a=a: np.column_stack([a_ @ t_ % 64, a_[:, 2] - p + 1.0]), [0.0, 0.0], [*k, 0], k1)
        b.vlak([np.column_stack([q, np.full(len(q), boven + p)])], np.array([0, 0, 1.0]), lambda a_, t_: np.column_stack([a_[:, 1] % 64, a_[:, 0] % 64 + 1.0]), [0.0, 0.0], [*k, 0], k1)

    def balk(self, a, b, dik, onder, boven, kleur, hout=True):
        a, b = np.asarray(a, float), np.asarray(b, float)
        r = b - a
        l = np.hypot(*r)
        if l < 0.05:
            return
        n = np.array([-r[1], r[0]]) / l * dik / 2
        self.blok([a - n, b - n, b + n, a + n], onder, boven, kleur, hout)

    def paal(self, p, dik, onder, boven, kleur, hout=True):
        d = dik / 2
        self.blok([(p[0] - d, p[1] - d), (p[0] + d, p[1] - d), (p[0] + d, p[1] + d), (p[0] - d, p[1] + d)], onder, boven, kleur, hout)


def strepen(hoogte):
    """Wegmarkering: onderbroken streep midden op asfaltwegen met twee rijstroken. Loop van de weg uit OpenStreetMap (ODbL) of TOP10NL, breedte en midden uit de BGT."""
    banen = ('rijbaan lokale weg',)
    if plek.PLEK == 'plas':
        sys.path.insert(0, os.path.join(plek.WORTEL, 'tools', 'kaart'))
        from osm import ll_naar_spel
        lijnen = []
        for e in json.load(gzip.open(os.path.join(plek.WORTEL, 'tools', 'kaart', 'bron', 'osm_land.json.gz')))['elements']:
            t = e.get('tags', {})
            if t.get('highway') not in ('primary', 'secondary', 'tertiary', 'unclassified', 'residential') or len(e.get('geometry', [])) < 2 or t.get('tunnel'):
                continue
            if t.get('oneway') == 'yes' and int(t.get('lanes', '1') or 1) < 2:
                continue
            lijnen.append(LineString([ll_naar_spel(g['lat'], g['lon']) for g in e['geometry']]))
    else:
        import plaats
        lijnen = plaats.weglijnen()
        banen += ('rijbaan regionale weg', 'rijbaan autoweg')
    asfalt = [g for g, p in R.lees_bgt('wegdeel') if p.get('functie') in banen and p['fysiek_voorkomen'] == 'gesloten verharding']
    boom = STRtree(asfalt)
    uit = []
    for l in lijnen:
        for s in np.arange(1.0, l.length - 2.0, 4.0):
            punt = []
            for q in (s, s + 1.0):
                c = np.array(l.interpolate(q).coords[0])
                r = np.array(l.interpolate(min(q + 0.5, l.length)).coords[0]) - np.array(l.interpolate(q - 0.5).coords[0])
                n = np.array([-r[1], r[0]]) / max(np.hypot(*r), 1e-6)
                if max(abs(c)) > 1190:
                    break
                dwars = LineString([c - n * 9, c + n * 9])
                snee = unary_union([asfalt[k].intersection(dwars) for k in boom.query(dwars)]).buffer(0.02)
                snee = [g for g in getattr(snee, 'geoms', [snee]) if not g.is_empty and g.distance(Point(c)) < 1.0]
                if not snee:
                    break
                w = [np.dot(np.array(k) - c, n) for k in snee[0].exterior.coords]
                if not 5.0 < max(w) - min(w) < 9.5:      # smal, of een kruising
                    break
                punt.append(c + n * (max(w) + min(w)) / 2)
            if len(punt) == 2 and np.hypot(*(punt[1] - punt[0])) < 1.3:
                uit.append([*punt[0], hoogte(*punt[0]), *punt[1], hoogte(*punt[1])])
    return np.array(uit, '<f4').reshape(-1, 6)


def recht(q, diep=0):
    """Knipt een steiger met hoeken en vingers in stukken die bijna rechthoekig zijn."""
    q = q.buffer(0)
    if q.geom_type != 'Polygon':
        return [r for g in getattr(q, 'geoms', []) for r in recht(g, diep)]
    if q.area < 0.15:
        return []
    mr = q.minimum_rotated_rectangle
    if diep > 60 or q.area > 0.88 * mr.area:
        return [q]
    v = np.array(q.exterior.simplify(0.15).coords)[:-1, :2]
    if not q.exterior.is_ccw:
        v = v[::-1]
    best = None
    for i in range(len(v)):
        a, b, c = v[i - 1], v[i], v[(i + 1) % len(v)]
        e, f = b - a, c - b
        if e[0] * f[1] - e[1] * f[0] >= -1e-6:
            continue                                  # alleen inspringende hoeken
        for r in (b - a, b - c):
            r = r / max(np.hypot(*r), 1e-9)
            snee = LineString([b - r * 0.01, b + r * 400]).intersection(q)
            snee = min(getattr(snee, 'geoms', [snee]), key=lambda g: g.distance(Point(b)))
            if snee.length < 0.05:
                continue
            d = q.difference(snee.buffer(0.005, cap_style='square'))
            d = [g for g in getattr(d, 'geoms', [d]) if g.area > 0.05]
            if len(d) < 2:
                continue
            leeg = sum(g.minimum_rotated_rectangle.area - g.area for g in d) + 0.2 * snee.length
            if best is None or leeg < best[0]:
                best = (leeg, d)
    oud = mr.area - q.area
    if q.interiors or best is None or best[0] > 0.9 * oud + 0.5:      # ring of bocht: dwars doormidden
        m = np.array(mr.exterior.coords)[:4]
        if np.hypot(*(m[1] - m[0])) < np.hypot(*(m[2] - m[1])):
            m = np.roll(m, -1, 0)
        if np.hypot(*(m[1] - m[0])) < 1.5:
            return [q]
        h0, h1 = (m[0] + m[1]) / 2, (m[3] + m[2]) / 2
        best = (0, [Polygon([m[0], h0, h1, m[3]]).intersection(q), Polygon([h0, m[1], m[2], h1]).intersection(q)])
    return [r for g in best[1] for r in recht(g, diep + 1)]


def capsules(q, h, uit, breed=1.6):
    """Steigerstuk als stroken met ronde koppen: [ax, az, bx, bz, breedte, dekhoogte]."""
    m = np.array(q.minimum_rotated_rectangle.exterior.coords)[:4]
    e, f = m[1] - m[0], m[3] - m[0]
    if np.hypot(*e) < np.hypot(*f):
        e, f = f, e
    l, b = np.hypot(*e), np.hypot(*f)
    n = max(1, math.ceil(b / breed))
    s = b / n
    for i in range(n):
        w = m[0] + f * (i + 0.5) / n
        r = min(s * 0.5, l * 0.5)
        uit.append([round(float(t), 2) for t in (*(w + e / l * r), *(w + e / l * (l - r)), s, h)])


def main():
    s = R.plas_sdf(2400)
    sdf = lambda x, z: float(s[min(max(int(z + 1200), 0), 2399), min(max(int(x + 1200), 0), 2399)])
    land = R.vul(R.ahn('dtm_05m', plek.GROND)) - plek.PEIL_NAP
    dsm = R.ahn('dsm_05m', plek.GROND) - plek.PEIL_NAP
    hoogte = lambda x, z: float(land[min(max(int((z + 1200) * 2), 0), 4799), min(max(int((x + 1200) * 2), 0), 4799)])
    data = os.path.join(plek.WORTEL, 'data')
    if plek.PLEK == 'plas':
        poi = json.load(open(os.path.join(data, 'plas.json')))['poi']
        weg = [g.buffer(3) for g in eigen_bouw()] + [LineString(poi['sluis']['as']).buffer(45)]
        hv = json.load(open(os.path.join(data, 'havens.json')))
    else:
        import plaats
        weg, hv = plaats.EIGEN, {}
    pn = []

    def punten(o):
        if isinstance(o, dict):
            for v in o.values():
                punten(v)
        elif isinstance(o, list):
            if len(o) >= 2 and all(isinstance(q, (int, float)) for q in o[:2]) and abs(o[0]) > 100:
                pn.append(Point(o[0], o[1]))
            else:
                for v in o:
                    punten(v)
    punten(hv)
    haven = unary_union([p.buffer(9) for p in pn])
    vrij = lambda g: not any(g.intersects(w) for w in weg)
    b = Bouw()
    tel = {}
    botsen, lopen = [], []

    def rail(p0, p1, h):
        """Leuning: palen om de 1,8 m en twee liggers."""
        l = math.dist(p0, p1)
        n = max(1, round(l / 1.8))
        for i in range(n + 1):
            t = i / n
            b.paal((p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t), 0.09, h, h + 1.05, HOUT)
        b.balk(p0, p1, 0.07, h + 0.96, h + 1.06, HOUT)
        b.balk(p0, p1, 0.05, h + 0.48, h + 0.56, HOUT)

    for g, p in R.lees_bgt('kunstwerkdeel_vlak'):
        if p.get('type') != 'steiger' or not vrij(g) or g.intersects(haven):
            continue
        for q in getattr(g, 'geoms', [g]):
            v = np.array(q.exterior.simplify(0.1).coords)[:-1, :2]
            if len(v) < 3 or sdf(*q.representative_point().coords[0]) > 12:
                continue
            b.blok(v, 0.38, 0.55, HOUT)
            for r in recht(q):
                capsules(r, 0.55, botsen)
            e = q.exterior
            for d in np.arange(0, e.length, 3.5):
                c = e.interpolate(d)
                b.paal((c.x, c.y), 0.16, -1.6, 0.62, (84, 70, 56))
            tel['steigers'] = tel.get('steigers', 0) + 1
    for g, p in R.lees_bgt('overbruggingsdeel'):
        if p.get('type_overbruggingsdeel') != 'dek' or not vrij(g):
            continue
        for q in getattr(g, 'geoms', [g]):
            v = np.array(q.exterior.simplify(0.1).coords)[:-1, :2]
            x0, z0, x1, z1 = q.bounds
            if len(v) < 3 or max(abs(x0), abs(z0), abs(x1), abs(z1)) > 1195:
                continue
            a = dsm[int((z0 + 1200) * 2):int((z1 + 1200) * 2) + 1, int((x0 + 1200) * 2):int((x1 + 1200) * 2) + 1]
            a = a[~np.isnan(a)]
            rand = np.median([hoogte(c[0], c[1]) for c in v])
            h = float(np.clip(np.percentile(a, 35) if len(a) > 6 else rand, rand - 0.2, rand + 2.0)) + 0.04
            klein = q.area < 260
            b.blok(v, h - 0.32, h, HOUT if klein else BETON, klein)
            if klein:
                mr = np.array(q.minimum_rotated_rectangle.exterior.coords)[:4]
                l1, l2 = math.dist(mr[0], mr[1]), math.dist(mr[1], mr[2])
                zij = [(mr[0], mr[1]), (mr[3], mr[2])] if l1 > l2 else [(mr[1], mr[2]), (mr[0], mr[3])]
                if q.area > 0.7 * l1 * l2:
                    capsules(q, round(h, 2), lopen, 3.0)
                if max(l1, l2) > 3.0 and q.area > 0.7 * l1 * l2:
                    for c, d in zij:
                        rail(c, d, h)
            tel['bruggen'] = tel.get('bruggen', 0) + 1
    for g, p in R.lees_bgt('scheiding_lijn', 0):
        t = p.get('type')
        for q in getattr(g, 'geoms', [g]):
            if q.geom_type != 'LineString' or not vrij(q):
                continue
            v = np.array(q.simplify(0.15).coords)[:, :2]
            for c, d in zip(v[:-1], v[1:]):
                m = (c + d) / 2
                if max(abs(m)) > 1190:
                    continue
                af = sdf(*m)
                if t in ('walbescherming', 'damwand', 'kademuur') and abs(af) < 2.2:
                    b.balk(c, d, 0.14, -0.9, 0.30, (92, 78, 62))
                    l = math.dist(c, d)
                    for i in range(int(l / 2.4)):
                        e = c + (d - c) * (i + 0.5) * 2.4 / l
                        b.paal(e, 0.17, -0.9, 0.38, (80, 68, 56))
                    tel['beschoeiing m'] = tel.get('beschoeiing m', 0) + l
                elif t in ('hek', 'muur') and 0.5 < af < 130:
                    h = hoogte(*m)
                    if h < 0.15:
                        continue
                    if t == 'muur':
                        b.balk(c, d, 0.22, h - 0.3, h + 0.9, (128, 84, 66), False)
                    else:
                        l = math.dist(c, d)
                        for y in (0.35, 0.68, 1.0):
                            b.balk(c, d, 0.04, h + y - 0.03, h + y + 0.03, STAAL, False)
                        for i in range(max(2, int(l / 2.5) + 1)):
                            e = c + (d - c) * i / max(1, int(l / 2.5) if int(l / 2.5) >= 1 else 1)
                            b.paal(e, 0.06, h - 0.1, h + 1.08, STAAL, False)
                    tel[t + ' m'] = tel.get(t + ' m', 0) + math.dist(c, d)
    json.dump(dict(bron='BGT (CC0)', steigers=botsen, bruggen=lopen), open(os.path.join(plek.UIT, 'steigers.json'), 'w'), separators=(',', ':'))
    print(len(botsen), 'stroken steiger,', len(lopen), 'bruggen om over te lopen')
    lamp = []
    for naam in ('paal', 'straatmeubilair'):
        for g, p in R.lees_bgt(naam):
            if p.get('plus_type') in ('lichtmast', 'lichtpunt') and max(abs(g.x), abs(g.y)) < 1195 and vrij(g) and sdf(g.x, g.y) > 0.3:
                a = dsm[max(int((g.y + 1200) * 2) - 1, 0):int((g.y + 1200) * 2) + 2, max(int((g.x + 1200) * 2) - 1, 0):int((g.x + 1200) * 2) + 2]
                h = float(np.nanmax(a)) - hoogte(g.x, g.y) if np.any(~np.isnan(a)) else 0.0
                lamp.append([g.x, max(hoogte(g.x, g.y), 0.15), g.y, h if 3.5 < h < 11 else 5.0])
    delen = [dict(b_.deel((i + 0.5) * VAK, (j + 0.5) * VAK, 0), soort='vast') for (i, j), b_ in sorted(b.vak.items())]
    delen.append(dict(soort='lampen', pos=np.array(lamp, '<f4')))
    st = strepen(hoogte)
    print(len(st), 'wegstrepen')
    delen.append(dict(soort='strepen', lijn=st))
    n = pak.schrijf(os.path.join(plek.UIT, 'bouwwerken.bin'), dict(bron='BGT (CC0), ' + ('OpenStreetMap (ODbL)' if plek.PLEK == 'plas' else 'TOP10NL (CC BY 4.0)')), delen)
    print({k: round(v) for k, v in tel.items()}, len(lamp), 'lantaarns', sum(len(d['idx']) for d in delen if 'idx' in d) // 3000, 'k driehoeken', n // 1024, 'kB')


if __name__ == '__main__':
    main()
