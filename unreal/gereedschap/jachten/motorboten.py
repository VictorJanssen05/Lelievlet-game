"""Motorboten voor de jachthavens: tentkruiser, stalen kruiser, sportboot, kotter en het grote schip."""
import numpy as np

from uitrusting import bank, buitenboord, reling, stootwillen, stuur, tent, voorruit
from vormen import A, Kap, Romp


def _ramen(bt, k, lijst, q0=0.40, q1=0.90, rand=None):
    for a, b in lijst:
        for s in (-1, 1):
            k.lap(bt, a, b, s * q0, s * q1, "glas", lijst=rand)


def _patrijs(bt, r, plekken, h, kleur="glas"):
    for t in plekken:
        for s in (-1, 1):
            hoek = np.linspace(0, 2 * np.pi, 9)[:-1]
            p = r.punten(A([t]) + 0.10 / r.l * np.cos(hoek), h + 0.075 * np.sin(hoek)) * [1, 1, s] + [0, 0, s * 0.012]
            bt.vlak(p, kleur, p.mean(0) * [1, 1, 0])


def tentkruiser(bt, l, b, k, g):
    """Polyester kruiser met stuurhuis en een zeildoeken tent over de kuip."""
    e = l / 8.5
    r = Romp(l, b, 0.80 * e ** 0.6, 0.88, 0.40 * e, 2.4)
    r.bouw(bt, k["romp"], k["onder"], k["bies"], k["streep"], k["rand"])
    r.dekvlak(bt, k["dek"])
    y = r.vrij - 0.02
    voor = Kap(0.06 * l, 0.36 * l, lambda x: b * 0.38 - b * 0.16 * np.clip((x - 0.06 * l) / (0.30 * l), 0, 1) ** 2, y, lambda x: 0.52 * np.clip((0.37 * l - x) / (0.12 * l), 0.05, 1), 0.14)
    voor.bouw(bt, k["opbouw"], np.linspace(0.06 * l, 0.36 * l, 8))
    _ramen(bt, voor, [(0.09 * l, 0.15 * l), (0.17 * l, 0.23 * l)], 0.35, 0.85, "alu")
    voor.lap(bt, 0.135 * l, 0.19 * l, 2.7, 3, "helder"), voor.lap(bt, 0.135 * l, 0.19 * l, -3, -2.7, "helder")
    h = 1.28 * e ** 0.35
    huis = Kap(-0.18 * l, 0.13 * l, b * 0.41, y, lambda x: h * np.clip((0.145 * l - x) / (0.085 * l), 0.42, 1), 0.12, 0.13)
    huis.bouw(bt, k["opbouw"], np.linspace(-0.18 * l, 0.13 * l, 9))
    _ramen(bt, huis, [(-0.165 * l, -0.075 * l), (-0.06 * l, 0.045 * l)], 0.50, 0.93)
    voorruit(bt, huis, 0.072 * l, 0.122 * l, 1 + int(g.random() < 0.4))
    tent(bt, -0.45 * l, -0.18 * l, b * 0.39, b * 0.405, y, h * 0.96, k["doek"], 2)
    bt.doos([-0.52 * l, 0.22, 0], [0.03 * l, 0.035, b * 0.36], k["hout"], onder=True)
    reling(bt, r, 0.56, 0.985, 0.55)
    stootwillen(bt, r, (0.16, 0.40, 0.62), k["wil"])
    bt.buis([[-0.10 * l, y + h, 0], [-0.12 * l, y + h + 0.9, 0]], [0.025, 0.014], "wit", 5)


