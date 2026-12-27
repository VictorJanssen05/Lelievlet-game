"""Wat er op een boot staat: reling, stootwillen, tuig, buiskap, kuiptent, motor en stoelen."""
import numpy as np

from vormen import A, Kap


def reling(bt, r, t0, t1, h=0.55, n=5, dicht=True, draad=False):
    """Preekstoel of zeereling: buis bovenlangs met stutten; dicht loopt om de boeg heen."""
    t = np.linspace(t0, t1, n)
    for s in (-1, 1):
        v = r.rand(t, s, 0.06)
        for p in v:
            bt.buis([p, p + [0, h, 0]], 0.012, "rvs", 4)
        for f in ((1.0, 0.5) if draad else (1.0,)):
            bt.buis(v + [0, h * f, 0], 0.005 if draad else 0.014, "rvs", 3 if draad else 5)
    if dicht:
        k = r.rand(t1, 1, 0.06)
        bt.buis([k * [1, 1, -1] + [0, h, 0], k * [1, 1, 0] + [0.06, h, 0], k + [0, h, 0]], 0.014, "rvs", 5)


def stootwillen(bt, r, lijst, kleur, bol=False):
    """Zonder kleur geen stootwillen: dan staat de boot op de wal."""
    if not kleur:
        return
    for t in lijst:
        for s in (-1, 1):
            v = r.rand(t, s, -0.12)
            hoog = min(0.42, r.vrij * 0.75)
            maat = (0.17, 0.19) if bol else (0.095, hoog * 0.5)
            bt.bol(v - [0, 0.16 + maat[1], 0], maat, kleur)
            bt.touwtje(v - [0, 0.17, 0], r.rand(t, s, 0.05) + [0, 0.02, 0], 0.006, "dtouw")


def tuig(bt, r, x, voet, hoog, giek, giek_y, huik, hout=False, fok=None):
    """Mast, giek met opgedoekt zeil onder een huik, zaling, verstaging en desnoods een rolfok in de kleur van de beschermstrook."""
    stok, dun = ("vuren" if hout else "alu"), 0.0075
    top = A([x - 0.05, hoog, 0])
    m = np.linspace(0, 1, 4)[:, None]
    bt.buis(A([x, voet, 0]) * (1 - m) + top * m, [0.060, 0.058, 0.050, 0.036], stok, 8, True)
    g0, g1 = A([x - 0.07, giek_y, 0]), A([x - giek, giek_y + 0.07, 0])
    bt.buis([g0, g1], 0.045, stok, 7, True)
    if huik:
        u = np.linspace(0.01, 0.97, 7)
        q = np.linspace(0, np.pi, 6)
        hoogte = 0.12 + 0.26 * (1 - u) ** 1.4 + 0.012 * np.sin(u * 40)
        as_ = g0 * (1 - u[:, None]) + g1 * u[:, None]
        p = np.stack([np.repeat(as_[:, :1], 6, 1), as_[:, 1:2] - 0.06 + np.sin(q)[None] ** 0.8 * (hoogte + 0.06)[:, None], np.cos(q)[None] * (0.06 + 0.05 * (1 - u))[:, None]], -1)
        bt.net(p, huik, as_[:, None] - [0, 0.1, 0])
        for k in (0, -1):
            bt.vlak(p[k], huik, as_[k] + [-0.5 if k == 0 else 0.5, 0, 0])
    zy, zb = voet + (hoog - voet) * 0.52, r.b * 0.30
    bt.buis([[x - 0.03, zy, -zb], [x + 0.02, zy, 0], [x - 0.03, zy, zb]], 0.016, stok, 4)
    boeg, hek = A([r.x(0.985), float(r.dek(0.985)), 0]), A([r.x(0.0) + 0.05, float(r.dek(0.0)), 0])
    for s in (-1, 1):
        zal = A([x - 0.03, zy, s * zb])
        voetje = r.rand(r.t(x - 0.15), s, 0.07)
        bt.touwtje(voetje, zal, dun), bt.touwtje(zal, top, dun)
        bt.touwtje(voetje + [0.25, 0, -s * 0.03], [x, zy, 0], dun)
    voor = top - [0, (hoog - voet) * 0.06, 0]
    bt.touwtje(boeg, voor, dun), bt.touwtje(hek, top, dun)
    bt.touwtje(g1, top, 0.005)
    if fok:
        a = A([0.05, 0.12, 0.45, 0.88, 0.94])[:, None]
        bt.buis(boeg * (1 - a) + voor * a, [0.018, 0.062, 0.055, 0.026, 0.012], fok, 6)
        bt.buis([boeg + (voor - boeg) * 0.02, boeg + (voor - boeg) * 0.035], 0.075, "rzwart", 8, True)


