"""Wat er op het dek van de Avontuur staat en vastzit: lange roef, onderbouw van de stuurhut, roef achter, met ramen, luiken, relingen en letters."""
import numpy as np
from shapely.geometry import Polygon, box

from romp import dek
from vormen import Bak, draai, rond, vul

PATRIJS = (4.30, 2.83, 1.35, -0.15, -1.62, -3.09)      # m, de ronde ramen aan elke kant
ROEF = (-4.92, 6.86)                                   # m, lange roef van en tot
# lange roef: x, halve breedte onder en boven, hoogte van de dakrand
_ROEF = np.array([(-4.92, 1.385, 1.330, 1.655), (-4.0, 1.415, 1.360, 1.660), (-2.4, 1.460, 1.400, 1.675), (0.0, 1.490, 1.425, 1.705), (2.4, 1.505, 1.440, 1.755), (4.4, 1.500, 1.440, 1.825), (6.86, 1.465, 1.410, 1.925)])
ACHTER = (-11.02, -7.13)
_KAP = np.array([(-11.02, 1.795), (-10.6, 1.782), (-9.4, 1.715), (-8.2, 1.655), (-7.13, 1.612)])
BASIS = 1.27                                           # m, bovenkant van de rode onderbouw


def roef(x):
    return [np.interp(x, _ROEF[:, 0], _ROEF[:, k]) for k in (1, 2, 3)]


def kap(x, z):
    """Dak van de lange roef: 9 cm bol."""
    _, w, h = roef(x)
    return h + 0.085 * (1.0 - np.minimum(np.abs(z) / w, 1.0) ** 2)


def wand(x, y, kant):
    """Punt op de zijwand van de lange roef en de richting naar buiten."""
    onder, boven, h = roef(x)
    voet = dek(x, 1.5)
    z = onder + (boven - onder) * (y - voet) / (h - voet)
    n = np.stack([np.zeros_like(z), np.full_like(z, 0.075), np.full_like(z, kant)], -1)
    return np.stack([np.broadcast_to(x, z.shape), np.broadcast_to(y, z.shape), z * kant], -1), n / np.linalg.norm(n, axis=-1, keepdims=True)


def patrijspoort(b, plek, n, r=0.165):
    plek, n = np.asarray(plek, float), np.asarray(n, float) / np.linalg.norm(n)
    b.draaivorm("bruin", [(-0.01, r), (0.016, r), (0.024, r - 0.012), (0.022, r - 0.030)], plek, n, 28)
    b.draaivorm("rubber", [(0.022, r - 0.028), (0.020, r - 0.040), (0.004, r - 0.044)], plek, n, 28)
    b.draaivorm("glas", [(0.004, r - 0.042), (0.0041, 0.0)], plek, n, 28)
    for a in np.arange(6) * np.pi / 3 + 0.3:
        u = np.cross(n, (0, 1, 0))
        b.draaivorm("bruin", [(0.02, 0.009), (0.030, 0.007), (0.031, 0.0)], plek + (u * np.cos(a) + np.cross(u, n) * np.sin(a)) * (r - 0.018), n, 6)


KNIK = -9.8      # x waar de zijwand van de roef achter naar binnen buigt


def raam(b, x0, x1, y0, y1, op, glas):
    """Raam met ronde hoeken in een rubber rand; op legt (x, y) op de wand."""
    vlak = rond(x0, y0, x1, y1, 0.075)
    for stof, g, uit in (("rubber", vlak.buffer(0.028).difference(vlak.buffer(-0.006)), 0.014), (glas, vlak, 0.005)):
        stukken = [g.intersection(box(a, -9, e, 9)) for a, e in ((-99, KNIK), (KNIK, 99))]      # de wand maakt daar een knik
        for deel in [d for s in stukken for d in getattr(s, "geoms", [s]) if d.area > 1e-6]:
            p, f, ringen = vul(deel)
            q, n = op(p, uit)
            b.erbij(stof, q, f if n[0, 2] > 0 else f[:, ::-1], n=n)
            if stof == "rubber":
                d, _ = op(p, 0.0)
                for a, e in ringen:
                    rand = np.r_[np.arange(a, e), a]
                    b.net(stof, np.stack([d[rand], q[rand]]), om=n[0, 2] < 0)