def staalkruiser(bt, l, b, k, g):
    """Hollandse stalen kruiser: gekleurde romp, achterkajuit, hoger stuurhuis en houten randen."""
    e = l / 9.5
    r = Romp(l, b * 0.97, 0.98 * e ** 0.7, 0.86, 0.45 * e, 2.7, 0.09)
    r.bouw(bt, k["romp"], k["onder"], k["bies"], None, k["randhout"], 0.05)
    r.dekvlak(bt, k["dek"])
    y, hb = r.vrij - 0.03, 0.62 * e ** 0.4
    achter = Kap(-0.44 * l, -0.14 * l, lambda x: b * 0.34 + b * 0.03 * np.clip((x + 0.44 * l) / (0.2 * l), 0, 1), y, hb, 0.10)
    voor = Kap(0.10 * l, 0.36 * l, lambda x: b * 0.36 - b * 0.12 * np.clip((x - 0.10 * l) / (0.26 * l), 0, 1) ** 2, y, lambda x: hb * np.clip((0.375 * l - x) / (0.05 * l), 0.2, 1), 0.10)
    for q, ramen in ((achter, [(-0.41, -0.33), (-0.30, -0.22)]), (voor, [(0.14, 0.20), (0.23, 0.29)])):
        q.bouw(bt, k["opbouw"], np.linspace(q.x0, q.x1, 7), dak=k["dakje"])
        _ramen(bt, q, [(a * l, c * l) for a, c in ramen], 0.35, 0.85, "alu")
    h = 1.42 * e ** 0.3
    huis = Kap(-0.15 * l, 0.115 * l, b * 0.375, y, lambda x: h * np.clip((0.15 * l - x) / (0.05 * l), 0.62, 1), 0.07, 0.07)
    huis.bouw(bt, k["huis"], np.linspace(-0.15 * l, 0.115 * l, 8), dak="wit")
    _ramen(bt, huis, [(-0.135 * l, -0.065 * l), (-0.05 * l, 0.015 * l), (0.03 * l, 0.085 * l)], 0.55, 0.92)
    voorruit(bt, huis, 0.102 * l, 0.114 * l, 1)
    bt.doos([-0.025 * l, y + h + 0.05, 0], [0.145 * l, 0.03, b * 0.36], "wit", onder=True)
    m = A([-0.08 * l, y + h + 0.05, 0])      # klapmastje met lamp
    bt.buis([m, m + [-0.10, 1.1, 0]], [0.03, 0.018], k["hout"], 6), bt.buis([m + [-0.05, 0.75, -0.3], m + [-0.05, 0.75, 0.3]], 0.012, k["hout"], 4)
    reling(bt, r, 0.60, 0.985, 0.62), reling(bt, r, 0.03, 0.36, 0.55, 4, False)
    _patrijs(bt, r, (0.70, 0.76), r.vrij * 0.62)
    stootwillen(bt, r, (0.18, 0.42, 0.64), k["wil"], g.random() < 0.3)


def sportboot(bt, l, b, k, g):
    """Lage snelle boot met schuine ruit, open kuip en een beugel of zonnetent."""
    e = l / 6.5
    r = Romp(l, b, 0.72 * e ** 0.6, 0.90, 0.22 * e, 1.9, 0.17)
    r.bouw(bt, k["romp"], k["onder"], None, k["streep"], k["rand"])
    laag = max(0.16, r.vrij - 0.62)
    r.dekvlak(bt, k["dek"], (0.08, 0.52, laag, 0.16 * b ** 0.5), k["vloer"], "wit")
    y = r.vrij
    neus = Kap(0.02 * l, 0.36 * l, lambda x: b * 0.36 - b * 0.20 * np.clip((x - 0.02 * l) / (0.34 * l), 0, 1) ** 1.6, y - 0.02, lambda x: 0.34 * e ** 0.5 * np.clip((0.37 * l - x) / (0.30 * l), 0.03, 1) ** 0.7, 0.2, 0.2)
    neus.bouw(bt, k["opbouw"], np.linspace(0.02 * l, 0.36 * l, 8))
    neus.lap(bt, 0.12 * l, 0.17 * l, 2.6, 3, "helder"), neus.lap(bt, 0.12 * l, 0.17 * l, -3, -2.6, "helder")
    neus.lap(bt, 0.06 * l, 0.16 * l, 0.35, 0.8), neus.lap(bt, 0.06 * l, 0.16 * l, -0.8, -0.35)
    # de ruit loopt rond van gangboord tot gangboord
    u, v = np.linspace(-1, 1, 9)[:, None], np.linspace(0, 1, 2)[None]
    ruit = np.stack(np.broadcast_arrays(0.10 * l - 0.13 * l * np.abs(u) ** 2.2 - 0.22 * v, y + 0.26 * e ** 0.5 * (1 - 0.7 * np.abs(u) ** 2) + 0.42 * v * (1 - 0.35 * np.abs(u) ** 3), u * (b * 0.40 - 0.05 * v)), -1)
    for uit in (-3, 3):
        bt.net(ruit + [uit * 0.001, 0, 0], "helder", A([-uit * 0.5, y, 0]))
    bt.buis(ruit[:, 1], 0.014, "rvs", 4)
    zit = laag + 0.24
    for z in (-0.22 * b, 0.22 * b):
        bank(bt, [-0.12 * l, zit, z], [0.24, 0.22, 0.22], k["kussen"]), bt.doos([-0.12 * l - 0.24, zit + 0.42, z], [0.05, 0.24, 0.21], k["kussen"])
    bank(bt, [-0.36 * l, zit - 0.02, 0], [0.26, 0.20, b * 0.30], k["kussen"])
    stuur(bt, -0.01 * l, zit + 0.40, 0.22 * b)
    if g.random() < 0.45:      # beugel
        a = np.linspace(0, np.pi, 9)
        bt.buis(np.stack([-0.28 * l - 0.35 * np.sin(a), y + 1.05 * np.sin(a) ** 0.55, np.cos(a) * b * 0.42], 1), 0.05, "wit", 6)
    elif g.random() < 0.6:      # kuipzeil dicht
        tent(bt, -0.45 * l, 0.0, b * 0.42, b * 0.41, y, 0.62, k["doek"], 3, 0.9)
    if l < 7.4 or g.random() < 0.4:
        buitenboord(bt, r, g.choice(["rzwart", "wit", "rgrijs"]), min(1.35, e * 1.15))
    else:
        bt.doos([-0.53 * l, 0.20, 0], [0.035 * l, 0.03, b * 0.36], k["hout"], onder=True)
    reling(bt, r, 0.72, 0.985, 0.28, 4)
    stootwillen(bt, r, (0.25, 0.55), k["wil"])


