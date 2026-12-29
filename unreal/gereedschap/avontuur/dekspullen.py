"""Losse spullen op de Avontuur, op de plek en de maat van de scan: ankerlier, bolders, luiken, boeien, touwen en lantaarns."""
import numpy as np
from shapely.geometry import Polygon

from opbouw import kap, kaphoogte
from losse_delen import MAST
from romp import dek, lijn, plek
from vormen import Bak, draai

BOLDERS = ((9.97, -1.62), (9.58, -1.62), (9.97, 1.64), (9.58, 1.64), (-6.82, -1.66), (-6.82, 1.66), (-10.20, -1.45), (-10.20, 1.45), (-11.22, 1.05))


def bolder(b, x, z):
    y = float(dek(x, z))
    top = max(y + 0.46, float(lijn("reling", x)) + 0.26) if x > 0 else float(lijn("reling", x)) + 0.17
    b.draaivorm("zwart", [(y - 0.02, 0.10), (y + 0.012, 0.10), (y + 0.014, 0.072), (top - 0.10, 0.070), (top - 0.09, 0.092), (top - 0.055, 0.092), (top - 0.045, 0.072), (top, 0.072)], (x, 0, z), hoeken=18)
    b.draaivorm("geel", [(top - 0.03, 0.0735), (top + 0.002, 0.0735), (top + 0.008, 0.062), (top + 0.010, 0.0)], (x, 0, z), hoeken=18)


def boei(b, hart, n, r, stof="oranje"):
    """Reddingsboei met vier witte banden en een lijntje."""
    n = np.asarray(n, float) / np.linalg.norm(n)
    u = np.cross((0, 1, 0), n)
    u /= np.linalg.norm(u)
    v, dik = np.cross(n, u), r * 0.19
    ring = r - dik

    def boog(a, e, k, rr, uit=0.0):
        q = np.linspace(a, e, k)
        return np.asarray(hart, float) + ring * (np.cos(q)[:, None] * u + np.sin(q)[:, None] * v) * rr + n * uit
    b.buis(stof, boog(0, 2 * np.pi, 49, 1.0)[:-1], dik, 12, dicht=True)
    for a in np.arange(4) * np.pi / 2 + np.pi / 4 * 0:
        b.buis("wit", boog(a - 0.09, a + 0.09, 5, 1.0), dik * 1.03, 12, doppen=False)
        q = np.linspace(a, a + np.pi / 2, 12)
        slap = 1.0 + (dik + 0.012) / ring + 0.10 * np.sin((q - a) * 2)
        b.buis("touw", np.asarray(hart) + ring * slap[:, None] * (np.cos(q)[:, None] * u + np.sin(q)[:, None] * v) - n * dik * 0.4, 0.006, 6, doppen=False)


def bos(b, stof, hart, r, slagen, dik, hoogte=None, zaad=1):
    """Een opgeschoten touw: slordige ringen op elkaar."""
    rng = np.random.default_rng(zaad)
    q = np.linspace(0, slagen * 2 * np.pi, slagen * 18)
    maat = r * (1 + np.interp(q, np.linspace(0, q[-1], slagen * 3), rng.normal(0, 0.10, slagen * 3)))
    x, z = hart[0] + maat * np.cos(q), hart[2] + maat * np.sin(q) * 0.85
    y = (hart[1] if hoogte is None else hoogte(x, z)) + dik * 1.05 + dik * 1.5 * (0.5 + 0.5 * np.sin(q * 0.37 + zaad)) * np.linspace(0, 1.6, len(q))
    b.buis(stof, np.stack([x, y, z], 1), dik, 7)


