"""Wat er op de kade van het Kralingseverlaat staat: het groene bedieningshuisje, de kas, bloembakken, borden. Hoort bij kade.py."""
import numpy as np

import letters
from voorhaven import letter_p

PLANTVAK = (7.4, 26.6)      # m langs de smalle kade: een strook aarde tegen het hek, met struiken (heesters.py)


def bedieningshuisje(k, l0=1.9, l1=5.9, hoog=2.45):
    """Groene planken, ramen naar het water, een plat dak met overstek en daarnaast een open afdak (foto's van Victor)."""
    s = k.s
    y, d0, d1 = s.kade, s.half + 1.75, s.half + 4.35
    k.blok("sluis_deksteen", (l0 - 0.05, l1 + 0.05), (d0 - 0.05, d1 + 0.05), (y - 0.05, y + 0.10))
    k.blok("zwart", (l0 + 0.03, l1 - 0.03), (d0 + 0.03, d1 - 0.03), (y + 0.1, y + hoog))
    borst, raam = y + 0.98, y + 2.05
    for as_, vast, van, tot, uit in ((0, d0, l0, l1, -1), (0, d1, l0, l1, 1), (1, l0, d0, d1, -1), (1, l1, d0, d1, 1)):
        open_ = uit < 0 or as_ == 1      # ramen aan drie kanten; achter is het dicht

        def deel(stof, u, w, h, dik=0.03, terug=0.0, **r):
            v = sorted((vast + uit * (dik - terug), vast - uit * (0.02 + terug)))
            k.blok(stof, u if as_ == 0 else v, v if as_ == 0 else u, h, **r)
            return w
        n = round((tot - van) / 0.16)
        for i in range(n):      # staande planken onder het raam, en erboven of over de hele hoogte
            u = (van + (tot - van) * i / n + 0.003, van + (tot - van) * (i + 1) / n - 0.003)
            for h in (((y + 0.1, borst), (raam, y + hoog)) if open_ else ((y + 0.1, y + hoog),)):
                deel("groen", u, 0, h, af=0.006)
        if not open_:
            continue
        m = 3 if as_ == 0 else 2
        for i in range(m):
            a, b = van + 0.10 + (tot - van - 0.2) * i / m, van + 0.10 + (tot - van - 0.2) * (i + 1) / m
            deel("glas", (a, b), 0, (borst, raam), 0.004)
            for u in ((a, a + 0.05), (b - 0.05, b)):
                deel("wit", u, 0, (borst, raam), 0.035)
            for h in ((borst, borst + 0.05), (raam - 0.05, raam)):
                deel("wit", (a, b), 0, h, 0.035)
        for u in ((van - 0.01, van + 0.10), (tot - 0.10, tot + 0.01)):
            deel("groen", u, 0, (y + 0.1, y + hoog), 0.04)
        deel("groen", (van - 0.06, tot + 0.06), 0, (borst - 0.06, borst), 0.075, af=0.01)
    # deur aan de kant van de plas
    k.blok("groen", (l1 + 0.02, l1 + 0.055), (d1 - 1.05, d1 - 0.15), (y + 0.1, y + 2.12), af=0.008)
    k.blok("glas", (l1 + 0.05, l1 + 0.06), (d1 - 0.90, d1 - 0.30), (y + 1.15, y + 1.95))
    k.pijp("zink", [(l1 + 0.06, d1 - 0.96, y + 1.05), (l1 + 0.12, d1 - 0.96, y + 1.05), (l1 + 0.12, d1 - 0.83, y + 1.05)], 0.011, 8, strak=True)
    # dak met overstek, daktrim en leer
    t = y + hoog
    k.blok("groen", (l0 - 0.35, l1 + 0.35), (d0 - 0.45, d1 + 0.25), (t, t + 0.20), af=0.015)
    k.blok("dakleer", (l0 - 0.28, l1 + 0.28), (d0 - 0.38, d1 + 0.18), (t + 0.2, t + 0.215))
    k.blok("zink", (l0 - 0.37, l1 + 0.37), (d0 - 0.47, d0 - 0.44), (t + 0.15, t + 0.23))
    k.pijp("zink", [(l1 - 0.6, d1 - 0.6, t + 0.2), (l1 - 0.6, d1 - 0.6, t + 0.62)], 0.06, 12)
    k.blok("wit", (l0 + 0.5, l0 + 1.3), (d1 - 1.2, d1 - 0.6), (t + 0.24, t + 0.75), af=0.03)
    # open afdak ernaast
    for i in range(6):
        l = l1 + 0.55 + i * 0.32
        k.blok("groen", (l - 0.03, l + 0.03), (d0 - 0.30, d1), (t - 0.02, t + 0.12))
    for d in (d0 - 0.1, d1 - 0.2):
        k.blok("groen", (l1 + 0.3, l1 + 2.3), (d - 0.04, d + 0.04), (t - 0.14, t - 0.02))
        k.blok("groen", (l1 + 2.12, l1 + 2.22), (d - 0.05, d + 0.05), (y, t - 0.14))


