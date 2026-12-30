"""Wat de natuurkunde van Aphrodite uit haar model nodig heeft: de romp onder water per spant, het roer, de schroef en wat er wind vangt.
Gebruikt door maak_aphrodite.py; gelezen door zeilkern/boten/zeeschouw.cpp ("aphrodite" in motorboten.json). Alles in de assen van het spel,
met hoogte 0 op het water waar ze echt op ligt, en x = 0 in haar zwaartepunt."""
import numpy as np

OM = 0.25              # m tussen twee spanten
ZWAARTEPUNT = 0.10     # m boven het water. Aanname: stalen romp met ballast in het vlak, houten mast van 8 m en opgedoekte zeilen
CEL = 0.02             # m


def snede(d, c, as_=0):
    """De lijnstukken waar deze driehoeken een vlak snijden, in de andere twee assen."""
    q = d[(d[:, :, as_].min(1) <= c) & (d[:, :, as_].max(1) > c)]
    uit = []
    for t in q:
        p = [a + (b - a) * (c - a[as_]) / (b[as_] - a[as_]) for a, b in zip(t, np.roll(t, -1, 0)) if (a[as_] <= c) != (b[as_] <= c)]
        if len(p) == 2:
            uit.append([np.delete(p[0], as_), np.delete(p[1], as_)])
    return np.array(uit).reshape(-1, 2, 2)


def breedtes(s, hoogtes):
    """Per hoogte de afstand tussen de buitenste twee kanten van een snede (hoogte, opzij)."""
    uit = np.zeros(len(hoogtes))
    for i, y in enumerate(hoogtes):
        k = s[(s[:, :, 0].min(1) <= y) & (s[:, :, 0].max(1) > y)]
        if len(k) > 1:
            z = k[:, 0, 1] + (k[:, 1, 1] - k[:, 0, 1]) * (y - k[:, 0, 0]) / (k[:, 1, 0] - k[:, 0, 0])
            uit[i] = np.ptp(z)
    return uit


def spanten(romp, scheg, kont):
    """[x, oppervlak, breedte op het water, diepte, hoogte van het drukpunt]. Achter kont is de scheg alleen nog een open beugel onder het roer."""
    y = np.arange(-1.0, 0.0, 0.01) + 0.005
    uit = []
    for x in np.arange(-4.5, 4.5, OM) + OM / 2:
        fijn = [np.stack([breedtes(snede(d, x + q), y) for q in (-0.08, 0.0, 0.08)]).mean(0) for d in (romp, scheg)]
        b = np.maximum(*fijn) if x > kont else fijn[0]
        if b.sum() * 0.01 > 0.002:
            uit.append([x, b.sum() * 0.01, b[-1], -y[np.flatnonzero(b)[0]] + 0.005, (b * y).sum() / b.sum()])
    return np.array(uit)


def natte_romp(d):
    d = d[d[:, :, 1].max(1) < 0.02]
    return float(np.linalg.norm(np.cross(d[:, 1] - d[:, 0], d[:, 2] - d[:, 0]), axis=1).sum() * 0.5)


def schaduw(d, as_):
    """Het silhouet boven water van opzij (as_ = 2) of van voren (0), in vakjes: [ander, hoogte]."""
    p = np.delete(d, as_, axis=2)
    if as_ == 0:
        p = p[:, :, ::-1]
    lo, n = np.array([-7.0, 0.0]), (int(14 / CEL), int(12 / CEL))
    uit = np.zeros(n, bool)
    for q in p[p[:, :, 1].max(1) > 0.0]:
        m = int(np.ceil(np.linalg.norm(q - np.roll(q, 1, 0), axis=1).max() / (CEL * 0.6))) + 1
        u, v = np.meshgrid(np.arange(m + 1), np.arange(m + 1))
        u, v = (w[u + v <= m] / m for w in (u, v))
        i = ((q[0] * (1 - u - v)[:, None] + q[1] * u[:, None] + q[2] * v[:, None] - lo) / CEL).astype(int)
        i = i[(i >= 0).all(1) & (i < n).all(1)]
        uit[i[:, 0], i[:, 1]] = True
    x, y = np.meshgrid(lo[0] + (np.arange(n[0]) + 0.5) * CEL, (np.arange(n[1]) + 0.5) * CEL, indexing="ij")
    return uit, x, y


def wind(delen, lijnen):
    """Oppervlak van opzij en van voren, en het midden van opzij. lijnen: (a, b, straal), te dun voor de vakjes."""
    zij, x, y = schaduw(delen, 2)
    voor, _, _ = schaduw(delen, 0)
    a, mx, my, v = zij.sum() * CEL ** 2, x[zij].sum() * CEL ** 2, y[zij].sum() * CEL ** 2, voor.sum() * CEL ** 2
    for p, q, r in lijnen:
        o = 2.0 * r * np.hypot(*(q - p)[[0, 1]])
        a, mx, my, v = a + o, mx + o * (p + q)[0] / 2, my + o * (p + q)[1] / 2, v + 2.0 * r * np.hypot(*(q - p)[[2, 1]])
    return {"zij": a, "voor": v, "x": mx / a, "y": my / a}


def roer(blad, schroef_y, schroef_d):
    """Oppervlak, midden en hoogte onder water, en welk deel in de straal van de schroef staat."""
    y = np.arange(-1.6, 0.0, 0.01) + 0.005
    s = [snede(blad, h, 1) for h in y]
    koorde = np.array([np.ptp(q[:, :, 0]) if len(q) else 0.0 for q in s])
    midden = np.array([(q[:, :, 0].max() + q[:, :, 0].min()) / 2 if len(q) else 0.0 for q in s])
    a = koorde.sum() * 0.01
    straal = np.abs(y - schroef_y) < 0.45 * schroef_d      # vlak achter de schroef is de straal al wat smaller
    return {"a": a, "x": (koorde * midden).sum() * 0.01 / a, "y": (koorde * y).sum() * 0.01 / a, "hoog": (koorde > 0).sum() * 0.01, "in_straal": koorde[straal].sum() * 0.01 / a}