def ankerlier(b):
    """Kast met tandwielen en rem, verhaalkoppen aan bakboord en het grote handwiel aan de kant van de middellijn."""
    voet = float(dek(11.05, 0.35))
    b.doos("roest", (10.42, voet - 0.03, -0.56), (11.18, voet + 0.012, 0.20), 0.003)
    wang = Polygon([(10.70, voet - 0.1), (11.15, voet - 0.1), (11.155, 1.98), (11.10, 2.14), (10.98, 2.19), (10.80, 2.185), (10.69, 2.09), (10.68, 1.85)]).buffer(-0.07).buffer(0.07, quad_segs=5)
    for z in (-0.47, -0.17):
        b.plaat("bruin", wang, (0, 0, z + 0.012), (1, 0, 0), (0, 1, 0), dik=0.024)
    rand = np.array(Polygon(wang.exterior.coords).exterior.coords)
    b.net("bruin", np.array([np.c_[rand, np.full(len(rand), z)] for z in (-0.46, -0.18)]), om=not wang.exterior.is_ccw)
    for x, y in ((10.79, 1.93), (10.79, 2.09), (10.92, 2.14), (11.05, 2.11), (11.10, 1.95), (11.10, 1.76), (10.98, 1.74)):
        b.draaivorm("bruin", [(0, 0.016), (0.010, 0.014), (0.012, 0.0)], (x, y, -0.482), (0, 0, -1), 6)
    b.draaivorm("bruin", [(0, 0.0), (0, 0.19), (0.13, 0.19), (0.13, 0.0)], (10.72, 1.84, -0.45), (0, 0, 1), 24)
    b.buis("staal", [(11.10, 2.09, -0.33), (11.29, 2.105, -0.33)], 0.014, 8)
    b.buis("staal", [(HANDWIEL[0], HANDWIEL[1], -0.18), (HANDWIEL[0], HANDWIEL[1], HANDWIEL[2] - 0.02)], 0.022, 8)


# Wat er aan de lier draait staat los, met de as op de oorsprong; de ketting tekent het spel (spel/vlet_anker.cpp).
KOP_BOVEN, KOP_ONDER, KETTINGWIEL, HANDWIEL = (11.02, 2.02, -0.475), (10.86, 1.80, -0.475), (11.12, 1.68, -0.32), (10.86, 2.06, -0.06)


def verhaalkop(eind):
    """Verhaalkop met vijf ribben die blank gesleten zijn, en een moer met een spie op het eind: daaraan zie je hem draaien."""
    b = Bak()
    profiel = [(0.0, 0.055), (0.04, 0.055), (0.05, 0.085), (0.075, 0.080), (0.14, 0.050), (0.21, 0.052), (0.25, 0.080), (0.28, 0.082), (0.29, 0.0)]
    b.draaivorm("zwart", profiel, (0, 0, 0), (0, 0, -1), 20)
    for a in np.arange(5) * 2 * np.pi / 5:
        b.buis("staal", [(r * np.cos(a), r * np.sin(a), -h) for h, r in ((0.062, 0.078), (0.10, 0.065), (0.14, 0.052), (0.21, 0.054), (0.245, 0.074))], 0.007, 6)
    b.draaivorm("staal", [(0.285, 0.036), (0.305, 0.034), (0.306, 0.0)], (0, 0, 0), (0, 0, -1), 6)
    b.doos("bruin", (-0.012, 0.030, -0.302), (0.012, 0.072, -0.288), 0.002)
    if eind:
        b.buis("staal", [(0, 0, -0.275), (0, 0, -0.445)], 0.018, 8)
        b.buis("staal", [(0, -0.035, -0.425), (0, 0.035, -0.425)], 0.006, 6)
    return b


def kettingwiel():
    """Kettingwiel met vijf nokken waar de schakels tussen vallen."""
    b = Bak()
    b.draaivorm("roest", [(-0.125, 0.0), (-0.125, 0.035), (-0.045, 0.035), (-0.045, 0.082), (-0.030, 0.082), (-0.022, 0.056), (0.022, 0.056), (0.030, 0.082), (0.045, 0.082), (0.045, 0.035), (0.125, 0.035), (0.125, 0.0)], (0, 0, 0), (0, 0, 1), 20)
    for a in np.arange(5) * 2 * np.pi / 5:
        m = draai((0, 0, 1), a)
        for z in (-0.026, 0.026):
            b.doos("staal", (0.050, -0.012, z - 0.010), (0.080, 0.012, z + 0.010), 0.004, m=m)
    return b