def lange_roef(b):
    x = np.r_[np.linspace(ROEF[0], ROEF[1], 25)]
    onder, boven, h = roef(x)
    for kant in (-1, 1):
        g = np.stack([np.stack([x, dek(x, 1.5) - 0.02, onder * kant], 1), np.stack([x, h, boven * kant], 1)])
        b.net("creme", g, om=kant < 0)
        s = Bak()      # afgeronde dakrand met een regengootje
        s.net("creme", np.array([np.stack([x, h + y, (boven + d) * kant], 1) for d, y in ((0.004, -0.045), (0.022, -0.035), (0.022, -0.008), (0.006, 0.008), (-0.03, 0.012), (-0.036, -0.02))]), om=kant < 0)
        b.neem(s)
        for q in PATRIJS:
            p, n = wand(q, float(np.interp(q, [-3.1, 4.3], [1.305, 1.435])), kant)
            patrijspoort(b, p, n)
        for q in np.arange(-4.3, 5.2 if kant > 0 else 6.4, 0.95):      # voetjes van de handreling
            b.buis("bruin", [(q, float(kap(q, 1.33)) - 0.01, 1.33 * kant), (q, float(kap(q, 1.33)) + 0.045, 1.33 * kant)], 0.010, 6, doppen=False)
        q = np.linspace(-4.75 if kant > 0 else -3.95, 5.25 if kant > 0 else 6.3, 24)
        b.buis("bruin", np.stack([q, kap(q, 1.33) + 0.05, np.full(24, 1.33 * kant)], 1), 0.014, 8)
    t = np.linspace(-1, 1, 13)
    b.net("creme", np.array([np.stack([x, kap(x, boven * k), boven * k], 1) for k in t]), om=True)
    for q, om in ((ROEF[0], False), (ROEF[1], True)):
        w0, w1, _ = roef(q)
        voet = float(dek(q, 1.5)) - 0.02
        rand = [(-w0, voet), (w0, voet)] + [(w1 * k, float(kap(q, w1 * k))) for k in t[::-1]]
        if om:
            b.plaat("creme", Polygon([(-z, y) for z, y in rand]), (q, 0, 0), (0, 0, -1), (0, 1, 0))
        else:
            b.plaat("creme", Polygon(rand), (q, 0, 0), (0, 0, 1), (0, 1, 0))
    for z in (-0.80, 0.82):
        patrijspoort(b, (ROEF[1], 1.54, z), (1, 0, 0), 0.19)


def luik(b, x0, x1, kant, z0):
    """Ingang: een bruine plaat in de wand en een schuifluik in het dak, met de geleiders ernaast."""
    x = np.linspace(x0, x1, 5)
    y = np.stack([dek(x, 1.5) + 0.02, roef(x)[2] + 0.012])
    g = np.array([wand(x, q, kant)[0] + np.array([0, 0, 0.014 * kant]) for q in y])
    b.net("bruin", g, om=kant < 0)
    for q in (x0, (x0 + x1) / 2, x1):
        p = [wand(np.array(q), yy, kant)[0] + np.array([0, 0, 0.012 * kant]) for yy in (y[0, 0], y[1, 0])]
        b.buis("bruin", p, 0.011, 6)
    p = wand(np.array((x0 + x1) / 2 - 0.03), 1.33, kant)[0]
    b.doos("staal", p + (-0.05, -0.012, -0.01), p + (0.05, 0.012, 0.035), 0.003)
    w = roef((x0 + x1) / 2)[1]
    z = np.linspace(z0, w + 0.016, 6) * kant
    dak = np.array([np.stack([x, kap(x, q) + 0.020, np.full(5, q)], 1) for q in z])
    b.net("bruin", dak, om=kant > 0)
    b.net("bruin", np.stack([dak[0] - (0, 0.03, 0), dak[0]]), om=kant > 0)
    for q in (x0, x1):
        z = np.linspace(0.05 if kant < 0 else 0.12, w, 8) * kant
        b.buis("bruin", np.stack([np.full(8, q), kap(q, z) + 0.012, z], 1), 0.013, 6)
    m = ((x0 + x1) / 2, float(kap(x0, 1.1)) + 0.02, 1.12 * kant)
    b.buis("staal", [(m[0] - 0.05, m[1], m[2]), (m[0] - 0.05, m[1] + 0.05, m[2]), (m[0] + 0.05, m[1] + 0.05, m[2]), (m[0] + 0.05, m[1], m[2])], 0.007, 6)


