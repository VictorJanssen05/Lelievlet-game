"""De romp van de Avontuur: huid uit de scan (vorm.json), eigen onderwaterschip, berghouten, stevens, reling en dek.

Een plek op de huid is (s, y): s is in het midden gewoon x en buigt aan de kop en de kont om een punt op de middellijn heen tot aan de steven.
"""
import json
import os

import numpy as np
from scipy.interpolate import CubicSpline, RectBivariateSpline
from shapely.geometry import Polygon

from vormen import Bak, draai, eenheid

HIER = os.path.dirname(os.path.abspath(__file__))
with open(os.path.join(HIER, "vorm.json"), encoding="utf-8") as _f:
    V = {k: np.array(v) for k, v in json.load(_f).items()}
KOP, KONT, KOP_R, KONT_R = 9.0, -8.6, 1.9, 1.8
S0, S1 = KONT - np.pi / 2 * KONT_R, KOP + np.pi / 2 * KOP_R
DIEP = 0.66                      # m, de vlakke bodem: zo weegt hij 45 ton (Victor, 2026-12-28)
HAK = 0.87                       # m, onderkant van scheg, roer en schroef: de diepgang uit de meetbrief
VIN = (9.09, 9.94)               # m, achterkant en onderste punt voor van de loefbijter, geschat van die foto: 0,85 m lang, 0,33 m onder de bodem
VOOR_OP = 0.10                   # m, zoveel loopt de bodem naar de loefbijter toe op: dan kloppen de foto en de diepgang samen
AS_Y = -0.42                     # m, hart van de schroefas
VERF = ((-11.5, 0.17), (-4.0, 0.15), (4.0, 0.17), (8.0, 0.21), (12.0, 0.24))      # bovenkant van de zwarte onderkant
_vlak = RectBivariateSpline(V["s"], V["v"], V["r"], kx=3, ky=3)
# het dek, gemeten aan de zijkant bij het boord; op het voordek loopt het naar het midden 14 cm op
_DEK = np.array([(-11.6, 1.08), (-11.2, 1.04), (-10.6, 0.95), (-10.0, 0.87), (-9.4, 0.81), (-8.8, 0.78), (-8.2, 0.757), (-7.6, 0.742), (-7.0, 0.735), (-4.0, 0.732), (-2.2, 0.765), (-1.0, 0.788), (0.2, 0.809), (1.4, 0.829),
                 (2.6, 0.864), (3.8, 0.90), (5.0, 0.936), (6.2, 1.003), (7.0, 1.06), (8.0, 1.153), (9.2, 1.275), (10.0, 1.36), (10.6, 1.44), (11.2, 1.51), (11.8, 1.58)])
STEVEN = [(11.735, 1.985), (11.70, 1.82), (11.65, 1.67), (11.60, 1.53), (11.54, 1.38), (11.47, 1.23), (11.40, 1.09), (11.33, 0.94), (11.27, 0.79), (11.19, 0.65), (11.09, 0.50), (10.99, 0.355), (10.88, 0.21), (10.78, 0.063),
          (10.62, -0.115), (10.37, -0.39), (VIN[1], -HAK)]      # recht door tot onderaan de loefbijter (foto van Victor op de helling, 2026-12-29)
# om het hek is de band op het oog nagemeten: s, onderkant, bovenkant
HEK = np.array([(-11.43, 1.065, 1.155), (-11.2, 1.00, 1.14), (-11.1, 0.95, 1.12), (-10.9, 0.845, 1.03), (-10.65, 0.70, 0.86), (-10.45, 0.61, 0.79)])
SPUIGAT = (4.7, 3.05, 1.15, -1.0, -2.65, -4.57, -6.2, -8.0, -9.57)


