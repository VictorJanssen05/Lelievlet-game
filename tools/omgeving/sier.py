"""Losse onderdelen voor de huizen die je vanaf het water echt ziet -> data/omgeving/sier.bin.
Kozijnen, deuren en luiken (één model per soort, scripts/world/omgeving/sier.gd) en balken: goten, windveren, nokpannen, daklijsten, banden, regenpijpen, balkons."""
import math, os
import numpy as np
from shapely.geometry import Polygon, Point, box
import pak, plek

VAK = 250.0
SCHUIF, BREED, HOOG, DEUR, TERRAS, KLEIN, NEGEN = range(7)
WIT, CREME, ZINK, GROEN, ROET, BETON = (226, 224, 214), (206, 196, 172), (128, 134, 138), (26, 58, 42), (48, 46, 46), (170, 167, 158)
#        soort, vakbreedte, breedte, hoogte, borstwering, verdieping
MAAT = {'herenhuis': (SCHUIF, 1.95, 1.05, 1.85, 0.75, 3.2), 'wederopbouw': (BREED, 2.9, 1.95, 1.4, 0.9, 2.8), 'nieuwbouw': (BREED, 2.6, 1.6, 1.35, 0.9, 2.8),
        'modern': (HOOG, 2.9, 1.7, 2.1, 0.3, 2.95), 'toren': (BREED, 3.1, 2.2, 1.5, 0.85, 2.85), 'hal': (BREED, 4.5, 2.6, 1.3, 1.4, 4.0)}


