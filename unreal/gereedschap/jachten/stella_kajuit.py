"""Maakt de kajuitboot van Stella Maris opnieuw: die van Godot had een lege kuip, een zeil als een blok en een zwevende helmstok.

    python3 unreal/gereedschap/jachten/stella_kajuit.py
Draai dit na maak_jachten.py. Nog een keer draaien kan geen kwaad: hij haalt zijn eigen boot eerst weg. Plek, lengte en breedte blijven gelijk.
De blauwe band met de naam komt uit Bron/stella_schepen.png (gereedschap/stella_schepen.py), de rest uit het palet van de havenboten.
"""
import os
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HIER, os.path.join(HIER, "..", "grond"), os.path.join(HIER, "..")]
import kleuren
from glb import delen, schrijf
from maak_jachten import BRON, STELLA, VAK
from stella_schepen import BAND, KAJUIT, effen, strook
from uitrusting import reling, stootwillen, tuig
from vormen import A, Boot, Romp, normalen
from zeilboten import _kajuit

LANG, BREED = 7.15, 2.48
MIDDEN = 0.17                        # m: zo ver ligt het midden van de romp voor de plek uit haven_schepen
KUIP = (0.06, 0.37, 0.27, 0.40)      # van en tot langs de boot (0..1), hoogte van de vloer en breedte van het gangboord, m
BANK = 0.40                          # m, hoogte van de zitting boven de vloer


def kuip(bt, r, laag):
    """Banken met latten, een overloop met de grootschoot, lieren, helmstok en roer."""
    t = np.linspace(KUIP[0] + 0.002, KUIP[1] - 0.002, 7)
    for s in (-1, 1):
        zit = lambda in_, y: np.stack([r.rand(t, s, 0.0)[:, 0], np.full(7, y), s * (r.half(t) - in_)], 1)
        y = laag + BANK
        bt.net(np.stack([zit(KUIP[3] + 0.02, y - 0.012), zit(0.78, y - 0.012)]), "sbinnen", A([0, -9, 0]))
        for a in np.arange(KUIP[3] + 0.035, 0.76, 0.062):      # losse latten, met een kier ertussen
            b0, b1 = zit(a, y + 0.012), zit(a + 0.050, y + 0.012)
            bt.net(np.stack([b0, b1]), "teak", A([0, -9, 0]))
            bt.net(np.stack([b1, b1 - A([0, 0.024, 0])]), "teak", b1 * [1, 1, 3])
        voet = zit(0.78, laag)
        bt.net(np.stack([zit(0.78, y - 0.012), voet]), "sbinnen", voet * [1, 1, 3])
        w = r.rand(r.t(-0.13 * LANG), s, 0.22)
        bt.buis([w + [0, 0.02, 0], w + [0, 0.07, 0], w + [0, 0.17, 0]], [0.070, 0.052, 0.058], "rvs", 10, True)
        for q in (0.04, 0.93):      # kikkers
            m = r.rand(q, s, 0.16) + [0, 0.05, 0]
            bt.buis([m - [0.09, 0, 0], m + [0.09, 0, 0]], 0.011, "rvs", 5, True)
            bt.buis([m - [0, 0.05, 0], m], 0.016, "rvs", 5)
    hek, y = float(r.x(0.0)), float(r.dek(0.0))
    bt.doos([hek - 0.055, 0.20, 0], [0.050, 0.66, 0.018], "mahonie")      # het roer, met de helmstok erdoor
    bt.buis([[hek - 0.10, y + 0.13, 0], [hek + 0.30, y + 0.17, 0], [hek + 0.85, y + 0.25, 0], [hek + 1.25, y + 0.27, 0]], [0.026, 0.026, 0.020, 0.018], "vuren", 8, True)
    for h in (0.08, 0.42):
        bt.doos([hek - 0.02, h, 0], [0.03, 0.022, 0.026], "rvs", onder=True)
    x = r.x(KUIP[0]) + 0.02      # de overloop ligt op de achterkant van de kuip
    z = float(r.half(KUIP[0])) - 0.30
    y = float(r.dek(KUIP[0])) + 0.075
    bt.doos([x - 0.05, y, 0], [0.018, 0.014, z], "alu")
    return A([x - 0.05, y + 0.05, 0.26])      # het karretje staat opzij, vrij van de helmstok


def schoot(bt, onder, boven):
    """Vier parten tussen twee blokken, en het losse eind over de kuipvloer."""
    for m, o in ((onder, 1), (boven, -1)):
        bt.doos(m, [0.035, 0.030, 0.018], "rzwart", onder=True)
    for dx, dz in ((-0.02, -0.012), (0.02, -0.012), (-0.02, 0.012), (0.02, 0.012)):
        bt.touwtje(onder + [dx, 0.02, dz], boven + [dx, -0.02, dz], 0.0055, "dtouw")


