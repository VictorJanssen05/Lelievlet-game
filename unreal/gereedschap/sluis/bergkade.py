"""Wat er op de kades van de Bergsluis staat, op de plekken van de luchtfoto (PDOK, 8 cm per pixel). Hoort bij kade.py, Bron/route_kade_1.glb.

De bredere koppen bij de deuren, de witte kasten van het draaiwerk, de leuningen, de lichtmasten en het bedieningshuisje met zijn afdak.
Op de luchtfoto zie je de omtrek en het dak van het huisje. Hoe hoog het is komt uit de 3D BAG; de ramen en de deur zijn een aanname.
"""
import numpy as np

from bouw import Bouw
from kolk import DEK, MUUR
from huis import raam

TEGEL, STEEN, PAN = "sluis_tegel", "sluis_baksteen", "sluis_dakpannen_oud"
KOP = 7.6                     # m van het midden van de kolk tot de rand van de brede stukken bij de deuren
# langs en dwars (m); sluismasten() in zeilkern/spel/vlet_sluis.cpp heeft dezelfde plekken
MASTEN = ((4.5, -4.6), (84.0, -4.6), (15.5, 5.55), (78.5, 5.55))
KAST = ((1.05, 3.75), (2.45, 5.5))      # vanaf het hart van de deur: van de rand van de kolk schuin de kade op
H0, H1, HD0, HD1 = 43.9, 47.3, 5.95, 9.7      # het huisje: langs en dwars; het dak steekt aan alle kanten over
STANG = 1.75                  # m: dicht steekt hij nog een stuk in de kast, open komt hij er aan de achterkant niet uit
ERF = ((41.8, 52.2), 15.0)    # het betegelde erf om het huisje: van en tot langs de kolk, en tot hoe ver van het midden (luchtfoto)
PAD, PAD_TOT = (44.3, 47.1), 22.8      # het tegelpad van het erf naar het voetpad
# dwars (m) en hoogte (m boven de plas): net boven de grond, die van de kade af 40 cm zakt
HELLING = ((5.8, 2.49), (9.5, 2.44), (12.0, 2.33), (15.0, 2.24), (18.5, 2.15), (22.8, 2.14))
SCHIEPAD = (86.2, 87.1)       # het smalle pad van de weg naar de kade, langs (luchtfoto)
SCHIEPAD_HELLING = ((-14.3, 2.36), (-13.0, 2.43), (-12.0, 2.49), (-11.0, 2.52), (-9.0, 2.54), (-4.9, 2.6))
# de lage witte rand om de kop van de keerlus, op de luchtfoto; ongeveer 50 cm hoog, naar zijn schaduw naast die van de auto's (aanname: planken op palen)
KEERLUS = ((4.1, -23.35), (2.7, -22.7), (1.45, -21.75), (0.45, -20.6), (-0.3, -19.2), (-0.7, -17.6), (-0.75, -16.0), (-0.45, -14.4), (0.2, -12.9), (1.15, -11.45))
KEERLUS_Y = 1.93              # m boven de plas (hoogtemeting: 25 cm onder NAP)
GOOT, NOK = 2.35, 3.05        # m boven de kade


def koppen(k):
    s = k.s
    a, b = -s.voor, s.lang + s.voorbij
    for kant, stukken in ((-1, ((a, 3.0), (s.lang - 1.0, b))), (1, ((a, 5.5), (s.lang - 3.0, b)))):
        van = s.half + s.breed[int(kant > 0)]
        for l0, l1 in stukken:
            k.blok(TEGEL, (l0 + 0.1, l1 - 0.1), (kant * van, kant * (KOP - 0.1)), (s.kade - 0.14, s.kade + 0.011), tint=0.5)
            for l, d in (((l0, l1), (KOP - 0.1, KOP)), ((l0, l0 + 0.1), (van, KOP - 0.1)), ((l1 - 0.1, l1), (van, KOP - 0.1))):
                k.blok(DEK, l, sorted((kant * d[0], kant * d[1])), (s.kade - 0.2, s.kade + 0.02), af=0.01)
            for l, d in (((l0, l1), (KOP - 0.24, KOP - 0.02)), ((l0 + 0.02, l0 + 0.24), (van, KOP - 0.1)), ((l1 - 0.24, l1 - 0.02), (van, KOP - 0.1))):
                k.blok(MUUR, l, sorted((kant * d[0], kant * d[1])), (-1.6, s.kade - 0.1), water=1 if l0 < 0 else 2, tint=0.5)
            leuning(k, l0 + 0.4, l1 - 0.4, kant * (KOP - 0.18))