def lijn(naam, s):
    """Reling of band op plek s; voorbij wat de scan zag loopt hij recht door."""
    y = V[naam]
    if naam == "reling":
        return np.interp(s, np.r_[V["s"], S1], np.r_[y, 1.97])
    goed = (V["s"] > -10.2) & (V["s"] < 11.5)
    a, b = np.r_[HEK[:, 0], V["s"][goed]], np.r_[HEK[:, 1 if naam == "band_onder" else 2], y[goed]]
    return np.where(s > a[-1], b[-1] + (s - a[-1]) * (b[-1] - b[-4]) / (a[-1] - a[-4]), np.interp(s, a, b))


def straal(s, y):
    s, y = np.broadcast_arrays(np.asarray(s, float), np.asarray(y, float))
    r = _vlak.ev(np.clip(s, V["s"][0], V["s"][-1]), np.clip(y / lijn("reling", s), 0.0, 1.0))
    for eind, om, maat in ((V["s"][0], KONT, KONT_R), (V["s"][-1], KOP, KOP_R)):      # voorbij de laatste meting recht naar de steven
        voorbij = (s - eind) * np.sign(om) > 0
        r = np.where(voorbij, r * np.sin(abs(eind - om) / maat) / np.sin(np.clip(np.abs(s - om) / maat, 0.1, np.pi / 2)), r)
    return r


def leg(s, r, y):
    """Punt aan bakboord, r m van het midden."""
    s, r, y = np.broadcast_arrays(*(np.asarray(q, float) for q in (s, r, y)))
    h = np.where(s > KOP, (s - KOP) / KOP_R, np.where(s < KONT, (KONT - s) / KONT_R, 0.0))
    x = np.where(s > KOP, KOP + r * np.sin(h), np.where(s < KONT, KONT - r * np.sin(h), s))
    return np.stack([x, y, -r * np.cos(h)], -1)


def plek(s, y, uit=0.0):
    """Punt op de huid aan bakboord en de richting naar buiten; uit: zoveel m erbuiten."""
    s, y = np.broadcast_arrays(np.asarray(s, float), np.asarray(y, float))
    e = 0.02
    p = leg(s, straal(s, y), y)
    a = leg(s + e, straal(s + e, y), y) - leg(s - e, straal(s - e, y), y)
    b = leg(s, straal(s, y + e), y + e) - leg(s, straal(s, y - e), y - e)
    n = eenheid(np.cross(b, a))
    return p + n * np.asarray(uit, float)[..., None], n


def dek(x, z):
    """Hoogte van het dek."""
    voor = np.clip((np.asarray(x, float) - 6.4) / 0.8, 0.0, 1.0)
    return np.interp(x, _DEK[:, 0], _DEK[:, 1]) + 0.135 * voor * (1.0 - np.minimum(np.abs(z) / 1.6, 1.15) ** 2)


_rs = np.linspace(S0, S1, 400)
_rand = leg(_rs, straal(_rs, lijn("reling", _rs) - 0.10), 0.0)


def breed(x):
    """Halve breedte van het schip bij de reling, op x."""
    return np.interp(x, _rand[:, 0], -_rand[:, 2], left=0.0, right=0.0)