def buiskap(bt, x, l, b, voet, h, kleur, ruit=True):
    """Buiskap: open naar achteren, voorkant schuin met ruiten van helder folie."""
    k = Kap(x - l, x, b, voet, lambda v: h * np.clip((x - np.asarray(v)) / (l * 0.62), 0.02, 1) ** 0.75, 0.22, 0.10, 0.10)
    k.bouw(bt, kleur, np.linspace(x - l, x, 6), achter=False)
    p = k.punt(A([x - l, x - l * 0.7, x - l * 0.4, x - l * 0.12])[:, None], A([0.0001, 1, 1.5, 2, 2.5, 3])[None])
    for s in (-1, 1):      # de binnenkant, want je kijkt erin
        bt.net(p * [1, 0.985, s * 0.985], kleur, p * [1, 1, s] + [0, 0.5, 0])
    if ruit:
        k.lap(bt, x - l * 0.52, x - l * 0.10, 2.15, 2.95, "helder"), k.lap(bt, x - l * 0.52, x - l * 0.10, -2.95, -2.15, "helder")


def tent(bt, x0, x1, b0, b1, voet, h, kleur, ruiten=2, zak=0.5):
    """Kuiptent: achterkant schuin, met ruiten van folie opzij en achter."""
    l = x1 - x0
    k = Kap(x0, x1, lambda x: b0 + (b1 - b0) * (np.asarray(x) - x0) / l, voet, lambda x: h * np.clip(0.25 + (np.asarray(x) - x0) / zak * 0.75, 0.25, 1) + 0.015 * np.sin((np.asarray(x) - x0) * 7), 0.16, 0.10, 0.05)
    k.bouw(bt, kleur, np.linspace(x0, x1, 8))
    v = np.linspace(x0 + zak * 1.1, x1 - 0.1, ruiten + 1)
    for a, b in zip(v[:-1], v[1:]):
        for s in (-1, 1):
            k.lap(bt, a + 0.04, b - 0.04, s * 0.42, s * 0.92, "helder")


def buitenboord(bt, r, kleur="rzwart", maat=1.0):
    x, y = float(r.x(0)) - 0.16, float(r.dek(0))
    k = Kap(x - 0.20 * maat, x + 0.16 * maat, 0.14 * maat, y + 0.02, 0.42 * maat, 0.07, 0.12, 0.1)
    k.bouw(bt, kleur)
    bt.doos([x - 0.01, y - 0.30, 0], [0.06, 0.34, 0.05], "rgrijs")


def bank(bt, c, h, kussen, romp="wit"):
    bt.doos(c, h, romp), bt.doos([c[0], c[1] + h[1] + 0.04, c[2]], [h[0] * 0.97, 0.04, h[2] * 0.97], kussen)


def stuur(bt, x, y, z, r=0.17):
    h = np.linspace(0, 2 * np.pi, 9)
    bt.buis(np.stack([x + 0.10 * np.sin(h) * r / 0.17, y + r * np.sin(h), z + r * np.cos(h)], 1), 0.013, "rzwart", 4)


def voorruit(bt, k, xa, xb, stijlen=1):
    """Ruiten in de schuine voorkant van een Kap, met stijlen ertussen. Een ruit die over het midden loopt, bestaat uit twee helften."""
    v = np.linspace(-1, 1, stijlen + 2)
    for a, b in zip(v[:-1], v[1:]):
        a, b = a + 0.045, b - 0.045
        for s in (-1, 1):
            lo, hi = max(a * s if s > 0 else -b, 0.0), (b if s > 0 else -a)
            if hi > lo:
                q0, q1 = sorted((s * (3 - 0.92 * hi), s * (3 - 0.92 * lo)))
                k.lap(bt, xa, xb, q0, q1, "glas")