def handwiel():
    b = Bak()
    q = np.arange(32) / 32 * 2 * np.pi
    b.buis("bruin", np.stack([0.255 * np.cos(q), 0.255 * np.sin(q), 0 * q], 1), 0.020, 8, dicht=True)
    b.buis("staal", [(0, 0, -0.03), (0, 0, 0.05)], 0.022, 8)
    for a in np.arange(4) * np.pi / 2 + 0.6:
        c, d = np.array((np.cos(a), np.sin(a), 0)), np.array((-np.sin(a), np.cos(a), 0))
        b.buis("geel", [c * 0, c * 0.12 + d * 0.022, c * 0.245], [0.020, 0.018, 0.014], 7)
    b.draaivorm("geel", [(-0.03, 0.0), (-0.03, 0.045), (0.03, 0.045), (0.03, 0.0)], (0, 0, 0), (0, 0, 1), 12)
    return b


def schakel():
    """Een schakel van 13 mm, 36 mm van hart tot hart, in de lengte langs x."""
    b = Bak()
    q = np.arange(7) / 6 * np.pi
    boog = np.stack([0.0065 + 0.0165 * np.sin(q), 0.0165 * np.cos(q), 0 * q], 1)
    lijn_ = np.r_[boog + (0.0018, 0, 0), (-boog + (-0.0018, 0, 0))]
    b.buis("roest", lijn_, 0.0065, 7, dicht=True)
    return b


def anker():
    """Anker in de kluis aan bakboord, dicht bij de voorsteven: de vloeien leunen omhoog tegen de boeg, de kop steekt naar voren."""
    b = Bak()
    p, u, v = np.array((11.17, 0.72, -0.51)), np.array((0, 0, -1.0)), np.array((0.24, 0.971, 0)) / np.hypot(0.24, 0.971)
    n = np.cross(u, v)
    m = np.stack([u, v, n], 1)

    def zet(q):
        return p + np.asarray(q, float) @ m.T
    links = [(-0.375, 0.51), (-0.34, 0.535), (-0.15, 0.34), (-0.045, 0.11), (-0.05, 0.02), (-0.235, 0.02), (-0.28, 0.25)]
    rechts = [(0.175, 0.585), (0.24, 0.60), (0.255, 0.30), (0.25, 0.02), (0.05, 0.02), (0.045, 0.14), (0.10, 0.40)]
    for vloei, rib in ((links, (-0.215, -0.335)), (rechts, (0.235, 0.215))):
        b.plaat("zwart", Polygon(vloei), zet((0, 0, 0.045)), u, v, dik=0.035)
        b.buis("zwart", [zet((rib[0], 0.02, 0.05)), zet((rib[1], 0.50, 0.045))], [0.028, 0.010], 6)      # verdikte rand
    kop = Polygon([(-0.10, -0.035), (0.10, -0.035), (0.145, -0.005), (0.07, 0.055), (-0.03, 0.075), (-0.10, 0.03)])
    b.plaat("zwart", kop, zet((-0.235, 0, 0)), n, v, dik=0.485)
    huid, hn = kluis()
    top = huid - hn * 0.06 + (0, 0.03, 0)
    b.buis("zwart", [zet((0, 0.03, 0.03)), zet((-0.01, 0.20, 0.035)), huid + hn * 0.035 - (0, 0.02, 0), top], [0.036, 0.030, 0.028, 0.026], 8)
    q = np.arange(12) / 12 * 2 * np.pi      # de sluiting waar de ketting aan zit
    b.buis("staal", np.stack([top[0] + 0.030 * np.cos(q), top[1] + 0.022 + 0.034 * np.sin(q), np.full(12, top[2])], 1), 0.009, 6, dicht=True)
    return b