def koekoek(b):
    """Lichtkap met vier ramen in het dak van de lange roef."""
    x0, x1, half, voet, nok = 0.24, 1.67, 0.515, 1.74, 2.045
    b.doos("bruin", (x0, voet, -half), (x1, voet + 0.12, half))
    for kant in (-1, 1):
        u, v = np.array((1.0, 0, 0)), np.array((0, nok - voet - 0.12, -half * kant))
        lang = np.linalg.norm(v)
        v = v / lang
        nul = np.array((0, voet + 0.12, half * kant))
        for a in (x0, (x0 + x1) / 2):
            e = a + (x1 - x0) / 2
            ruit = rond(a + 0.05, 0.05, e - 0.05, lang - 0.05, 0.10)
            lijst = box(a + 0.004, 0, e - 0.004, lang).difference(ruit)
            if kant > 0:
                b.plaat("bruin", lijst, nul, u, v, dik=0.03)
                b.plaat("glas", ruit, nul - np.cross(u, v) * 0.008, u, v)
            else:
                spiegel = lambda g: Polygon([(-x, y) for x, y in g.exterior.coords], [[(-x, y) for x, y in i.coords] for i in g.interiors])
                b.plaat("bruin", spiegel(lijst), nul, -u, v, dik=0.03)
                b.plaat("glas", spiegel(ruit), nul - np.cross(-u, v) * 0.008, -u, v)
            m = nul + v * lang / 2 + np.cross(u * kant, v) * 0.012
            b.buis("tl_rood", [m + u * (a + 0.07), m + u * (e - 0.07)], 0.006, 6)
    for x, f in ((x0 + 0.006, [0, 1, 2]), (x1 - 0.006, [2, 1, 0])):
        b.erbij("bruin", [(x, voet + 0.11, -half), (x, voet + 0.11, half), (x, nok, 0)], [f])
    b.buis("bruin", [(x0, nok, 0), (x1, nok, 0)], 0.016, 8)


