"""Wat er bij de zeilschool staat en wat je vanaf het water ziet, naar de luchtfoto's van 2023 en 2026 (PDOK). Punten met foto() zijn daar opgemeten."""
import numpy as np

from schoolgrond import foto
from schoolplek import KADE
from terreinboten import bokken, romp, trailer
from terreinspullen import boei

HAGEN = [      # punten op de foto, hoogte in m
    ([(1290, 248), (1442, 472)], 1.7), ([(505, 872), (175, 1078), (28, 958)], 2.3), ([(600, 602), (322, 762), (60, 915)], 1.9), ([(505, 850), (585, 802), (632, 852)], 2.2)]
TENTEN = [(1272, 292), (1303, 342), (1338, 393), (1367, 443)]
RONDE_TENTEN = [((900, 750), 2.6), ((858, 802), 2.2)]
PICKNICK = [((1212, 430), 40), ((1240, 420), 62), ((1272, 397), 38), ((790, 610), 20), ((1165, 372), -28), ((810, 636), 75)]
BANKEN = [((1312, 560), 60), ((1062, 712), 60), ((880, 845), 60)]      # met de rug naar het gras, je kijkt over de haven
VLETTEN = [(785, 908), (809, 895), (833, 880), (850, 866), (874, 850), (898, 836), (638, 1010), (660, 992), (684, 974), (708, 958)]      # ondersteboven op het gras
HEK = [(600, 985), (678, 1108)]
STEIGERS = [(1420, 555), (1012, 815), (755, 980)]      # waar ze aan wal komen


def tent(t, x, z, half=2.0, graden=238.0):
    """Witte partytent met een puntdak en dichte wanden aan drie kanten."""
    h = np.radians(graden)
    p = lambda l, q, y: t.s.plek(x + l * np.cos(h) - q * np.sin(h), z + l * np.sin(h) + q * np.cos(h), KADE + y)
    r = lambda l, q, y=0.0: np.array([l * np.cos(h) - q * np.sin(h), y, l * np.sin(h) + q * np.cos(h)])
    hoek = [(-half, -half), (half, -half), (half, half), (-half, half)]
    for l, q in hoek:
        t.buis("zink", [p(l, q, 0.0), p(l, q, 2.15)], 0.025, 8)
    for i in range(4):
        a, b = np.array(hoek[i]), np.array(hoek[(i + 1) % 4])
        uit = (a + b) / 2 / half
        # het dak hangt tussen de punt en de rand een beetje door
        for v, w in ((0.0, 0.5), (0.5, 1.0)):
            y = lambda f: 2.15 + 1.25 * (1 - f) ** 1.5
            t.vlak("tent", [p(*(a * v), y(v)), p(*(b * v), y(v)), p(*(b * w), y(w)), p(*(a * w), y(w))][1 if v == 0 else 0:], r(*(uit * 0.5), 1.0))
        t.vlak("tent", [p(*a, 2.15), p(*b, 2.15), p(*b, 1.90), p(*a, 1.90)], r(*uit))
        if i:      # de kant naar het terras is open
            n = 9
            for k in range(n):      # doek met zachte plooien
                u, w = a + (b - a) * k / n, a + (b - a) * (k + 1) / n
                d0, d1 = (0.03 * (-1) ** q * uit for q in (k, k + 1))
                for kant in (1, -1):
                    t.vlak("tent", [p(*(u + d0), 0.02), p(*(w + d1), 0.02), p(*w, 1.95), p(*u, 1.95)], r(*uit) * kant)


def ronde_tent(t, x, z, straal):
    """Zandkleurige bell-tent: lage wand, hoog puntdak, scheerlijnen."""
    n = 16
    q = np.arange(n + 1) / n * 2 * np.pi
    punt = lambda f, i: t.s.plek(x + straal * f * np.cos(q[i]), z + straal * f * np.sin(q[i]), KADE + (0.0 if f > 1 else 0.65 + 2.05 * (1 - f) ** 1.15))
    for i in range(n):
        m = (q[i] + q[i + 1]) / 2
        uit = np.array([np.cos(m), 0.0, np.sin(m)])
        t.vlak("doek", [t.s.plek(x + straal * np.cos(w), z + straal * np.sin(w), KADE + y) for w, y in ((q[i], 0.0), (q[i + 1], 0.0), (q[i + 1], 0.65), (q[i], 0.65))], uit)
        for f0, f1 in ((1.0, 0.66), (0.66, 0.33), (0.33, 0.0)):
            hoek = [punt(f0, i), punt(f0, i + 1), punt(f1, i + 1), punt(f1, i)][:4 if f1 else 3]
            t.vlak("doek", hoek, uit * 0.75 + [0, 0.66, 0])
        if i % 2 == 0:
            t.buis("touw", [punt(1.0, i), t.s.plek(x + (straal + 1.2) * np.cos(q[i]), z + (straal + 1.2) * np.sin(q[i]), KADE)], 0.006, 4)


