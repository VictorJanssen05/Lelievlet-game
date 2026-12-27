"""Zeiljachten, valken, sloepen en boten onder een dekzeil."""
import numpy as np

from uitrusting import bank, buiskap, buitenboord, reling, stootwillen, stuur, tent, tuig
from vormen import A, Kap, Romp


def _kajuit(bt, l, b, k, y, h, x0, x1, ramen, lijst=None, punt=0.30):
    q = Kap(x0 * l, x1 * l, lambda x: b * 0.355 - b * 0.19 * np.clip((x - x0 * l) / ((x1 - x0) * l), 0, 1) ** 2, y, lambda x: h * np.clip((x1 * l + 0.05 - x) / (punt * (x1 - x0) * l), 0.04, 1) ** 0.8, 0.13, 0.14, 0.10)
    q.bouw(bt, k["opbouw"], np.linspace(x0 * l, x1 * l, 9))
    for a, c in ramen:
        for s in (-1, 1):
            q.lap(bt, a * l, c * l, s * 0.40, s * 0.85, "glas", lijst=lijst)
    m = x0 * l - 0.012      # de ingang met luik
    bt.vlak(A([[m, y - 0.35, -0.27], [m, y - 0.35, 0.27], [m, y + h * 0.95, 0.24], [m, y + h * 0.95, -0.24]]), k["hout"], A([m + 1, y, 0]))
    bt.doos([x0 * l + 0.45, y + h * 1.09, 0], [0.42, 0.025, 0.30], k["luik"])
    return q


def zeiljacht(bt, l, b, k, g):
    """Modern polyester zeiljacht: strakke kajuit, buiskap, rolfok, stuurwiel op de grotere."""
    e = l / 8.0
    r = Romp(l, b, 0.80 * e ** 0.6, 0.78, 0.20 * e, 2.1, 0.09)
    r.bouw(bt, k["romp"], k["onder"], k["bies"], k["streep"], k["rand"], 0.02)
    laag, y = 0.30 * e, r.vrij
    r.dekvlak(bt, k["dek"], (0.06, 0.37, laag, 0.17 * b), k["vloer"], "wit")
    h = 0.40 * e ** 0.5
    _kajuit(bt, l, b, k, y - 0.01, h, -0.13, 0.28, [(-0.09, 0.00), (0.02, 0.09)][:1 + int(g.random() < 0.7)] if g.random() < 0.6 else [(-0.10, 0.12)])
    bt.doos([0.33 * l, float(r.dek(0.83)) + 0.05, 0], [0.24, 0.03, 0.24], "helder")
    top = l * g.uniform(1.18, 1.32) + 0.8
    tuig(bt, r, 0.09 * l, y + h, top, 0.40 * l, y + h + 0.75, k["doek"], False, g.choice([k["doek"], "dzeil", "dmarine", None], p=[0.5, 0.2, 0.1, 0.2]))
    if g.random() < 0.65:
        buiskap(bt, -0.05 * l, 0.13 * l, b * 0.34, y + h * 0.75, 0.55, k["doek"])
    for s in (-1, 1):
        w = r.rand(r.t(-0.16 * l), s, 0.10 * b)
        bt.buis([w, w + [0, 0.17, 0]], [0.07, 0.055], "rvs", 8, True)
    if l > 9 and g.random() < 0.8:
        bt.doos([-0.36 * l, laag + 0.42, 0], [0.09, 0.42, 0.11], "wit"), stuur(bt, -0.36 * l - 0.13, laag + 0.85, 0, 0.42)
    else:
        bt.buis([[-0.47 * l, y + 0.14, 0], [-0.36 * l, y + 0.22, 0]], 0.02, "mahonie", 5)
    reling(bt, r, 0.84, 0.985, 0.55, 3), reling(bt, r, 0.06, 0.84, 0.55, 5, False, True), reling(bt, r, 0.01, 0.06, 0.55, 2, False)
    stootwillen(bt, r, (0.30, 0.55), k["wil"])