def kluis():
    """Waar de ankerketting door de huid gaat, en hoe die daar staat."""
    return (q[0] for q in plek(np.array([11.565]), np.array([1.05])))


def kluisrand(b):
    huid, hn = kluis()
    a = np.array((0, 1.0, 0)) - hn * hn[1]
    a /= np.linalg.norm(a)
    q, zij = np.arange(16) / 16 * 2 * np.pi, np.cross(a, hn)
    ring = np.cos(q)[:, None] * zij * 0.066 + np.sin(q)[:, None] * a * 0.080
    b.buis("rood", huid + hn * 0.004 + ring, 0.012, 7, dicht=True)
    b.erbij("rubber", huid + hn * 0.007 + ring, [[0, k, k + 1] for k in range(1, 15)])


def deksel(b, x0, x1, z0, z1, hoog, stof="bruin"):
    """Vlakke of verhoogde luikplaat, mee met het dek."""
    x, z = np.array([x0, x0, x1, x1]), np.array([z0, z1, z1, z0])
    voet = dek(x, z)
    p = np.r_[np.c_[x, voet - 0.02, z], np.c_[x, voet + hoog - 0.006, z], np.c_[x + np.array([1, 1, -1, -1]) * 0.006, voet + hoog, z + np.array([1, -1, -1, 1]) * 0.006]]
    i = np.arange(4)
    b.net(stof, p.reshape(3, 4, 3), dicht=True, om=False)
    b.erbij(stof, p[8:][i], [[0, 1, 2], [0, 2, 3]])


def voordek(b):
    deksel(b, 8.65, 9.52, -0.44, 0.45, 0.125)
    for z in (-0.28, 0.27):
        y = float(dek(8.6, 0.3)) + 0.07
        b.buis("staal", [(8.65, y, z - 0.07), (8.60, y, z - 0.06), (8.60, y, z + 0.06), (8.65, y, z + 0.07)], 0.007, 6)
        b.buis("bruin", [(9.40, y + 0.075, z * 1.1), (9.56, y + 0.075, z * 1.1)], 0.012, 6)
    for k in (-1, 1):
        deksel(b, 10.33, 10.84, 0.79 * k - 0.0 if k > 0 else -1.38, 1.38 if k > 0 else -0.79, 0.05)
        deksel(b, 7.28, 8.09, 1.36 if k > 0 else -1.75, 1.75 if k > 0 else -1.36, 0.008, "dekplaat")
    deksel(b, 9.82, 10.12, -0.12, 0.14, 0.006, "zwart")
    for x, z in BOLDERS:
        bolder(b, x, z)
    d = lambda x, z: dek(x, z)
    for x, z, n in ((9.58, 1.64, 3), (9.97, 1.64, 1)):      # groen touw om de bolders, met een bos ernaast
        y = float(dek(x, z)) + 0.10
        q = np.linspace(0, (4 + n) * 2 * np.pi, (4 + n) * 14)
        b.buis("groentouw", np.stack([x + 0.092 * np.cos(q), y + 0.028 * q / (2 * np.pi), z + 0.092 * np.sin(q)], 1), 0.014, 7)
    bos(b, "groentouw", (9.42, 0, 1.45), 0.19, 7, 0.014, d, 2)
    bos(b, "touw", (8.62, 0, 1.22), 0.15, 6, 0.008, d, 3)
    q = np.linspace(0, 1, 20)
    b.buis("touw", np.stack([8.45 - 0.5 * q, dek(8.45 - 0.5 * q, 1.3) + 0.01, 1.30 + 0.12 * np.sin(q * 7)], 1), 0.008, 6)
    y = float(dek(9.97, -1.62))      # zwart touw om de voorste bolder, over de reling naar buiten
    q = np.linspace(0, 5 * 2 * np.pi, 70)
    b.buis("rubber", np.stack([9.97 + 0.098 * np.cos(q), y + 0.17 + 0.030 * q / (2 * np.pi), -1.62 + 0.098 * np.sin(q)], 1), 0.018, 7)
    b.draaivorm("oranje", [(0, 0.0), (0, 0.09), (0.03, 0.115), (0.07, 0.10), (0.09, 0.0)], (10.20, float(dek(10.2, 1.5)), 1.50), hoeken=16)
    # bezem en een lat
    a, e = np.array((8.10, float(dek(8.1, 0.43)) + 0.05, -0.36)), np.array((7.50, float(dek(7.5, 1)) + 0.03, 1.02))
    b.buis("blauw", [a, e], 0.013, 8)
    b.doos("wit", (7.98, a[1] - 0.045, -0.44), (8.24, a[1] + 0.005, -0.38), 0.01, m=draai((0, 1, 0), -0.32), om=(8.1, a[1], -0.41))
    b.doos("tl_rood", (7.97, a[1] - 0.05, -0.45), (8.03, a[1] + 0.008, -0.37), 0.01, m=draai((0, 1, 0), -0.32), om=(8.1, a[1], -0.41))
    b.buis("masthout", [(9.23, float(dek(9.23, 0.6)) + 0.03, 0.58), (9.95, float(dek(9.95, 0.7)) + 0.03, 0.73)], 0.022, 6)
    # emmer, touw en lijn bij de roef
    b.draaivorm("rubber", [(0, 0.0), (0, 0.085), (0.20, 0.115), (0.205, 0.105), (0.03, 0.078), (0.03, 0.0)], (6.99, float(dek(7, 0.6)), 0.62), hoeken=16)
    bos(b, "oranje", (7.02, 0, 1.0), 0.13, 4, 0.006, d, 5)