def vletten(t):
    """Vletten ondersteboven op twee balkjes, met de boeg naar het water."""
    for q in VLETTEN:
        x, z = foto(*q)
        t.s.zet(x, z)
        bokken(t, x, z, 60, (-1.5, 1.5), 0.16)
        romp(t, "vletzwart", (x, z, KADE + 0.14), 60 + t.r.uniform(-3, 3), 5.5, 1.9, 0.80, 0.12, 0.45, dek=None, om=True)
        for kant in (-1, 1):      # het lichte dolboord ligt onderaan
            h, s = np.radians(60), np.linspace(-0.96, 0.96, 11)
            w = np.where(s > 0, 1 - np.abs(s) ** 2.2, 1 - 0.45 * np.abs(s) ** 2.6) * 0.96 * kant
            t.pijp("wit", [(x + s_ * 2.75 * np.cos(h) - w_ * np.sin(h), z + s_ * 2.75 * np.sin(h) + w_ * np.cos(h), KADE + 0.16 + 0.12 * (1 - s_ ** 2)) for s_, w_ in zip(s, w)], 0.035, 6)


def boten(t):
    """Twee witte bootjes op het gras bij de hoek, en een kajuitbootje op zijn trailer bij de schuur."""
    for q, g in (((1518, 440), 70), ((1556, 432), 62)):
        x, z = foto(*q)
        t.s.zet(x, z)
        bokken(t, x, z, g, (-1.0, 1.0), 0.14)
        romp(t, "polyester", (x, z, KADE + 0.12), g, 4.6, 1.65, 0.62, 0.16, 0.5, dek="dekzeil", bol=0.05)
    x, z = foto(1032, 685)
    t.s.zet(x, z)
    trailer(t, x, z, 62, 5.4, 1.8)
    romp(t, "polyester", (x, z, KADE + 0.60), 62, 5.6, 1.9, 0.75, 0.16, 0.4, dek="polyester", bol=0.10)
    h = np.radians(62)
    t.scheef("polyester", (x + 0.3 * np.cos(h), z + 0.3 * np.sin(h), KADE + 1.58), (0.95, 0.20, 0.55), 62, af=0.09)
    t.scheef("glas", (x + 0.3 * np.cos(h), z + 0.3 * np.sin(h), KADE + 1.62), (0.75, 0.07, 0.556), 62)


def hek(t):
    """Groen hek van gaas tussen de zeilschool en het tonnendepot, tot in het riet."""
    van, tot = (np.array(foto(*q)) for q in HEK)
    lang = np.linalg.norm(tot - van)
    n = round(lang / 2.5)
    plek = [van + (tot - van) * i / n for i in range(n + 1)]
    y = [max(t.s.land(*p), 0.2) for p in plek]
    t.s.zet(0, 0, KADE)
    for i in range(n + 1):
        t.pijp("hekgroen", [(*plek[i], y[i] - 0.1), (*plek[i], y[i] + 1.85)], 0.028, 8)
    for i in range(n):
        for h in np.arange(0.08, 1.85, 0.20):
            t.pijp("hekgroen", [(*plek[i], y[i] + h), (*plek[i + 1], y[i + 1] + h)], 0.004, 4, dicht=False)
        for f in np.arange(0.05, 1.0, 0.10 / 2.5):
            p, g = plek[i] + (plek[i + 1] - plek[i]) * f, y[i] + (y[i + 1] - y[i]) * f
            t.pijp("hekgroen", [(*p, g + 0.06), (*p, g + 1.82)], 0.0035, 4, dicht=False)


def afdak(t):
    """Het glazen afdak boven het terras, op witte palen (foto van 2023)."""
    a, b, c, d = (np.array(foto(*q)) for q in ((1112, 340), (1188, 294), (1206, 326), (1132, 372)))      # a en b aan de gevel, c en d aan de buitenkant
    t.s.zet(*((a + c) / 2))
    p = lambda q, y: t.s.plek(q[0], q[1], KADE + y)
    for f in np.linspace(0, 1, 4):
        q = d + (c - d) * f
        t.buis("wit", [p(q, 0.0), p(q, 2.25)], 0.045, 8)
    t.buis("wit", [p(d, 2.27), p(c, 2.27)], 0.05, 8)
    t.buis("wit", [p(a, 2.75), p(b, 2.75)], 0.05, 8)
    for f in np.linspace(0, 1, 9):
        t.buis("wit", [p(a + (b - a) * f, 2.76), p(d + (c - d) * f, 2.28)], 0.028, 6)
    for op in (1, -1):
        t.vlak("glas", [p(a, 2.79), p(b, 2.79), p(c, 2.31), p(d, 2.31)], (0, op, 0))


def boeien(t):
    for q in STEIGERS:
        x, z = foto(*q)
        x, z = x - 2.2 * 0.835, z + 2.2 * 0.55      # naast de steiger, niet in het looppad
        t.s.zet(x, z)
        boei(t, x, z, KADE)


def alles(t):
    for q in TENTEN:
        x, z = foto(*q)
        t.s.zet(x, z)
        tent(t, x, z)
    for q, r in RONDE_TENTEN:
        x, z = foto(*q)
        t.s.zet(x, z)
        ronde_tent(t, x, z, r)
    vletten(t)
    boten(t)
    hek(t)
    afdak(t)
    boeien(t)