def huid(b):
    s = np.unique(np.r_[np.linspace(S0, KONT, 22), np.linspace(KONT, KOP, 70), np.linspace(KOP, S1, 26)])
    boven = np.linspace(0.0, 1.0, 15)
    g = np.array([leg(s, straal(s, lijn("reling", s) * f), lijn("reling", s) * f) for f in boven])
    # onder water: vol in het midden, scherp naar de stevens; achter loopt de bodem op naar de schroef
    macht = np.interp(s, [S0, -10.4, KONT, -6.0, 0.0, 6.0, KOP, 10.6, S1], [1.02, 1.15, 2.0, 4.0, 6.0, 5.0, 2.8, 1.7, 1.45])
    r0 = straal(s, 0.0)
    g[0] = leg(s, r0, 0.0)
    diep = DIEP - VOOR_OP * np.interp(s, np.linspace(6.0, KOP, 9), 0.5 - 0.5 * np.cos(np.linspace(0.0, np.pi, 9)))
    onder = []
    for f in np.linspace(0.0, 1.0, 13)[1:]:
        h = f * np.pi / 2
        onder.append(leg(s, r0 * np.cos(h) ** (2 / macht) if f < 1 else 0.0 * s, -diep * np.sin(h) ** (2 / macht)))
    g = np.concatenate([np.array(onder)[::-1], g])

    def verf(p):
        return np.interp(p[:, 0], *zip(*VERF)) - p[:, 1]

    def geel(p):      # het gele vlak om de achtersteven
        z = np.abs(p[:, 2])
        return np.where(p[:, 0] < -9.0, np.where(p[:, 1] > 1.0, 0.68 - z, 0.57 - np.hypot(z, (1.0 - p[:, 1]) * 1.72)), -1.0)

    b.snij("rood", g, [("onderwater", verf), ("geel", geel)], om=True)


def strook(b, stof, s, onder, boven, profiel):
    """Een lat over de huid: profiel is [(deel van onder naar boven, m uit de huid)]."""
    s = np.asarray(s, float)
    o, h = np.broadcast_to(onder, s.shape), np.broadcast_to(boven, s.shape)
    b.net(stof, np.array([plek(s, o + (h - o) * f, np.full(s.shape, float(d)))[0] for f, d in profiel]), om=True)


def banden(b):
    """Geel berghout; voor en achter is het dubbel, met een zwarte lat ertussen."""
    s = np.linspace(S0 + 0.05, 11.72, 154)
    o, h = lijn("band_onder", s) - 0.008, lijn("band_boven", s) + 0.008
    strook(b, "geel", s, o, h, [(0, -0.01), (0.03, 0.008), (0.5, 0.012), (0.97, 0.008), (1, -0.01)])
    for a, e in ((-10.9, -4.25), (6.2, 11.72)):
        s = np.linspace(a, e, 50)
        o, h = lijn("band_onder", s), lijn("band_boven", s)
        taps = np.minimum(1.0, np.minimum(s - a, e - s) / 0.06 + 0.25)
        midden, half = (o + h) / 2, (h - o) * 0.17 * taps
        strook(b, "zwart", s, midden - half, midden + half, [(0, 0.0), (0.12, 0.018), (0.5, 0.024), (0.88, 0.018), (1, 0.0)])
        for f in (0.17, 0.83):      # de twee gele latten staan ook iets bol
            q = o + (h - o) * f
            strook(b, "geel", s, q - 0.022, q + 0.022, [(0, 0.008), (0.25, 0.015), (0.75, 0.015), (1, 0.006)])
    klampen(b)


def klampen(b):
    """De gele klampen: van de zijkant van de voorsteven met een bocht naar de band op de huid."""
    t = np.linspace(0, 1, 15)
    mid = CubicSpline([0, 0.3, 0.62, 1], [(11.60, 1.775, -0.070), (11.50, 1.705, -0.115), (11.43, 1.655, -0.215), (11.40, 1.620, -0.345)])(t)
    half = np.interp(t, [0, 0.3, 1], [0.075, 0.070, 0.062])
    n = np.cross(np.gradient(mid, axis=0), (0, 1, 0))
    n = eenheid(n * -np.sign(n[:, 2:]))
    diep = np.interp(t, [0, 0.35, 1], [0.03, 0.12, 0.10])
    rij = [(-1, -1.0), (-0.012, -1.0), (0.0, -0.86), (0.006, 0.0), (0.0, 0.86), (-0.012, 1.0), (-1, 1.0)]
    g = np.array([mid + n * (np.maximum(d, -diep) if d > -1 else -diep)[:, None] + np.stack([0 * t, half * h, 0 * t], 1) for d, h in rij])
    b.net("geel", g)
    for k, f in ((0, [0, 1]), (-1, [1, 0])):
        b.erbij("geel", g[:, k], [[0, i + f[0], i + f[1]] for i in range(1, 6)])