def onderbouw(b):
    """Rode kast onder de stuurhut, met het scheepsnummer, en het halletje ervoor met het schuine luik en de beugel."""
    x = np.linspace(-7.14, ROEF[0], 8)
    for kant in (-1, 1):
        half = np.interp(x, [-7.14, -4.92], [1.325, 1.370])
        b.net("hutrood", np.stack([np.stack([x, dek(x, 1.5) - 0.02, (half + 0.012) * kant], 1), np.stack([x, np.full(8, BASIS), half * kant], 1)]), om=kant < 0)
        b.buis("zwart", np.stack([x, np.full(8, BASIS), half * kant], 1), 0.016, 8)
        # nummer: van voor naar achter aan bakboord, van achter naar voor aan stuurboord
        plek = ((-4.99, 1.005, -1.388), (-1, 0, -0.018)) if kant < 0 else ((-6.19, 1.005, 1.364), (1, 0, 0.018))
        b.tekst("wit", "02304822", plek[0], plek[1], (0, 1, 0), 0.185, 1.20)
    b.net("zwart", np.array([np.stack([x, np.full(8, BASIS), np.full(8, z)], 1) for z in (-1.34, -1.07)]), om=True)
    b.net("zwart", np.array([np.stack([x, np.full(8, BASIS), np.full(8, z)], 1) for z in (1.07, 1.34)]), om=True)
    b.net("zwart", np.array([[(q, BASIS, z) for q in (-5.80, ROEF[0])] for z in (-1.08, 1.08)]), om=True)
    b.doos("bruin", (-5.60, 1.36, -1.28), (-4.98, 1.385, -0.72), m=draai((0, 0, 1), -0.16), om=(-5.0, 1.36, 0))
    b.doos("bruin", (-5.55, 1.27, -0.66), (-5.02, 1.42, 0.10))
    b.doos("rubber", (-5.50, 1.42, -0.60), (-5.08, 1.50, 0.04), 0.03)
    b.doos("hutrood", (-5.66, 1.27, 0.20), (-5.30, 1.62, 0.92))
    b.buis("hutrood", [(-4.96, BASIS, -0.98), (-4.96, 1.98, -0.98), (-4.965, 2.05, -0.94), (-4.97, 2.07, -0.86), (-4.99, 2.07, -0.38), (-5.0, 2.05, -0.30), (-5.0, 1.98, -0.27), (-5.0, BASIS, -0.27)], 0.022, 8)


def omtrek(n=9, in_=0.0):
    """Omtrek van de roef achter, van stuurboord voor om de achterkant heen naar bakboord voor: (x, z)."""
    r = 0.36
    a = np.linspace(0, np.pi / 2, n)
    zij = [(-7.13, 1.36), (-8.0, 1.335), (-9.0, 1.30), (KNIK, 1.245), (-10.35, 1.18)]
    hoek = [(-11.02 + r - r * np.sin(q), 1.12 - r + r * np.cos(q)) for q in a] + [(ACHTER[0], z) for z in (0.5, 0.25, 0.08)]
    kant = zij + hoek
    alle = np.array(kant + [(x, -z) for x, z in kant[::-1]])
    alle[:, 1] -= np.sign(alle[:, 1]) * in_
    alle[:, 0] = np.maximum(alle[:, 0], ACHTER[0] + in_)
    return alle


def kaphoogte(x, z):
    return np.interp(x, _KAP[:, 0], _KAP[:, 1]) + 0.15 * (1.0 - np.minimum(np.abs(z) / 1.33, 1.0) ** 2)


def zijde(kant):
    """Legt (x, y) op de zijwand van de roef achter."""
    rand = omtrek()
    rand = rand[(rand[:, 1] > 0.6)][::-1]

    def op(p, uit):
        x, y = p[:, 0], p[:, 1]
        z = np.interp(x, rand[:, 0], rand[:, 1]) + 0.05 * (1.70 - y) / 0.9
        h = np.gradient(np.interp(np.stack([x - 0.4, x, x + 0.4]), rand[:, 0], rand[:, 1]), 0.4, axis=0)[1]
        n = np.stack([-h, np.full_like(x, 0.055), np.ones_like(x)], 1)
        n /= np.linalg.norm(n, axis=1, keepdims=True)
        return (np.stack([x, y, z], 1) + n * uit) * (1, 1, kant), n * (1, 1, kant)
    return op