def leuning(k, van, tot, d, hoog=1.05):
    y = k.s.kade
    n = max(2, round((tot - van) / 1.6))
    for l in np.linspace(van, tot, n + 1):
        k.pijp("zink", [(l, d, y - 0.05), (l, d, y + hoog)], 0.022, 9)
    for h in (0.52, hoog):
        k.pijp("zink", [(van, d, y + h), (tot, d, y + h)], 0.022, 9)


def draaiwerk(k):
    """Bij elke deur een lange witte kast, schuin op de kolk. Daarin schuift de stang die de deur open en dicht duwt."""
    s = k.s
    for l0 in (0.0, s.lang):
        for kant in (-1, 1):
            a, b = (np.array((l0 + l, kant * d)) for l, d in KAST)
            r = (b - a) / np.linalg.norm(b - a)
            lang = np.linalg.norm(b - a) / 2
            R, Q = (k.e[0] * u[0] + k.e[2] * u[1] for u in (r, (-r[1], r[0])))
            m = lambda y: s.plek(*(a + b) / 2, s.kade + y)
            for stof, h0, h1, rand in ((DEK, -0.02, 0.07, 0.10), ("wit", 0.07, 0.66, 0.0), ("zink", 0.66, 0.70, 0.03)):
                k.balk(stof, m((h0 + h1) / 2), [R * (lang + rand), k.e[1] * (h1 - h0) / 2, Q * (0.30 + rand)], af=0.012)


def stang():
    """De duwstang van een deur: van x = 0 aan het blad naar +x, de kast in. VletSluis.cpp zet hem neer (stang in SluisKant)."""
    b = Bouw(61)
    p = lambda x, y=0.0, z=0.0: np.array([x, y, z], float)
    b.buis("zink", [p(0.05), p(STANG)], 0.032, 14)
    b.buis("ijzer", [p(0, -0.045), p(0, 0.045)], 0.06, 16)                # het oog om de pen
    b.buis("ijzer", [p(0, -0.22), p(0, 0.075)], 0.022, 12)               # de pen, vast op het blad
    b.balk("ijzer", p(0, -0.20), [(0.11, 0, 0), (0, 0.012, 0), (0, 0, 0.09)], af=0.004)
    b.bewaar("sluis_stang")


