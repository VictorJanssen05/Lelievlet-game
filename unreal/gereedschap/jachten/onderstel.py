"""Wat je alleen op de wal ziet: kiel, roer en schroef onder een boot, en waar hij op staat. y = 0 is ook hier de waterlijn van de boot."""
import numpy as np

from vormen import A


def plaat(bt, omtrek, dik, kleur):
    """Vin met een ronde voorkant en een scherpe achterkant. omtrek: rijen van boven naar beneden, elk (x achter, x voor, y)."""
    u = A([0.0, 0.25, 0.6, 0.85, 0.96, 1.0])
    d = A([0.12, 0.62, 1.0, 0.80, 0.42, 0.0]) * dik * 0.5
    o = A(omtrek, float)
    for s in (-1, 1):
        p = np.stack([np.stack([a + (v - a) * u, np.full(6, y), s * d], 1) for a, v, y in o])
        bt.net(p, kleur, p * [1, 1, 0], None, np.stack([p[..., 0], p[..., 1]], -1).reshape(-1, 2))
    a, v, y = o[-1]
    x = a + (v - a) * u
    bt.net(np.stack([np.stack([x, np.full(6, y), -d], 1), np.stack([x, np.full(6, y), d], 1)]), kleur, A([0, 9, 0]))
    bt.vlak([[o[0][0], o[0][2], -d[0]], [o[0][0], o[0][2], d[0]], [a, y, d[0]], [a, y, -d[0]]], kleur, A([v, y, 0]))


def schroef(bt, x, y, maat):
    bt.buis([[x + 0.30, y + 0.03, 0], [x, y, 0], [x - 0.05, y, 0]], [0.025, 0.032, 0.012], "rvs", 6, True)
    for i in range(3):
        h = np.linspace(-0.42, 0.42, 5) + i * 2 * np.pi / 3
        for kant in (-1, 1):      # een blad staat schuin en is van twee kanten te zien
            rand = np.stack([x + 0.05 * np.linspace(-1, 1, 5) + kant * 0.003, y + maat * np.cos(h) * [0.8, 1, 1.05, 1, 0.8], maat * np.sin(h) * [0.8, 1, 1.05, 1, 0.8]], 1)
            bt.vlak([[x + kant * 0.003, y, 0], *rand], "goud", A([x - kant, y, 0]))


def lange_kiel(bt, r, k):
    """Kielbalk van een motorboot, met schroef en roer erachter. Geeft hoe diep hij steekt."""
    diep = r.kiel + 0.055 * r.l ** 0.8
    plaat(bt, [(r.x(0.13), r.x(0.80), -r.kiel * 0.55), (r.x(0.11), r.x(0.70), -r.kiel), (r.x(0.10), r.x(0.62), -diep)], 0.11, k["onder"])
    schroef(bt, r.x(0.075), -r.kiel - 0.02, 0.155)
    plaat(bt, [(r.x(0.0), r.x(0.045), -0.10), (r.x(-0.005), r.x(0.045), -diep + 0.04)], 0.045, k["onder"])
    return diep, float(r.x(0.12)), float(r.x(0.60))


def vinkiel(bt, r, k, diep):
    """Vinkiel van een zeilboot, met een bol eronder, en een roer aan de spiegel."""
    m = r.x(0.52)
    plaat(bt, [(m - 0.11 * r.l, m + 0.10 * r.l, -r.kiel * 0.75), (m - 0.105 * r.l, m + 0.065 * r.l, -diep)], 0.10, k["onder"])
    x = np.linspace(-1, 1, 8)
    bt.buis(np.stack([m - 0.02 * r.l + x * 0.11 * r.l, np.full(8, -diep), np.zeros(8)], 1), 0.085 * np.maximum(1 - x * x, 0.01) ** 0.5, k["onder"], 8)
    plaat(bt, [(r.x(0.02), r.x(0.075), -r.kiel * 0.45), (r.x(0.015), r.x(0.06), -diep * 0.86)], 0.05, k["onder"])
    return diep + 0.08, m - 0.10 * r.l, m + 0.06 * r.l


def blokken(bt, grond, onder, x0, x1, n=3):
    """Stapels kielbalken onder de kiel."""
    for x in np.linspace(x0, x1, n):
        y, om = grond, False
        while y < onder - 0.01:
            h = min(0.15, onder - y)
            bt.doos([x, y + h / 2, 0], [0.32, h / 2, 0.075] if om else [0.09, h / 2, 0.42], "grijsteak", onder=False)
            y, om = y + h, not om


def stempels(bt, r, grond, plekken, kleur):
    """Stalen stempels met drie poten en een houten klos tegen de huid."""
    for t in plekken:
        for s in (-1, 1):
            p = r.punten(A([t]), A([-r.kiel * 0.42]))[0] * [1, 1, s]
            top, voet = p + [0, -0.05, s * 0.02], A([p[0], grond + 0.36, p[2] + s * 0.26])
            bt.buis([voet, top], 0.024, kleur, 6), bt.buis([voet - [0, 0.12, -s * 0.03], voet * 0.45 + top * 0.55], 0.034, kleur, 6, True)
            for h in (0.5, 0.5 + 2 * np.pi / 3, 0.5 + 4 * np.pi / 3):
                bt.buis([voet - [0, 0.02, 0], [voet[0] + 0.34 * np.cos(h), grond + 0.02, voet[2] + 0.34 * np.sin(h)]], 0.018, kleur, 5)
            bt.doos(p + [0, -0.045, s * 0.015], [0.15, 0.03, 0.075], "vuren", onder=True)