def roef_achter(b):
    r = omtrek()
    boven = kaphoogte(r[:, 0], r[:, 1])
    voet = dek(r[:, 0], 1.6) - 0.03
    uit = r.copy()
    uit[:, 1] += np.sign(r[:, 1]) * 0.05 * np.minimum(np.abs(r[:, 1]), 1)
    b.net("creme", np.stack([np.c_[uit[:, 0], voet, uit[:, 1]], np.c_[r[:, 0], boven, r[:, 1]]]), om=True)
    b.buis("creme", np.c_[r[:, 0], boven + 0.004, r[:, 1]], 0.016, 8)
    half = len(r) // 2
    t = np.linspace(0, 1, 13)
    b.net("creme", np.array([[(x, float(kaphoogte(x, z * (1 - 2 * k))), z * (1 - 2 * k)) for x, z in r[:half][::-1]] for k in t[::-1]]), om=True)
    b.plaat("creme", Polygon([(-1.40, 0.7), (1.40, 0.7), (1.36, 1.612), (0.7, 1.72), (0, 1.76), (-0.7, 1.72), (-1.36, 1.612)]), (-7.13, 0, 0), (0, 0, -1), (0, 1, 0))
    for kant in (-1, 1):
        op = zijde(kant)
        for x0, x1, y0, y1, glas in ((-8.18, -7.62, 1.10, 1.44, "matglas"), (-9.19, -8.65, 1.14, 1.49, "matglas"), (-10.20, -9.68, 1.21, 1.56, "glas")):
            raam(b, x0, x1, y0, y1, op, glas)
    patrijspoort(b, (ACHTER[0], 1.555, 0.01), (-1, 0.02, 0), 0.145)
    achter = r[:len(r) // 2][::-1]      # van het midden achter naar stuurboord
    lang = np.r_[0, np.cumsum(np.linalg.norm(np.diff(achter, axis=0), axis=1))] + achter[0, 1]

    def om(y0):
        def op(p):
            t = p[:, 0] + 0.19
            x, z = (np.interp(t, lang, achter[:, k]) for k in (0, 1))
            e = np.stack([np.interp(t + 0.04, lang, achter[:, k]) - np.interp(t - 0.04, lang, achter[:, k]) for k in (0, 1)], 1)
            n = np.stack([-e[:, 1], np.zeros(len(t)), e[:, 0]], 1)
            n /= np.linalg.norm(n, axis=1, keepdims=True)
            return np.stack([x, y0 + p[:, 1], z], 1) + n * (0.008 + 0.055 * (1.8 - y0 - p[:, 1]))[:, None], n
        return op
    for tekst, y, breed in (("Avontuur", 1.60, 0.86), ("Rotterdam", 1.36, 0.94)):
        b.tekst("rubber", tekst, None, None, None, 0.165, breed, op=om(y))


def reling_achter(b):
    r = omtrek(in_=0.05)
    r[[0, -1], 0] = -7.32
    hoog = kaphoogte(r[:, 0], r[:, 1]) + np.interp(r[:, 0], [-11, -7.2], [0.15, 0.20])
    lijn = np.c_[r[:, 0], hoog, r[:, 1]]
    b.buis("bruin", lijn, 0.014, 8)
    lang = np.r_[0, np.cumsum(np.linalg.norm(np.diff(lijn, axis=0), axis=1))]
    for q in np.linspace(0.45, lang[-1] - 0.45, 15):
        p = np.array([np.interp(q, lang, lijn[:, k]) for k in range(3)])
        b.buis("bruin", [(p[0], float(kaphoogte(p[0], p[2])) - 0.01, p[2]), p], 0.011, 6, doppen=False)
    for kant in (-1, 1):      # voor buigt hij omlaag naar het gangboord
        k = lijn[0] if kant > 0 else lijn[-1]
        b.buis("bruin", [k, k + (0.10, 0.0, 0), k + (0.17, -0.05, 0.03 * kant), k + (0.18, -0.15, 0.06 * kant), (k[0] + 0.18, 0.95, k[2] + 0.09 * kant), (k[0] + 0.12, 0.90, k[2] + 0.06 * kant)], 0.014, 8)


def maak():
    b = Bak()
    lange_roef(b)
    luik(b, -4.90, -4.18, -1, 0.70)
    luik(b, 5.33, 6.10, 1, 0.78)
    koekoek(b)
    onderbouw(b)
    roef_achter(b)
    reling_achter(b)
    return b