def huisje(k):
    s, y = k.s, k.s.kade - 0.35
    l0, l1, d0, d1, midden = H0 + 0.2, H1 - 0.2, HD0, HD1 - 0.2, (H0 + H1) / 2
    top = lambda l: s.kade + GOOT + (NOK - GOOT) * (1 - abs(l - midden) / (midden - l0))

    def muur(punten, n):
        p = [s.plek(*q) for q in punten]
        n = k.e[0] * n[0] + k.e[2] * n[1]
        langs = np.cross(n, [0, 1, 0])
        k.vlak(STEEN, p, n, [(q @ langs, -q[1]) for q in p], tint=0.5)
    for l, op in ((l0, -1), (l1, 1)):
        muur([(l, d0, y), (l, d1, y), (l, d1, top(l)), (l, d0, top(l))], (op, 0))
    for d, op in ((d0, -1), (d1, 1)):
        muur([(l0, d, y), (l1, d, y), (l1, d, top(l1)), (midden, d, top(midden)), (l0, d, top(l0))], (0, op))
    for op in (-1, 1):      # het dak: de nok staat dwars op de kolk
        a = np.array(((midden, s.kade + NOK + 0.05), (midden + op * (midden - H0), s.kade + GOOT - 0.03)))
        lang = np.linalg.norm(a[1] - a[0])
        r = k.e[0] * (a[1] - a[0])[0] / lang + k.e[1] * (a[1] - a[0])[1] / lang
        n = np.cross(k.e[2], r)
        n = n if n[1] > 0 else -n
        dl, dh = d0 - 0.35, HD1
        m = s.plek(a[:, 0].mean(), (dl + dh) / 2, a[:, 1].mean())
        k.balk("wit", m - n * 0.02, [r * lang / 2, n * 0.05, k.e[2] * (dh - dl) / 2])
        h = [s.plek(l, d, hoog) + n * 0.055 for (l, hoog), d in ((a[0], dl), (a[1], dl), (a[1], dh), (a[0], dh))]
        k.vlak(PAN, h, n, [(dl, -lang), (dl, 0), (dh, 0), (dh, -lang)])
    for i in range(round((HD1 - d0 + 0.35) / 0.4)):
        d = d0 - 0.35 + i * 0.4
        k.pijp("nok", [(midden, d, s.kade + NOK + 0.09), (midden, d + 0.41, s.kade + NOK + 0.09)], (0.10, 0.09), 10)
    raam(k, 0, d0, -1, l0 + 0.5, l1 - 0.5, s.kade + 0.95, s.kade + 2.0, 3)      # uitzicht op de kolk, en naar allebei de deuren
    for l, op in ((l0, -1), (l1, 1)):
        raam(k, 1, l, op, d0 + 0.3, d0 + 1.5, s.kade + 0.95, s.kade + 2.0, 2)
    m = sorted((d1 - 0.02, d1 + 0.05))
    k.blok("groen", (midden - 0.48, midden + 0.48), m, (s.kade + 0.02, s.kade + 2.08), af=0.01)
    k.blok("wit", (midden - 0.55, midden + 0.55), (d1 - 0.02, d1 + 0.035), (s.kade, s.kade + 2.15), af=0.01)
    k.pijp("zink", [(midden + 0.38, d1 + 0.05, s.kade + 1.05), (midden + 0.38, d1 + 0.11, s.kade + 1.05), (midden + 0.26, d1 + 0.11, s.kade + 1.05)], 0.011, 8, strak=True)


def afdak(k, l0=47.45, l1=49.2, d0=5.7, d1=10.1):
    """Het afdak naast het huisje: verweerde blauwe golfplaat op een licht frame, aflopend van het huisje af. Aan de kant van de kolk ligt het frame bloot (luchtfoto)."""
    s = k.s
    y0, y1 = s.kade + 2.25, s.kade + 2.05
    for l, y in ((l0 + 0.05, y0), (l1 - 0.05, y1)):
        for d in (d0 + 0.1, (d0 + d1) / 2, d1 - 0.1):
            k.pijp("zink", [(l, d, s.kade - 0.45), (l, d, y)], 0.03, 9)
        k.pijp("zink", [(l, d0, y), (l, d1, y)], 0.025, 9)
    for d in (d0, (d0 + d1) / 2, d1):
        k.pijp("zink", [(l0 + 0.05, d, y0), (l1 - 0.05, d, y1)], 0.02, 8)
    p0, golf = d0 + 1.2, 0.092
    n = round((d1 + 0.06 - p0) / golf) * 6      # zes stukjes per golf
    rand = [(p0 + golf * i / 6, 0.05 + 0.018 * np.sin(np.pi * i / 3)) for i in range(n + 1)]
    af = k.e[0] * (l1 - l0 + 0.16) / 2 + k.e[1] * (y1 - y0) / 2
    for (da, ya), (db, yb) in zip(rand, rand[1:]):
        schuin = k.e[2] * (db - da) + k.e[1] * (yb - ya)
        op = np.cross(schuin, k.e[0])
        k.balk("golfplaat", s.plek((l0 + l1) / 2, (da + db) / 2, (y0 + y1 + ya + yb) / 2), [af, op / np.linalg.norm(op) * 0.003, schuin / 2])


def band(k, hoog, van, tot):
    """Een opsluitband langs de tegels; hoog(d) geeft hoe hoog de grond ligt."""
    van, tot = np.array(van, float), np.array(tot, float)
    n = max(1, round(np.linalg.norm(tot - van)))
    for i in range(n):
        a, b = (k.s.plek(*q, hoog(q[1])) for q in (van + (tot - van) * i / n, van + (tot - van) * (i + 1) / n))
        r = (b - a) / 2
        opzij = np.cross(r / np.linalg.norm(r), k.e[1])
        k.balk(DEK, (a + b) / 2 - k.e[1] * 0.12, [r * 0.994, k.e[1] * 0.15, opzij / np.linalg.norm(opzij) * 0.05], af=0.012)