def klassiek(bt, l, b, k, g):
    """Klassiek houten jacht: lange overhangen, gelakte kajuit, houten mast en een bruin of crème zeil."""
    e = l / 8.0
    r = Romp(l, b * 0.92, 0.62 * e ** 0.6, 0.48, 0.38 * e, 1.9, 0.18)
    r.bouw(bt, g.choice(["mahonie", "wit", "marine", "groen", "creme"], p=[0.3, 0.25, 0.2, 0.15, 0.1]), k["onder"], k["bies"], "goud" if g.random() < 0.6 else None, "mahonie", 0.03)
    y = r.vrij
    r.dekvlak(bt, "teak" if g.random() < 0.6 else "dekcreme", (0.10, 0.36, 0.22, 0.17 * b), "teak", "mahonie")
    k = {**k, "opbouw": "mahonie", "hout": "mahonie", "luik": "mahonie"}
    h = 0.36 * e ** 0.5
    _kajuit(bt, l, b * 0.86, k, y - 0.01, h, -0.14, 0.20, [(-0.10, -0.045), (-0.02, 0.035), (0.06, 0.11)], "goud", 0.12)
    tuig(bt, r, 0.10 * l, y + h, l * g.uniform(1.10, 1.25) + 0.6, 0.45 * l, y + h + 0.6, g.choice(["dzand", "drood", "dcreme", "dgroen"]), True, None)
    bt.buis([[-0.48 * l, y + 0.12, 0], [-0.34 * l, y + 0.22, 0]], 0.022, "vuren", 5)
    stootwillen(bt, r, (0.32, 0.56), "rwit")


def tentjacht(bt, l, b, k, g):
    """Zeiljacht met een kuiptent onder de giek door."""
    e = l / 8.0
    r = Romp(l, b, 0.78 * e ** 0.6, 0.74, 0.28 * e, 2.3, 0.11)
    r.bouw(bt, k["romp"], k["onder"], k["bies"], k["streep"], k["rand"], 0.03)
    r.dekvlak(bt, k["dek"])
    y, h = r.vrij, 0.42 * e ** 0.5
    _kajuit(bt, l, b, k, y - 0.01, h, -0.10, 0.27, [(-0.06, 0.01), (0.04, 0.11)], "alu")
    tuig(bt, r, 0.10 * l, y + h, l * 1.22 + 0.7, 0.40 * l, y + 1.45, k["doek"], False, g.choice([k["doek"], None]))
    tent(bt, -0.44 * l, -0.07 * l, b * 0.33, b * 0.36, y, 1.18, k["doek"], 3, 0.6)
    reling(bt, r, 0.82, 0.985, 0.55, 3)
    stootwillen(bt, r, (0.28, 0.52), k["wil"])


def valk(bt, l, b, k, g):
    """Open zeilboot: gelakt hout of polyester, met of zonder dektent over de giek."""
    e, hout = l / 6.5, g.random() < 0.45
    r = Romp(l, b, 0.50 * e, 0.66, 0.24 * e, 2.2, 0.10)
    romp = g.choice(["mahonie", "groen", "marine", "wit"], p=[0.35, 0.2, 0.2, 0.25]) if hout else k["romp"]
    r.bouw(bt, romp, k["onder"], "wit" if romp != "wit" else "marine", None, "mahonie" if hout else k["rand"], 0.03)
    r.dekvlak(bt, "mahonie" if hout else k["dek"], (0.12, 0.57, 0.14, 0.12 * b), "grijsteak", "mahonie" if hout else "dekgrijs")
    y, bank_ = r.vrij, "vuren" if hout else "wit"
    for s in (-1, 1):
        t = np.linspace(0.15, 0.55, 6)
        a, c = r.rand(t, s, 0.14 * b, -0.18), r.rand(t, s, 0.34 * b, -0.18)
        bt.net(np.stack([a, c]), bank_, A([0, -9, 0])), bt.net(np.stack([c, c - [0, 0.05, 0]]), bank_, c * [1, 1, 3])
    bt.doos([-0.02 * l, y - 0.12, 0], [0.12, 0.025, b * 0.37], bank_)
    huik = g.choice([k["doek"], "dblauw", "dgroen", "drood", "dzand"])
    top = l * 1.12 + 0.3
    tuig(bt, r, 0.12 * l, y, top, 0.46 * l, y + 0.62, huik, hout)
    if g.random() < 0.35:      # winterzeil als een tent over de giek
        u, s = np.linspace(0.04, 0.60, 8)[:, None], np.linspace(-1, 1, 7)[None]
        nok = y + 0.74
        rand = r.rand(u, 1.0, -0.05, -0.10)
        p = np.stack(np.broadcast_arrays(r.x(u), rand[..., 1] + (nok - rand[..., 1]) * (1 - np.abs(s)) ** 0.85, s * rand[..., 2]), -1)
        bt.net(p, huik, p * [1, 1, 0] - [0, 1, 0])
        for i in (0, -1):
            bt.vlak(p[i], huik, p[i].mean(0) * [1, 1, 0] + [1 if i == 0 else -1, 0, 0])
    bt.buis([[-0.49 * l, y + 0.18, 0], [-0.32 * l, y + 0.26, 0]], 0.02, "vuren", 5)
    bt.doos([-0.52 * l, 0.18, 0], [0.09, 0.42, 0.018], "mahonie" if hout else "wit")
    stootwillen(bt, r, (0.36,), k["wil"])