def kas(k, l0=1.6, l1=6.4):
    """Tuinkas met een puntdak op de smalle kade, van oud golfplastic op een groen frame (dronefoto van Victor)."""
    s = k.s
    m, w, y = -(s.half + 2.55), 0.76, s.kade
    goot, nok = 1.12, 1.66
    vorm = lambda e=0.0: [(m - w - e, y + 0.36), (m - w - e, y + goot), (m, y + nok + e), (m + w + e, y + goot), (m + w + e, y + 0.36)]
    for kant in (-1, 1):
        k.blok("groen", (l0, l1), (m + kant * (w - 0.03), m + kant * (w + 0.03)), (y, y + 0.38), af=0.008)
    for l in (l0, l1):
        k.blok("groen", (l - 0.03, l + 0.03), (m - w - 0.03, m + w + 0.03), (y, y + 0.38), af=0.008)
    k.blok("grond", (l0 + 0.03, l1 - 0.03), (m - w + 0.04, m + w - 0.04), (y, y + 0.18))
    n = 6
    for i in range(n + 1):
        k.pijp("groen", [(l0 + (l1 - l0) * i / n, *q) for q in vorm(0.014)], 0.018, 6, strak=True)
    for q in vorm(0.014)[1:4]:
        k.pijp("groen", [(l0 - 0.04, *q), (l1 + 0.04, *q)], 0.02, 6)
    p = vorm()
    for (d0, h0), (d1, h1) in zip(p, p[1:]):
        n_ = k.e[2] * (h0 - h1) + k.e[1] * (d1 - d0)
        n_ = -n_ if (n_ @ k.e[2]) * ((d0 + d1) / 2 - m) < 0 else n_
        k.vlak("kunststof", [s.plek(l0, d0, h0), s.plek(l1, d0, h0), s.plek(l1, d1, h1), s.plek(l0, d1, h1)], n_ / np.linalg.norm(n_))
    for l, op in ((l0, -1), (l1, 1)):
        k.vlak("kunststof", [s.plek(l, *v) for v in p], k.e[0] * op)
    # de deur aan de kant van de Boezem
    k.blok("zwart", (l0 - 0.015, l0 + 0.01), (m - 0.33, m + 0.33), (y + 0.40, y + 1.24))
    for d in (m - 0.35, m + 0.35):
        k.pijp("groen", [(l0 - 0.02, d, y + 0.36), (l0 - 0.02, d, y + 1.28)], 0.02, 6)


def plantvak(k):
    s = k.s
    rand = s.half + s.breed[0]
    k.blok("grond", PLANTVAK, (-(rand - 0.12), -(rand - 1.75)), (s.kade - 0.02, s.kade + 0.035))
    k.blok("sluis_deksteen", PLANTVAK, (-(rand - 1.75), -(rand - 1.85)), (s.kade - 0.05, s.kade + 0.06), af=0.008)