def schragen(bt, r, grond, plekken):
    """Twee houten schragen, voor een lichte boot."""
    for t in plekken:
        x, y = float(r.x(t)), float(r.punten(A([t]), A([-r.kiel * 9]))[0][1])
        w = float(r.half(t)) * 0.8
        bt.doos([x, y - 0.045, 0], [0.05, 0.045, w], "vuren", onder=True)
        for s in (-1, 1):
            for q in (-1, 1):
                bt.buis([[x + q * 0.03, y - 0.06, s * w * 0.82], [x + q * 0.24, grond, s * w * 0.95]], 0.032, "vuren", 4)
            bt.buis([[x - 0.17, (y + grond) / 2 - 0.05, s * w * 0.88], [x + 0.17, (y + grond) / 2 - 0.05, s * w * 0.88]], 0.022, "vuren", 4)


def wiel(bt, x, y, z, r, breed=0.075):
    h = np.linspace(0, 2 * np.pi, 13)
    a = np.stack([x + r * np.cos(h), y + r * np.sin(h)], 1)
    b = np.stack([x + r * 0.82 * np.cos(h), y + r * 0.82 * np.sin(h)], 1)
    q = lambda v, w: np.column_stack([v, np.full(13, z + w)])
    hart = A([x, y, z])
    bt.net(np.stack([q(a, -breed * 0.7), q(a, breed * 0.7)]), "rzwart", hart)
    for s in (-1, 1):
        opzij = hart - [0, 0, s]
        bt.net(np.stack([q(a, s * breed * 0.7), q(b, s * breed)]), "rzwart", opzij)
        bt.vlak(np.column_stack([x + r * 0.62 * np.cos(h[:-1]), y + r * 0.62 * np.sin(h[:-1]), np.full(12, z + s * breed * 0.6)]), "alu", hart)
        bt.net(np.stack([q(b, s * breed), np.column_stack([x + r * 0.62 * np.cos(h), y + r * 0.62 * np.sin(h), np.full(13, z + s * breed * 0.6)])]), "rzwart", opzij)


def trailer(bt, r, grond, onder):
    """Boottrailer: verzinkt raam met een as, wielen met spatborden, kimrollen en een lier voor de boeg."""
    y, w = grond + 0.42, r.b * 0.36
    voor, as_ = r.x(1.0) + 0.75, float(r.x(0.36))
    for s in (-1, 1):
        bt.buis([[r.x(0.04), y, s * w], [r.x(0.62), y, s * w], [voor - 0.35, y, 0.03 * s]], 0.036, "alu", 4)
        wiel(bt, as_, grond + 0.29, s * (r.b * 0.5 + 0.03), 0.29)
        h = np.linspace(0.15, np.pi - 0.15, 8)
        boog = np.stack([as_ + 0.37 * np.cos(h), grond + 0.29 + 0.37 * np.sin(h), np.zeros(8)], 1)
        spat = np.stack([boog + [0, 0, s * (r.b * 0.5 - 0.08)], boog + [0, 0, s * (r.b * 0.5 + 0.14)]])
        bt.net(spat, "rzwart", A([as_, grond, s * r.b * 0.5]))
        for t in (0.16, 0.55):
            p = r.punten(A([t]), A([-r.kiel * 0.6]))[0] * [1, 1, s]
            bt.buis([[p[0], y, s * w], p - [0, 0.05, 0]], 0.02, "alu", 5), bt.doos(p - [0, 0.03, 0], [0.22, 0.025, 0.05], "rzwart", onder=True)
        bt.doos([r.x(0.04) - 0.03, y, s * w], [0.02, 0.05, 0.09], "rood", onder=True)
    for t in (0.10, 0.36, 0.60):
        x = float(r.x(t))
        bt.buis([[x, y, -w], [x, y, w]], 0.03, "alu", 4), bt.doos([x, (y + onder) / 2, 0], [0.05, max((onder - y) / 2, 0.02), 0.10], "rzwart", onder=True)
    bt.buis([[as_, grond + 0.29, -r.b * 0.5], [as_, grond + 0.29, r.b * 0.5]], 0.03, "rzwart", 5)
    bt.buis([[voor - 0.45, y, 0], [voor + 0.25, y, 0]], 0.04, "alu", 4, True), bt.buis([[voor + 0.02, grond, 0.09], [voor + 0.02, y + 0.28, 0.09]], 0.024, "alu", 6)
    wiel(bt, voor + 0.02, grond + 0.10, 0.09, 0.10, 0.03)
    neus = A([r.x(1.0) + 0.06, r.vrij * 0.72, 0])
    bt.buis([[voor - 0.35, y, 0], neus], 0.026, "alu", 5), bt.doos(neus, [0.03, 0.07, 0.07], "rzwart", onder=True)


def strandwagen(bt, r, grond, onder):
    """Karretje van aluminium buis waarop een zwaardboot het water in rijdt."""
    y, x, w = grond + 0.20, float(r.x(0.40)), r.b * 0.40
    for s in (-1, 1):
        bt.buis([[x, y, s * w], [x + 0.5, y, s * w * 0.8], [r.x(1.0) - 0.15, onder + 0.12, 0.02 * s]], 0.02, "alu", 5)
        wiel(bt, x, grond + 0.19, s * (w + 0.09), 0.19, 0.055)
        p = r.punten(A([0.40]), A([-r.kiel * 0.5]))[0] * [1, 1, s]
        bt.buis([[x, y, s * w * 0.9], p - [0, 0.02, 0]], 0.03, "rzwart", 5)
    bt.buis([[x, y, -w - 0.05], [x, y, w + 0.05]], 0.022, "alu", 5)
    bt.buis([[r.x(1.0) - 0.15, onder + 0.12, 0], [r.x(1.0) + 0.35, onder + 0.30, 0]], 0.02, "alu", 5)