def naden(b):
    """Overlappende platen: een smal randje dat het licht vangt."""
    for a, e, lager in ((7.2, 11.75, 0.19), (8.0, 11.7, 0.44), (9.0, 11.6, 0.70), (-10.5, -8.2, 0.16), (-10.5, -8.9, 0.36), (-3.2, 6.3, -0.42)):
        s = np.linspace(a, e, 40)
        y = lijn("band_onder", s) - lager
        if a > 0 or a < -5:
            y = np.maximum(y, np.interp(s, *zip(*VERF)) + 0.03)
        strook(b, "rood", s, y - 0.007, y + 0.007, [(0, -0.002), (0.2, 0.006), (1, -0.002)])
    for x in SPUIGAT:      # halfronde gaten waar het dekwater uit loopt
        y = float(lijn("reling", x)) - 0.205
        h = np.linspace(0, np.pi, 9)
        p, n = plek(x + np.cos(h) * 0.062, y + np.sin(h) * 0.05, np.full(9, 0.004))
        b.erbij("rubber", p, [[0, i + 1, i] for i in range(1, 8)], n=n)


def reling(b):
    s = np.unique(np.r_[np.linspace(S0, KONT, 24), np.linspace(KONT, KOP, 50), np.linspace(KOP, S1, 28)])
    top = lijn("reling", s)
    r = straal(s, top)
    rij = [(-0.02, -0.077), (0.012, -0.074), (0.014, -0.012), (0.010, 0.0), (-0.085, 0.0), (-0.090, -0.008), (-0.088, -0.035), (-0.030, -0.040)]
    b.net("zwart", np.array([leg(s, (straal(s, top + h) if h < -0.05 else r) + d, top + h) for d, h in rij]), om=True)
    voet = dek(leg(s, r, 0)[:, 0], 1.6) - 0.02      # de binnenkant tot op het dek
    b.net("zwart", np.array([leg(s, r - 0.030, top - 0.04), leg(s, straal(s, voet) - 0.035, voet)]), om=True)


def vloer(b):
    """Het dek van tranenplaat, van boord tot boord."""
    x = np.unique(np.r_[np.linspace(_rand[:, 0].min() + 0.03, -10.0, 14), np.linspace(-10.0, 9.6, 50), np.linspace(9.6, _rand[:, 0].max() - 0.03, 16)])
    w = np.maximum(breed(x) - 0.03, 0.0)
    g = np.array([np.stack([x, dek(x, w * t), w * t], 1) for t in np.linspace(-1, 1, 15)])
    b.net("dekplaat", g, om=True, uv=g.reshape(-1, 3)[:, [0, 2]])
    for x0, x1, z0, z1 in ((8.85, 10.1, 0.95, 1.42), (8.75, 10.15, -1.50, -0.95), (7.7, 7.95, -1.25, -1.05)):      # hier is de verf eraf gelopen
        u, t = np.meshgrid(np.linspace(x0, x1, 6), np.linspace(z0, z1, 4))
        g = np.stack([u, dek(u, t) + 0.0025, t], -1)
        b.net("dekplaat_sleet", g, om=True, uv=g.reshape(-1, 3)[:, [0, 2]])