def op_de_roef(b):
    boei(b, (6.95, 1.62, -0.80), (1, 0, 0), 0.36)
    x, z = 6.70, -1.26      # ontluchting
    y = float(kap(x, z))
    b.draaivorm("staal", [(y - 0.02, 0.05), (y + 0.10, 0.06), (y + 0.12, 0.065)], (x, 0, z), hoeken=14)
    b.draaivorm("rubber", [(y + 0.12, 0.0), (y + 0.12, 0.075), (y + 0.17, 0.085), (y + 0.25, 0.080), (y + 0.29, 0.055), (y + 0.29, 0.0)], (x, 0, z), hoeken=14)
    q = np.linspace(3.35, 6.35, 8)
    b.buis("roest", np.stack([q, kap(q, 1.2) + 0.03, -1.20 - 0.04 * (q - 5)], 1), 0.026, 8)      # pikhaak
    b.doos("masthout", (-1.92, float(kap(-1.4, 1.1)) + 0.0, -1.18), (-0.95, float(kap(-1.4, 1.1)) + 0.07, -1.06), 0.01, m=draai((0, 1, 0), -0.12), om=(-1.4, 1.75, -1.12))
    q = np.linspace(0, 1, 18)
    x, z = -1.72 + 0.72 * q, -1.05 + 0.50 * np.sin(np.pi * q)
    b.buis("roodtouw", np.stack([x, kap(x, z) + 0.012, z], 1), 0.010, 6)
    y = float(kap(2.4, 0))
    b.buis("creme", [(2.38, y - 0.02, -0.24), (2.44, y + 0.44, -0.26), (2.45, y + 0.46, -0.24), (2.45, y + 0.46, 0.20), (2.44, y + 0.44, 0.22), (2.38, y - 0.02, 0.21)], 0.016, 8)
    for z in (-0.045, 0.105):      # koker van de mast, twee dikke balken voor tegen de roef
        b.doos("bruin", (6.87, float(dek(6.95, 0)) - 0.02, z - 0.030), (7.06, 2.19, z + 0.030), 0.008)
    b.buis("staal", [(MAST[0], MAST[1], -0.10), (MAST[0], MAST[1], 0.16)], 0.016, 8)
    b.doos("wit", (6.87, 1.93, 0.17), (6.93, 2.03, 0.23), 0.01)