def band(r):
    """De blauwe band met de naam, een paar millimeter voor de huid, en langs de spiegel. Geeft punten, normalen, uv, driehoeken en de plek."""
    t = np.linspace(0, 1, 41)
    top = r.dek(t) - 0.06
    rand = (r.x(t) + MIDDEN, top)
    bt = Boot()
    hoog = np.stack([top - BAND, top - BAND * 0.5, top + 0.05])
    p = r.punten(t[None], hoog)
    n = normalen(p)
    for s in (-1, 1):
        q, m = p * A([1, 1, s]), n * A([1, 1, s])
        if (m[..., 2] * s).sum() < 0:
            m = -m
        bt.net(q + m * 0.004, "sgrijs", q * A([1, 1, 0]), m)
    a, b = p[0, 0], p[-1, 0]
    achter = A([-0.006, 0, 0])
    bt.vlak([a * [1, 1, -1] + achter, a + achter, b + achter, b * [1, 1, -1] + achter], "sgrijs", A([1, a[1], 0]))
    v, m, _, _, f = bt.klaar()
    f = np.asarray(f)
    i = f.ravel()
    uv = strook(v[i] + [MIDDEN, 0, 0], 1, rand)
    uv[-6:] = effen(6, "BLAUW")
    return v[i], m[i], uv, np.arange(len(i)).reshape(-1, 3), np.zeros((len(i), 2))


def boot():
    bt = Boot()
    e = LANG / 8.0
    r = Romp(LANG, BREED, 0.80 * e ** 0.6, 0.78, 0.20 * e, 2.1, 0.09)
    r.bouw(bt, "sgrijs", "onderzwart", None, None, "srood", 0.035)
    r.dekvlak(bt, "dekgrijs", KUIP, "teak", "sbinnen")
    k = dict(opbouw="sbinnen", hout="mahonie", luik="mahonie")
    y, h = r.vrij, 0.40 * e ** 0.5
    q = _kajuit(bt, LANG, BREED, k, y - 0.01, h, -0.13, 0.27, [(-0.09, -0.01), (0.03, 0.11)], "alu")
    for s in (-1, 1):      # handrail op het dak
        x = np.linspace(-0.09 * LANG, 0.13 * LANG, 9)
        lijn = q.punt(x, 2.25 * s)
        bt.buis(lijn + [0, 0.055, 0], 0.014, "mahonie", 6, True)
        for m in lijn[::2]:
            bt.buis([m, m + [0, 0.055, 0]], 0.014, "mahonie", 5)
    bt.doos([0.33 * LANG, float(r.dek(0.83)) + 0.05, 0], [0.24, 0.03, 0.24], "helder")
    giek, giek_y = 0.53 * LANG, y + h + 0.72
    tuig(bt, r, 0.09 * LANG, y + h, LANG * 1.24 + 0.7, giek, giek_y, "dmarine", False, "dmarine")
    onder = kuip(bt, r, KUIP[2])
    schoot(bt, onder, A([0.09 * LANG - giek + 0.10, giek_y + 0.07 - 0.085, 0]))
    reling(bt, r, 0.84, 0.985, 0.55, 3), reling(bt, r, 0.06, 0.84, 0.55, 5, False, True), reling(bt, r, 0.01, 0.06, 0.55, 2, False)
    stootwillen(bt, r, (0.30, 0.55), "marine")
    p, n, uv, waar, f = bt.klaar()
    return (p, n, uv, f, waar), band(r)


def main():
    pad = os.path.join(BRON, "jachtboten.glb")
    oud = delen(pad)
    fase = next(d for d in oud if d[0] == STELLA)[6][0, 1]
    _, p, n, uv, f, u1, u2, waar = next(d for d in oud if d[0] == VAK)
    houd = ~((np.abs(u2[:, 1] - fase) < 1e-6) & (np.hypot(p[:, 0] - KAJUIT[0], p[:, 2] - KAJUIT[1]) < 6.0))
    om = np.cumsum(houd) - 1
    rest = [p[houd], n[houd], uv[houd], om[f[houd[f].all(1)]], u1[houd], u2[houd], waar[houd]]
    c, s = np.cos(np.radians(KAJUIT[2])), np.sin(np.radians(KAJUIT[2]))
    draai = A([[c, 0, -s], [0, 1, 0], [s, 0, c]])

    def neer(p, n, uv, f, waar):
        weg = np.stack([np.zeros(len(p)), p[:, 2], -p[:, 1]], 1) @ draai      # net als zet_neer in maak_jachten.py
        return [(p + [MIDDEN, 0, 0]) @ draai + [KAJUIT[0], 0, KAJUIT[1]], n @ draai, uv, f, weg[:, :2], np.stack([weg[:, 2], np.full(len(p), fase)], 1), waar]
    nieuw, naam = (neer(*d) for d in boot())
    nieuw[3] = nieuw[3] + len(rest[0])
    maat = schrijf(pad, "jachtboten", [(VAK, *(np.concatenate(d) for d in zip(rest, nieuw))), (STELLA, *naam)])
    print("kajuitboot: weg", (~houd).sum(), "punten, erbij", len(nieuw[0]), "punten en", len(nieuw[3]) + len(naam[3]), "driehoeken, MB %.1f" % (maat / 1e6))


if __name__ == "__main__":
    kleuren.plaatje(BRON)
    main()