def kotter(bt, l, b, k, g):
    """Stoere vlet met een stuurhuisje voorop, een open kuip met houten vloer en een dikke stootrand van touw."""
    e = l / 8.0
    r = Romp(l, b * 0.96, 0.84 * e ** 0.6, 0.80, 0.55 * e, 3.0, 0.07)
    r.bouw(bt, k["romp"], k["onder"], k["bies"], None, g.choice(["dtouw", "rzwart", k["randhout"]]), 0.08)
    r.dekvlak(bt, k["dek"], (0.05, 0.42, 0.24, 0.20), "teak", k["opbouw"])
    y, h = r.vrij, 1.24 * e ** 0.3
    roef = Kap(0.17 * l, 0.36 * l, lambda x: b * 0.33 - b * 0.10 * np.clip((x - 0.17 * l) / (0.19 * l), 0, 1) ** 2, y - 0.02, lambda x: 0.48 * np.clip((0.37 * l - x) / (0.03 * l), 0.3, 1), 0.08)
    roef.bouw(bt, k["opbouw"], np.linspace(0.17 * l, 0.36 * l, 6), dak=k["dakje"])
    _ramen(bt, roef, [(0.20 * l, 0.245 * l), (0.265 * l, 0.31 * l)], 0.35, 0.82, "goud")
    huis = Kap(-0.07 * l, 0.18 * l, b * 0.355, y - 0.02, lambda x: h * np.clip((0.21 * l - x) / (0.035 * l), 0.75, 1), 0.06, 0.05)
    huis.bouw(bt, k["huis"], np.linspace(-0.07 * l, 0.18 * l, 7), dak=k["dakje"])
    _ramen(bt, huis, [(-0.055 * l, 0.015 * l), (0.03 * l, 0.10 * l), (0.115 * l, 0.16 * l)], 0.55, 0.92, "rzwart")
    voorruit(bt, huis, 0.172 * l, 0.179 * l, 2)
    bt.vlak(A([[-0.071 * l, y, -0.05], [-0.071 * l, y, 0.62], [-0.071 * l, y + h * 0.86, 0.60], [-0.071 * l, y + h * 0.86, -0.05]]), "mahonie", A([1, 1, 0]))
    bt.doos([0.045 * l, y + h + 0.045, 0], [0.13 * l, 0.03, b * 0.35], k["dakje"], onder=True)
    bt.buis([[0.0, y + h, 0], [-0.03 * l, y + h + 1.3, 0]], [0.035, 0.02], k["hout"], 6)
    bt.buis([[0.03 * l, y + h, 0.25 * b], [0.02 * l, y + h + 0.55, 0.25 * b]], 0.06, "rzwart", 7, True)      # uitlaat
    bank(bt, [-0.37 * l, 0.42, 0], [0.24, 0.18, b * 0.30], k["kussen"], "mahonie")
    bt.doos([-0.20 * l, 0.50, 0], [0.45, 0.24, 0.32], "mahonie")
    reling(bt, r, 0.68, 0.985, 0.6, 4)
    stootwillen(bt, r, (0.18, 0.40, 0.62), k["wil"], True)