class Sier:
    def __init__(self, sdf):
        self.sdf, self.vak = sdf, {}

    def _v(self, x, z):
        return self.vak.setdefault((math.floor(x / VAK), math.floor(z / VAK)), dict(raam=[], balk=[]))

    @staticmethod
    def spel(q):
        return np.array([q[0] - plek.OORSPRONG[0], q[2] - plek.PEIL_NAP, plek.OORSPRONG[1] - q[1]])

    @staticmethod
    def kl(k):
        r, g, b = (int(min(max(v, 0), 255)) for v in k)
        return float(r * 65536 + g * 256 + b)

    def raam(self, p, n, b, h, soort, toeval, kleur):
        """p = midden van het raam op de muur (RD, NAP)"""
        q = self.spel(p)
        self._v(q[0], q[2])['raam'].append([*q, math.atan2(n[0], -n[1]), b, h, soort, toeval, self.kl(kleur)])

    def balk(self, a, b, breed, hoog, kleur):
        """balk met hart van a naar b (RD, NAP)"""
        a, b = self.spel(a), self.spel(b)
        if np.linalg.norm(b - a) > 0.08:
            self._v(a[0], a[2])['balk'].append([*a, *b, breed, hoog, self.kl(kleur)])

    # ------------------------------------------------------------------ gevel
    def gevel(self, rs, n, p, stijl, voet, rnd, bezet, naar_water, dakkapel=False):
        n = np.array([n[0], n[1], 0.0]); n /= np.linalg.norm(n)
        tg = np.cross([0, 0, 1.0], n)
        q = rs[0]
        u = q @ tg
        u0 = u.min()
        v = Polygon(np.column_stack([u - u0, q[:, 2]])).buffer(0)
        if v.area < 1.2:
            return
        pt = lambda uu, z, uit=0.0: q[0] + tg * (uu + u0 - q[0] @ tg) + n * uit + np.array([0, 0, z - q[0][2]])
        kleur = p['hout']
        soort, vb, rb, rh, borst, vh = MAAT.get(stijl, MAAT['nieuwbouw'])
        onder, boven = q[:, 2].min(), q[:, 2].max()
        br = u.max() - u0
        if p.get('negen'):                      # 9-ruitsvensters (karottenfabriekje, Monumentenregister 32921)
            soort, vb, rb, rh, borst, vh = NEGEN, 2.7, 1.25, 1.3, 0.95, 3.0
        glazen = p.get('glazen') and q[:, 0].mean() - plek.OORSPRONG[0] < p['glazen']      # glazen paviljoen aan het water
        if glazen:
            kleur = (58, 62, 64)
        if dakkapel:
            k = max(1, round(br / 1.3))
            hh = boven - onder - 0.5
            if hh > 0.5:
                for i in range(k):
                    w = br / k
                    self.raam(pt((i + 0.5) * w, (onder + boven) / 2, 0.01), n, w - 0.22, hh, KLEIN, rnd.random(), kleur)
            self.balk(pt(-0.1, boven, 0.1), pt(br + 0.1, boven, 0.1), 0.26, 0.14, WIT)
            return
        laag0 = max(0, round((onder - voet) / vh))
        for l in range(laag0, laag0 + 12):
            z0 = voet + l * vh
            if z0 + borst + 0.9 > boven:
                break
            gr = l == 0
            terras = gr and naar_water and p['b3_opp_grond'] > 45 and not p.get('negen')
            b_, h_, o_, s_ = (min(rb * 1.5, 1.9), 2.25, 0.12, TERRAS) if terras else (rb, rh, borst, soort)
            if glazen and gr:
                b_, h_, o_, s_ = 1.75, max(min(boven - z0 - 0.75, 2.75), 1.0), 0.08, TERRAS
            strook = v.intersection(box(0, z0 + o_ - 0.15, br, z0 + o_ + h_ + 0.2))
            if strook.is_empty and l > 0:
                h_ = 1.0
            # breedte die op de bovenrand van het raam nog over is
            snee = v.intersection(box(-1, z0 + o_ + h_ - 0.05, br + 1, z0 + o_ + h_))
            if snee.is_empty and h_ > 1.2:       # zolder in de topgevel: kleiner raam
                h_ = 1.05
                snee = v.intersection(box(-1, z0 + o_ + h_ - 0.05, br + 1, z0 + o_ + h_))
            for g in getattr(snee, 'geoms', [snee]):
                if g.is_empty:
                    continue
                a, _, c, _ = g.bounds
                ruimte = c - a - 0.5
                if ruimte < 0.8:
                    continue
                k = max(1, int(ruimte / (1.85 if glazen else max(vb, b_ + 0.55)) + 0.25))
                w = min(b_, ruimte / k - (0.06 if glazen else 0.3))
                if w < 0.55:
                    continue
                deur = rnd.integers(k) if gr and not naar_water and not glazen and not p.get('deur') and br > 3 else -1
                for i in range(k):
                    m = a + 0.25 + (i + 0.5) * ruimte / k
                    ww, hh, oo, ss = w, h_, o_, s_
                    if i == deur:
                        ww, hh, oo, ss = 1.12, 2.45, 0.04, DEUR
                        p['deur'] = True
                    if not v.contains(box(m - ww / 2 - 0.1, z0 + oo - (0.0 if oo < 0.2 else 0.1), m + ww / 2 + 0.1, z0 + oo + hh + 0.12)):
                        continue
                    mid = pt(m, z0 + oo + hh / 2)
                    if bezet(mid + n * 0.6, z0 + oo + 0.3):
                        continue
                    kl = p['deurkleur'] if ss == DEUR else kleur
                    self.raam(mid, n, ww, hh, ss, rnd.random(), kl)
                    if p['luiken'] and ss == SCHUIF and l <= 1 and ruimte / k > ww + 1.1:
                        for zij in (-1, 1):
                            e = m + zij * (ww / 2 + 0.3)
                            self.balk(pt(e, z0 + oo, 0.03), pt(e, z0 + oo + hh, 0.03), 0.48, 0.05, p['luik'])
                    if ss == BREED and l > 0 and p['balkon'] and naar_water:
                        self.balkon(pt, m, ruimte / k * 0.9, z0)
            if l > laag0 and stijl == 'herenhuis' and p['banden'] and br > 2.5:
                zb = z0 - 0.05
                s = v.intersection(box(-1, zb - 0.02, br + 1, zb + 0.02))
                if not s.is_empty and s.bounds[2] - s.bounds[0] > 1.5:
                    self.balk(pt(s.bounds[0], zb, 0.02), pt(s.bounds[2], zb, 0.02), 0.06, 0.16, CREME)
        if onder < voet + 0.5 and br > 2.0:           # plint en regenpijp
            self.balk(pt(0, voet + 0.15, 0.01), pt(br, voet + 0.15, 0.01), 0.07, 0.42, (92, 88, 84))
            kant = q[np.abs(u - u0) < 0.1]
            if br > 4 and len(kant) and kant[:, 2].max() - voet > 2.4:
                self.balk(pt(0.18, voet + 0.1, 0.06), pt(0.18, kant[:, 2].max() - 0.05, 0.06), 0.08, 0.08, ZINK)

    def balkon(self, pt, m, b, z):
        d = 1.35
        self.balk(pt(m - b / 2, z + 0.0, d / 2), pt(m + b / 2, z + 0.0, d / 2), d, 0.16, BETON)
        self.balk(pt(m - b / 2, z + 1.05, d - 0.04), pt(m + b / 2, z + 1.05, d - 0.04), 0.06, 0.05, ZINK)
        self.balk(pt(m - b / 2, z + 0.55, d - 0.04), pt(m + b / 2, z + 0.55, d - 0.04), 0.03, 0.78, (150, 164, 168))
        for s in (-1, 1):
            self.balk(pt(m + s * b / 2, z + 0.55, 0.05), pt(m + s * b / 2, z + 0.55, d), 0.03, 0.95, ZINK)

    # ------------------------------------------------------------------ dak
    def dak(self, p, vlakken, stijl, dakkleur, bezet):
        rand = {}
        for n, r in vlakken:
            for i in range(len(r)):
                a, b = r[i], r[(i + 1) % len(r)]
                s = tuple(sorted((tuple(np.round(a, 1)), tuple(np.round(b, 1)))))
                rand.setdefault(s, []).append((n, a, b, r))
        lijst = CREME if stijl == 'herenhuis' else WIT if p['wit'] else (74, 76, 78)
        for l in rand.values():
            n, a, b, r = l[0]
            d = b - a
            lh = math.hypot(d[0], d[1])
            if lh < 0.35:
                continue
            helling = abs(d[2]) / lh
            if len(l) > 1:
                n2 = l[1][0]
                bol = n[2] < 0.985 and n2[2] < 0.985 and (n[:2] @ n2[:2]) < 0.6
                if bol:                                # alleen op een nok of hoekkeper, niet in een kilgoot
                    m = (a + b) / 2
                    c1, c2 = r.mean(0), l[1][3].mean(0)
                    if m[2] > (c1[2] + c2[2]) / 2 + 0.1 and (c1 - m)[:2] @ n[:2] > 0:
                        self.balk(a + [0, 0, 0.04], b + [0, 0, 0.04], 0.24, 0.12, np.array(dakkleur) * 0.8)
                continue
            uit = np.array([d[1], -d[0], 0.0]) / lh      # dakvlak ligt tegen de klok in: buiten is rechts
            m = (a + b) / 2
            if bezet(m + uit * 0.4, m[2] - 0.4):
                continue
            if n[2] >= 0.985:                          # plat dak: daklijst
                breed, hoog = (0.42, 0.24) if stijl == 'herenhuis' else (0.16, 0.26)
                self.balk(a + uit * breed * 0.35 + [0, 0, 0.02], b + uit * breed * 0.35 + [0, 0, 0.02], breed, hoog, lijst)
                if stijl == 'herenhuis':
                    self.balk(a + uit * 0.06 - [0, 0, 0.24], b + uit * 0.06 - [0, 0, 0.24], 0.16, 0.26, lijst)
            elif helling < 0.12 and n[:2] @ uit[:2] > 0:  # druiplijn: overstek met goot
                self.balk(a + uit * 0.16 - [0, 0, 0.06], b + uit * 0.16 - [0, 0, 0.06], 0.36, 0.05, lijst)
                self.balk(a + uit * 0.30 + [0, 0, 0.0], b + uit * 0.30 + [0, 0, 0.0], 0.15, 0.13, ZINK if not p['wit'] else WIT)
            elif helling >= 0.12:                      # topgevel: windveer
                self.balk(a + uit * 0.08 - [0, 0, 0.05], b + uit * 0.08 - [0, 0, 0.05], 0.12, 0.24, lijst)

    def schoorsteen(self, m, as_, l, w, bv):
        a = np.array([*as_, 0.0])
        self.balk(m * [1, 1, 0] + [0, 0, bv] - a * (l + 0.06), m * [1, 1, 0] + [0, 0, bv] + a * (l + 0.06), 2 * w + 0.12, 0.10, BETON)
        for s in (-0.5, 0.5):
            c = m * [1, 1, 0] + a * l * s
            self.balk(c + [0, 0, bv], c + [0, 0, bv + 0.32], 0.2, 0.2, (138, 74, 52))

    def terras_de_tuin(self):
        """Terras van het restaurant tussen de molens, afgelezen van de luchtfoto (8 cm): stalen pergola, parasols, schaduwdoek en tafels."""
        g = plek.PEIL_NAP + 0.55
        px = lambda a, b, h=0.0: np.array([plek.OORSPRONG[0] + 345 + a / 12.5, plek.OORSPRONG[1] - 345 - b / 12.5, g + h])
        staal, doek, hout = (92, 98, 100), (222, 214, 196), (120, 92, 64)
        buiten, binnen = [(627, 322), (601, 432), (608, 582)], [(697, 334), (677, 455), (684, 582)]
        for rij in (buiten, binnen):
            for a, b in zip(rij[:-1], rij[1:]):
                self.balk(px(*a, 3.15), px(*b, 3.15), 0.14, 0.2, staal)
                self.balk(px(*a, 1.0), px(*b, 1.0), 0.05, 0.05, staal)
        self.balk(px(601, 432, 0.0), px(608, 582, 0.0), 0.3, 0.3, hout)
        for t in np.linspace(0, 1, 6):
            i = 0 if t < 0.42 else 1
            f = t / 0.42 if i == 0 else (t - 0.42) / 0.58
            a = np.array(buiten[i]) * (1 - f) + np.array(buiten[i + 1]) * f
            b = np.array(binnen[i]) * (1 - f) + np.array(binnen[i + 1]) * f
            self.balk(px(*a, 3.15), px(*b, 3.15), 0.1, 0.16, staal)
            self.balk(px(*a, -0.6), px(*a, 3.1), 0.12, 0.12, staal)
        self.balk(px(784, 487, 3.4), px(782, 568, 3.0), 0.05, 0.05, staal)
        self.balk(px(783, 526, 3.2), px(868, 541, 3.2), 5.6, 0.03, doek)
        self.balk(px(841, 662, 2.75), px(958, 706, 2.75), 1.6, 0.06, doek)          # zonnescherm aan het oude huis
        rnd = np.random.default_rng(3)
        for x0, x1, z0, z1, hoek in ((668, 770, 600, 690, 0.0), (815, 925, 715, 800, 0.4), (672, 690, 720, 880, 0.0), (740, 790, 945, 1000, 0.4)):
            for a in np.arange(x0, x1, 30):
                for b in np.arange(z0, z1, 34):
                    c, s = math.cos(hoek), math.sin(hoek)
                    m = px(a, b, 0.74)
                    d = np.array([c, s, 0]) * 0.6
                    e = np.array([-s, c, 0])
                    self.balk(m - d, m + d, 0.75, 0.05, hout)
                    self.balk(m - [0, 0, 0.74], m, 0.08, 0.08, staal)
                    for k in (-1, 1):
                        self.balk(m - d + e * 0.68 * k - [0, 0, 0.29], m + d + e * 0.68 * k - [0, 0, 0.29], 0.3, 0.05, hout)
                    if rnd.random() < 0.3:
                        self.parasol(m - [0, 0, 0.74], doek if rnd.random() < 0.7 else (150, 60, 40))
        for a, b in ((638, 350), (628, 553)):
            self.parasol(px(a, b), doek)

    def parasol(self, p, kleur):
        self.balk(p, p + [0, 0, 2.6], 0.06, 0.06, (150, 130, 100))
        for i, (h, b) in enumerate(((2.25, 2.7), (2.36, 1.9), (2.47, 1.1), (2.56, 0.45))):
            self.balk(p + [-b / 2, 0, h], p + [b / 2, 0, h], b, 0.09, kleur)

    def schrijf(self):
        delen = []
        for (i, j), v in sorted(self.vak.items()):
            delen.append(dict(x=(i + 0.5) * VAK, z=(j + 0.5) * VAK, raam=np.array(v['raam'], '<f4').reshape(-1, 9), balk=np.array(v['balk'], '<f4').reshape(-1, 9)))
        n = pak.schrijf(os.path.join(plek.UIT, 'sier.bin'), dict(bron='3D BAG (3dbag.nl), CC BY 4.0'), delen)
        print('sier:', sum(len(d['raam']) for d in delen), 'ramen en deuren,', sum(len(d['balk']) for d in delen), 'balken,', n // 1024, 'kB')