def stevens(b):
    voor = np.array(STEVEN)
    achter = [(x - (0.30 if y > 0.2 else 0.42 if y > -0.1 else 0.13), y) for x, y in STEVEN[::-1]]      # onderaan een balk van 13 cm voor de loefbijter langs
    b.plaat("zwart", Polygon([*voor, *achter]).buffer(0), (0, 0, 0.065), (1, 0, 0), (0, 1, 0), dik=0.13)
    b.doos("zwart", (11.32, 1.945, -0.075), (11.745, 1.99, 0.075))
    b.doos("wit", (11.22, 1.965, -0.03), (11.60, 1.994, 0.03), 0.002)
    b.doos("wit", (11.20, 1.955, -0.32), (11.27, 1.980, 0.32), 0.002)
    b.draaivorm("zwart", [(1.9, 0.042), (2.185, 0.042), (2.185, 0.0)], (11.60, 0, 0), hoeken=14)
    b.draaivorm("geel", [(2.185, 0.043), (2.197, 0.040), (2.200, 0.0)], (11.60, 0, 0), hoeken=14)
    # achtersteven: zwarte plaat tussen romp en roer, boven water geel
    plaat = Polygon([(-11.10, 0.15), (-11.62, 0.15), (-11.735, 1.24), (-11.35, 1.24)])
    b.plaat("zwart", plaat.intersection(Polygon([(-12, -1), (-10, -1), (-10, 0.69), (-12, 0.69)])), (0, 0, 0.04), (1, 0, 0), (0, 1, 0), dik=0.08)
    b.plaat("geel", plaat.intersection(Polygon([(-12, 0.69), (-10, 0.69), (-10, 2), (-12, 2)])), (0, 0, 0.04), (1, 0, 0), (0, 1, 0), dik=0.08)
    for y in (0.40, 1.08):      # vingerlingen van het roer
        b.draaivorm("zwart", [(y - 0.05, 0.0), (y - 0.05, 0.058), (y + 0.05, 0.058), (y + 0.05, 0.0)], (-11.76, 0, 0), hoeken=12)


def onderwater(b):
    """Loefbijter voor, scheg en hak met de schroefas achter: onder water is er geen scan, dit volgt het oude model. Scheg en loefbijter steken onder de vlakke bodem (DIEP) uit, tot HAK."""
    # Loefbijter: een plaat die recht doorloopt vanuit de steven, met een vlakke onderkant en een rechte achterkant, en met een offerblok aan beide kanten
    vin = Polygon([(10.70, -0.03), (VIN[1], -HAK), (VIN[0], -HAK), (VIN[0], -0.40), (9.8, -0.03)])
    for z in (-0.04, 0.04):
        b.doos("staal", (9.48, -0.70, z - 0.02), (9.66, -0.64, z + 0.02))
    b.plaat("onderwater", vin, (0, 0, 0.025), (1, 0, 0), (0, 1, 0), dik=0.05)
    scheg = Polygon([(-6.6, -0.8 * DIEP), (-6.8, -DIEP - 0.02), (-8.6, -HAK), (-11.78, -HAK), (-11.78, -0.842), (-10.78, -0.842), (-10.64, -0.62), (-10.64, -0.28), (-10.80, -0.02), (-11.30, 0.06), (-11.66, 0.16), (-11.0, 0.16), (-9.4, -0.40)])
    b.plaat("onderwater", scheg.buffer(0), (0, 0, 0.045), (1, 0, 0), (0, 1, 0), dik=0.09)
    b.buis("onderwater", [(-10.1, AS_Y, 0), (-10.66, AS_Y, 0)], [0.05, 0.095], 14)
    b.plaat("onderwater", Polygon([(-11.70, -HAK), (-11.82, -HAK), (-11.82, 0.2), (-11.70, 0.2)]), (0, 0, 0.03), (1, 0, 0), (0, 1, 0), dik=0.06)
    for x in (-6.0, -2.0, 2.0, 6.0):      # offerblokken tegen het roesten
        b.doos("staal", (x, 0.04 - DIEP, -1.42), (x + 0.32, 0.10 - DIEP, -1.30), m=draai((1, 0, 0), 0.6), om=(x, 0.07 - DIEP, -1.36))


def maak():
    kant, uit = Bak(), Bak()
    for deel in (huid, banden, naden, reling):
        deel(kant)
    uit.neem(kant)
    uit.spiegel(kant)
    vloer(uit)
    stevens(uit)
    onderwater(uit)
    return uit