def schip(bt, l, b, k, g):
    """Een groot traditioneel schip: laag dek, lange luikenkap, roef en stuurhuis, en bij de zeilers een gestreken grootzeil."""
    b = min(b, 0.20 * l + 1.0)
    r = Romp(l, b, 1.05, 0.72, 0.85, 4.2, 0.03, 0.6)
    r.bouw(bt, k["romp"], k["onder"], None, k["streep"], k["rand"], 0.09)
    r.dekvlak(bt, "dekgrijs" if g.random() < 0.6 else "dekgroen")
    y = r.vrij - 0.02
    luik = Kap(-0.14 * l, 0.26 * l, b * 0.34, y, 0.85, 0.16, 0.10, 0.18)
    luik.bouw(bt, k["opbouw"], np.linspace(-0.14 * l, 0.26 * l, 9), dak=k["dakje"])
    v = np.linspace(-0.11, 0.23, 7) * l
    _ramen(bt, luik, [(a, a + 0.55) for a in v], 0.35, 0.80, "alu")
    roef = Kap(-0.43 * l, -0.28 * l, b * 0.31, y, 0.95, 0.12)
    roef.bouw(bt, k["opbouw"], dak=k["dakje"])
    _ramen(bt, roef, [(-0.415 * l, -0.37 * l), (-0.345 * l, -0.30 * l)], 0.40, 0.82, "alu")
    huis = Kap(-0.275 * l, -0.165 * l, b * 0.29, y, 2.0, 0.06, 0.04)
    huis.bouw(bt, k["huis"], dak="wit")
    w = np.linspace(-0.27, -0.17, 4) * l
    _ramen(bt, huis, [(a + 0.06, c - 0.06) for a, c in zip(w[:-1], w[1:])], 0.55, 0.92)
    for s in (-1, 0, 1):
        z = A([-0.075, 0.075, 0.075, -0.075]) * b + s * 0.17 * b
        bt.vlak(np.stack([np.full(4, huis.x1 + 0.012), y + A([1.12, 1.12, 1.82, 1.82]), z], 1), "glas", A([huis.x0, y, 0]))
    if g.random() < 0.6:
        x, top = 0.29 * l, min(0.85 * l, 17.0)
        bt.buis([[x, y, 0], [x - 0.1, top * 0.6, 0], [x - 0.2, top, 0]], [0.15, 0.13, 0.07], "vuren", 9, True)
        g0, g1 = A([x - 0.2, y + 1.7, 0]), A([-0.15 * l, y + 2.2, 0])
        bt.buis([g0, g1], 0.09, "vuren", 7, True)
        u = np.linspace(0.02, 0.96, 9)[:, None]
        bt.buis(g0 * (1 - u) + g1 * u + [0, 0.26, 0], 0.20 + 0.03 * np.sin(np.arange(9) * 2.1), k["zeil"], 8, True)
        for s in (-1, 1):
            for d in (-0.5, 0.2):
                bt.touwtje(r.rand(r.t(x + d), s, 0.05), [x - 0.15, top * 0.9, 0], 0.014)
            zw = r.rand(0.52, s, -0.14) + [0, -0.05, 0]      # zwaard, opgehaald langs de zijkant
            vorm = A([(0.15, 0.0), (-0.20, 0.0), (-1.75, -0.45), (-2.05, -0.75), (-1.80, -0.98), (-1.10, -0.95), (0.0, -0.35)])
            for uit in (-1, 1):
                bt.vlak([zw + [a, c, uit * 0.02] for a, c in vorm], "vuren", zw - [0, 0, uit])
        bt.touwtje([r.x(0.99), float(r.dek(0.99)), 0], [x - 0.15, top * 0.93, 0], 0.014)
    bt.doos([0.40 * l, float(r.dek(0.9)) + 0.18, 0], [0.45, 0.2, 0.35], "rzwart")      # ankerlier
    reling(bt, r, 0.03, 0.30, 0.8, 5, False)
    stootwillen(bt, r, (0.15, 0.32, 0.5, 0.68), k["wil"], True)