def erf(k):
    """Tegels met een opsluitband erlangs: zo houdt het gras op bij een rechte rand."""
    s, (l0, l1), (p0, p1) = k.s, ERF[0], PAD
    hoog = lambda d: float(np.interp(d, *zip(*HELLING)))
    for (d0, y0), (d1, y1) in zip(HELLING, HELLING[1:]):
        a, b = (l0, l1) if d1 <= ERF[1] else PAD
        n = np.cross(k.e[2] * (d1 - d0) + k.e[1] * (y1 - y0), k.e[0])
        k.vlak(TEGEL, [s.plek(a, d0, y0), s.plek(b, d0, y0), s.plek(b, d1, y1), s.plek(a, d1, y1)], n * np.sign(n[1]) / np.linalg.norm(n), [(a, d0), (b, d0), (b, d1), (a, d1)], tint=0.5)

    van = HELLING[0][0]
    for l in (l0, l1):
        band(k, hoog, (l, van), (l, ERF[1]))
    band(k, hoog, (l0, ERF[1]), (p0, ERF[1]))
    band(k, hoog, (p1, ERF[1]), (l1, ERF[1]))
    for l in PAD:
        band(k, hoog, (l, ERF[1]), (l, PAD_TOT))
    midden = (H0 + H1) / 2
    k.blok(DEK, (midden - 0.6, midden + 0.6), (HD1 - 0.2, HD1 + 0.25), (hoog(HD1) - 0.1, s.kade - 0.02), af=0.012)      # de stoep voor de deur


def keerlus(k):
    """Om de 75 cm een witte plank, met een grijze ertussen, op lage palen."""
    p = np.array(KEERLUS)
    af = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    n = round(af[-1] / 0.75)
    plek = lambda i: np.array([np.interp(i / n * af[-1], af, p[:, j]) for j in (0, 1)])
    for i in range(n):
        a, m, b = plek(i), plek(i + 0.72), plek(i + 1)
        for stof, q0, q1 in (("wit", a, m), ("grijs", m, b)):
            v = (q1 - q0) / 2
            r, opzij = (k.e[0] * u[0] + k.e[2] * u[1] for u in (v, np.array((-v[1], v[0])) / np.linalg.norm(v)))
            k.balk(stof, k.s.plek(*(q0 + q1) / 2, KEERLUS_Y + 0.38), [r, k.e[1] * 0.10, opzij * 0.03], af=0.006)
    for i in range(0, n + 1, 2):
        k.blok("grijs", plek(i)[0] + np.array((-0.05, 0.05)), plek(i)[1] + np.array((-0.05, 0.05)), (KEERLUS_Y - 0.4, KEERLUS_Y + 0.44), af=0.008)


def schiepad(k):
    """Het smalle tegelpad van de weg naar de kade aan de Schiekant."""
    l0, l1 = SCHIEPAD
    hoog = lambda d: float(np.interp(d, *zip(*SCHIEPAD_HELLING)))
    for (d0, y0), (d1, y1) in zip(SCHIEPAD_HELLING, SCHIEPAD_HELLING[1:]):
        n = np.cross(k.e[2] * (d1 - d0) + k.e[1] * (y1 - y0), k.e[0])
        k.vlak(TEGEL, [k.s.plek(l0, d0, y0), k.s.plek(l1, d0, y0), k.s.plek(l1, d1, y1), k.s.plek(l0, d1, y1)], n * np.sign(n[1]) / np.linalg.norm(n), [(l0, d0), (l1, d0), (l1, d1), (l0, d1)], tint=0.5)
    for l in SCHIEPAD:
        band(k, hoog, (l, SCHIEPAD_HELLING[0][0]), (l, SCHIEPAD_HELLING[-1][0]))


def alles(k):
    schiepad(k)
    keerlus(k)
    erf(k)
    koppen(k)
    draaiwerk(k)
    huisje(k)
    afdak(k)