def sloep(bt, l, b, k, g):
    """Open sloep: dikke kabelaring of hout langs de rand, kussens rondom en een stuurconsole of een motorkist."""
    e = l / 5.6
    r = Romp(l, b, 0.56 * e ** 0.7, 0.80, 0.30 * e, 2.9, 0.05)
    r.bouw(bt, k["romp"], k["onder"], k["bies"], None, g.choice(["dtouw", "mahonie", "rzwart", "teak"], p=[0.45, 0.25, 0.15, 0.15]), 0.065)
    laag, y = 0.15, r.vrij
    r.dekvlak(bt, g.choice(["teak", "grijsteak", k["dek"]]), (0.05, 0.80, laag, 0.12), "teak", g.choice(["lichtgrijs", "creme", "wit"]))
    for s in (-1, 1):      # bank rondom
        t = np.linspace(0.08, 0.77, 8)
        a, c = r.rand(t, s, 0.15), r.rand(t, s, 0.15 + 0.17 * b)
        for p in (a, c):
            p[:, 1] = laag + 0.30
        dik = A([0, 0.08, 0])
        bt.net(np.stack([a + dik, c + dik]), k["kussen"], A([0, -9, 0])), bt.net(np.stack([c + dik, c, c * [1, 0, 1] + [0, laag, 0]]), "vuren", c * [1, 1, 3] )
    bank(bt, [-0.41 * l, laag + 0.15, 0], [0.20, 0.15, float(r.half(0.1)) - 0.18], k["kussen"], "vuren")
    if g.random() < 0.6:
        x, z = -0.12 * l, float(r.half(0.4)) * 0.35
        q = Kap(x - 0.20, x + 0.22, 0.28, laag, lambda v: 0.86 * np.clip((x + 0.42 - v) / 0.4, 0.4, 1), 0.06)
        n = len(bt.stuk)
        q.bouw(bt, g.choice(["wit", "mahonie", k["romp"]]))
        for i in range(n, len(bt.stuk)):
            bt.stuk[i][0][:, 2] += z
        stuur(bt, x - 0.27, laag + 0.72, z)
    else:
        bt.doos([-0.10 * l, laag + 0.24, 0], [0.45, 0.24, 0.30], "mahonie", "teak")
        bt.buis([[-0.47 * l, y + 0.10, 0], [-0.33 * l, y + 0.20, 0]], 0.022, "vuren", 5)
    if g.random() < 0.35:
        buitenboord(bt, r, "rzwart", 0.9)
    if g.random() < 0.35:
        buiskap(bt, 0.20 * l, 0.20 * l, b * 0.40, y, 0.62, k["doek"])
    stootwillen(bt, r, (0.28, 0.60), k["wil"], g.random() < 0.3)


def onder_zeil(bt, l, b, k, g):
    """Boot onder een strak dekzeil, over een nok of over de beugels van een sloep."""
    r = Romp(l, b, 0.54 * (l / 6) ** 0.6, 0.78, 0.24, 2.4, 0.09)
    r.bouw(bt, k["romp"], k["onder"], k["bies"], None, k["rand"])
    r.dekvlak(bt, k["dek"])
    nok, scherp, golf = g.uniform(0.30, 0.62), g.uniform(0.75, 1.9), g.integers(3, 6)
    t, s = np.linspace(0, 1, 21)[:, None], np.concatenate([[-1.0], np.linspace(-1, 1, 9), [1.0]])[None]
    hoog = 0.10 + nok * np.sin(np.clip(t * 0.98 + 0.14, 0, 0.985) * np.pi) ** 0.8 - 0.035 * np.abs(np.sin(t * np.pi * golf)) * (1 - np.abs(s)) - 0.05 * np.abs(np.sin(t * np.pi * golf)) * np.abs(s) * (1 - np.abs(s)) * 2
    p = np.stack(np.broadcast_arrays(r.x(t), r.dek(t) + 0.02 + hoog * (1 - np.abs(s) ** scherp), s * (r.half(t) + 0.055)), -1).copy()
    p[:, [0, -1], 1] -= 0.14 + 0.03 * np.sin(np.arange(21) * 1.9)[:, None]
    bt.net(p, k["doek"], p * [1, 1, 0] - [0, 1, 0])
    bt.vlak([p[0, 1] * [1, 1, 0], *p[0, 1:-1]], k["doek"], A([0, p[0, 5, 1], 0]))      # vanuit het midden: de nok is hol
    if g.random() < 0.3:
        buitenboord(bt, r, "rzwart", 0.9)
    stootwillen(bt, r, (0.35, 0.6), k["wil"])