def bloembakken(k):
    """Terracotta potten langs het huis, met wat groen en bloemen."""
    s = k.s
    for i in range(7):
        l, d, y = 9.2 + i * 1.95, s.half + 3.75 + (0.25 if i % 3 == 1 else 0.0), s.kade
        maat = k.r.uniform(0.85, 1.15)
        k.pijp("terracotta", [(l, d, y), (l, d, y + 0.30 * maat), (l, d, y + 0.30 * maat), (l, d, y + 0.36 * maat)], np.array((0.15, 0.21, 0.235, 0.235)) * maat, 16, dicht=False)
        k.pijp("grond", [(l, d, y + 0.30 * maat), (l, d, y + 0.33 * maat)], 0.215 * maat, 14)
        kleur = ("rood", "roze", "wit", "oranje")[i % 4]
        for j in range(26):      # losse blaadjes in een bol
            u = k.r.normal(size=3)
            u[1] = abs(u[1]) * 0.9 + 0.1
            u /= np.linalg.norm(u)
            c = np.array(s.plek(l, d, y + 0.36 * maat)) + u * np.array((0.26, 0.30, 0.26)) * maat * k.r.uniform(0.55, 1.0)
            t = np.cross(u, k.r.normal(size=3))
            t /= np.linalg.norm(t)
            v = np.cross(u, t)
            g = 0.075 * maat
            p = [c - t * g, c - v * g * 0.55, c + t * g, c + v * g * 0.55]
            for op in (1, -1):
                k.vlak("blad", p, u * op)
            if j % 3 == 0:
                k.balk(kleur, c + u * 0.03, np.array([t, v, u]) * 0.024, af=0.01)


def borden(k):
    """Sluisbord bij de steigers en het blauwe aanlegbord."""
    s = k.s
    e = s.godot()
    p, knop = (e.plek(l, d, 0)[[0, 2]] for l, d in ((-30.0, 4.45), (-9.5, 6.4)))      # op de wachtsteiger, aan de kant van de oever
    for x, z, y in ((*p, 1.80), (-780.0, 138.0, 0.45)):
        k.buis("zink", [(x, y, z), (x, y + 1.85, z)], 0.03, 10)
        k.balk("wit", (x, y + 1.55, z + 0.035), [(0.27, 0, 0), (0, 0.27, 0), (0, 0, 0.008)], af=0.004)
        k.balk("blauw", (x, y + 1.55, z + 0.037), [(0.25, 0, 0), (0, 0.25, 0), (0, 0, 0.008)])
        letter_p(k, (x, y + 1.55, z + 0.048), (1, 0, 0), (0, 0, 1))
    k.blok("wit", (0.35, 0.40), (s.half + 2.0, s.half + 3.1), (s.kade + 0.9, s.kade + 1.6), af=0.006)      # wat je hier moet doen
    k.blok("blauw", (0.340, 0.352), (s.half + 2.03, s.half + 3.07), (s.kade + 1.36, s.kade + 1.57))
    for stof, regel, y, hoog in (("wit", "Kralingseverlaat", 1.42, 0.09), ("zwart", "Schutten: druk op de knop", 1.20, 0.06), ("zwart", "Vaar pas bij groen licht", 1.04, 0.06)):
        letters.schrijf(k, stof, regel, s.plek(0.336, s.half + 3.0, s.kade + y), (-s.q[0], 0, -s.q[1]), hoog, 0.9)
    for d in (s.half + 2.1, s.half + 3.0):
        k.pijp("zink", [(0.42, d, s.kade), (0.42, d, s.kade + 1.6)], 0.025, 8)
    for x, z, y in ((*knop, 1.80), (-789.5, 138.4, 0.45)):      # de knop op de steigers
        k.buis("zwart", [(x, y, z), (x, y + 1.05, z)], 0.045, 12)
        k.balk("geel", (x, y + 1.21, z), np.array((0.13, 0.21, 0.08))[:, None] * k.e, af=0.015)
        for op in (-1, 1):
            k.buis("rood", [(x, y + 1.30, z), np.array((x, y + 1.30, z)) + k.e[2] * op * 0.115], 0.038, 14)


def alles(k):
    bedieningshuisje(k)
    kas(k)
    plantvak(k)
    bloembakken(k)
    borden(k)