def achterschip(b):
    boei(b, (-5.665, 1.82, -0.71), (1, 0, 0), 0.34)
    boei(b, (-11.12, 1.56, -0.50), (-1, 0, 0), 0.335)
    h = lambda x, z: float(kaphoogte(x, z))
    for k, stof in ((-1, "tl_rood"), (1, "tl_groen")):      # borden met de boordlichten
        y = h(-8.5, 1.2)
        b.doos("creme", (-8.86, y - 0.01, 1.085 * k), (-8.22, y + 0.30, 1.105 * k))
        b.doos(stof, (-8.86, y - 0.01, 1.106 * k), (-8.22, y + 0.30, 1.112 * k), 0.001)
        b.doos("creme", (-8.88, y - 0.01, 1.085 * k), (-8.86, y + 0.30, 1.29 * k))
        b.draaivorm("zwart", [(y, 0.0), (y, 0.065), (y + 0.03, 0.065), (y + 0.03, 0.05), (y + 0.20, 0.05), (y + 0.21, 0.068), (y + 0.26, 0.06), (y + 0.29, 0.0)], (-8.76, 0, 1.19 * k), hoeken=14)
        b.draaivorm("glas", [(y + 0.05, 0.053), (y + 0.18, 0.053)], (-8.76, 0, 1.19 * k), hoeken=14)
    y = h(-11.0, 0.03)      # heklicht
    b.doos("zwart", (-11.14, y - 0.05, -0.09), (-10.94, y - 0.01, 0.09))
    b.draaivorm("zwart", [(y - 0.02, 0.085), (y + 0.05, 0.085), (y + 0.05, 0.066)], (-11.06, 0, 0), hoeken=14)
    b.draaivorm("matglas", [(y + 0.05, 0.066), (y + 0.19, 0.066)], (-11.06, 0, 0), hoeken=14)
    b.draaivorm("zwart", [(y + 0.19, 0.066), (y + 0.19, 0.088), (y + 0.23, 0.085), (y + 0.29, 0.035), (y + 0.33, 0.035), (y + 0.33, 0.0)], (-11.06, 0, 0), hoeken=14)
    k = [(-10.88, -0.06), (-10.0, 0.05), (-9.0, 0.17), (-8.86, 0.24), (-8.82, 0.34), (-8.80, 0.75), (-8.74, 0.90), (-8.55, 0.97), (-8.14, 1.05), (-8.05, 1.10)]
    b.buis("hutrood", [(x, h(x, z) + 0.05, z) for x, z in k], 0.026, 10)      # helmstok voor noodgevallen
    b.buis("eik", [(x, h(x, z) + 0.035, z) for x, z in ((-10.9, 0.28), (-9.4, 0.31), (-9.2, 0.32), (-8.80, 0.32))], [0.022, 0.028, 0.045, 0.050], 8)
    b.doos("bruin", (-10.31, h(-10.1, 0.58) - 0.03, 0.33), (-9.81, h(-10.1, 0.33) + 0.03, 0.83))
    b.doos("creme", (-8.77, h(-8.6, 0) - 0.05, -0.22), (-8.40, h(-8.6, 0) + 0.15, 0.25))
    b.doos("staal", (-8.75, h(-8.6, 0) + 0.15, -0.20), (-8.42, h(-8.6, 0) + 0.158, 0.23), 0.003)
    b.doos("roest", (-8.22, h(-8.1, 0.3) - 0.04, -0.79), (-8.07, h(-8.1, 0) + 0.13, 0.10), 0.02)
    b.doos("roest", (-8.05, h(-8.0, 0.3) - 0.04, -0.60), (-7.92, h(-8.0, 0) + 0.11, 0.30), 0.02)
    b.doos("blauw", (-8.30, h(-8.2, 0) - 0.02, 0.13), (-8.24, h(-8.2, 0) + 0.10, 0.42), 0.02)
    q = np.arange(24) / 24 * 2 * np.pi
    b.buis("blauw", np.stack([-10.27 + 0.10 * np.cos(q), np.full(24, h(-10.27, 0.9) + 0.05), -0.86 + 0.10 * np.sin(q)], 1), 0.045, 10, dicht=True)
    for e in ((-10.42, -0.50), (-10.31, -0.42), (-10.20, -0.52)):
        b.buis("roest", [(-10.29, h(-10.3, 0.7) + 0.05, -0.72), (e[0], h(e[0], 0.5) + 0.03, e[1])], 0.014, 6)
    bos(b, "olijftouw", (-9.50, 0, -0.62), 0.31, 6, 0.013, kaphoogte, 8)
    x, z = -9.45, -1.32      # olijfgroene lijn over de reling
    b.buis("olijftouw", [(-9.45, 1.86, -1.17), (x, 1.92, z + 0.08), (x, 1.84, z - 0.01), (x - 0.02, 1.4, z - 0.045), (x - 0.10, 1.10, z - 0.07), (x - 0.22, 0.98, z - 0.09)], 0.016, 8)
    bos(b, "olijftouw", (x, 1.70, z + 0.02), 0.06, 4, 0.013, None, 4)
    y = float(lijn("reling", -10.2)) + 0.02      # oranje lijn: om de bolder en over het achterdek
    q = np.linspace(0, 5 * 2 * np.pi, 70)
    b.buis("roodtouw", np.stack([-10.20 + 0.095 * np.cos(q), y - 0.02 + 0.026 * q / (2 * np.pi), -1.45 + 0.095 * np.sin(q)], 1), 0.013, 7)
    k = np.array([(-10.20, -1.30), (-10.75, -1.22), (-11.12, -0.95), (-11.22, -0.55), (-11.21, 0.0), (-11.20, 0.55), (-11.05, 0.98), (-10.6, 1.28)])
    t = np.linspace(0, 1, 40)
    x, z = (np.interp(t, np.linspace(0, 1, 8), k[:, i]) for i in (0, 1))
    b.buis("roodtouw", np.stack([x, dek(x, z) + 0.016, z], 1), 0.012, 6)
    b.buis("bruin", [(-11.42, 1.47, -1.02), (-11.42, 1.47, -0.40)], 0.038, 10)      # stuurcilinder
    b.buis("staal", [(-11.42, 1.47, -0.40), (-11.42, 1.47, -0.08)], 0.018, 8)
    b.doos("zwart", (-11.50, 1.30, -0.98), (-11.33, 1.46, -0.82), 0.01)
    b.doos("zwart", (-11.66, 1.22, -0.13), (-11.36, 1.40, 0.13), 0.01)


def naam(b):
    """AVONTUUR in gele letters op de boeg, aan elke kant op zijn eigen leesrichting."""
    for kant in (-1, 1):
        def op(p, kant=kant):
            s = 10.12 - p[:, 0] if kant < 0 else 8.55 + p[:, 0]
            q, n = plek(s, lijn("reling", s) - 0.40 + p[:, 1], 0.006)
            return (q, n) if kant < 0 else (q * (1, 1, -1), n * (1, 1, -1))
        b.tekst("geel", "AVONTUUR", None, None, None, 0.225, 1.57, vet="Sans-Regular", op=op)


def maak():
    b = Bak()
    for deel in (ankerlier, kluisrand, voordek, op_de_roef, achterschip, naam):
        deel(b)
    return b
