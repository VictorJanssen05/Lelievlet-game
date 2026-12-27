"""Waar de kademuren en de beschoeiing langs de vaarroute precies staan, uit de modellen Bron/route_<n>.glb zelf (tools/route/maak_vakken.py maakte ze).

De gemeentekaart op 0,5 m is te grof om de grond er precies op te laten aansluiten: dan blijft er een kier of steekt er gras door de muur.
Gebruikt door soortkaart.py (afstand tot het water) en route_grond.py (de grond onder de bestrating van een kade).
"""
import glob, os
import numpy as np
from scipy.spatial import cKDTree

import glb

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'LelievletUnreal', 'Bron')
KADE, HOUT = 6 + 5 * 16 + 4 * 256, 5 + 5 * 16 + 4 * 256      # hun kleur op het palet: de baksteen van de muur, het hout van de balk
BIJ = 1.6                  # m: zo ver van de lijn telt hij in plaats van de kaart
STAP = 0.1                 # m tussen de punten op de lijn


def stukken():
    """Van elk stuk muur of balk: begin en eind (x, z), of het een kade is, en de hoogte van de bovenkant en de buitenkant (x, z)."""
    from soortkaart import peil      # die gebruikt dit bestand ook
    uit = []
    for pad in sorted(glob.glob(os.path.join(BRON, 'route_[0-9]*.glb'))):
        for naam, V, N, U, F in glb.lees(pad, True):
            if naam != 'palet':
                continue
            c = np.floor(U[F].mean(1) * 64).astype(int)
            nr = c[:, 0] + c[:, 1] * 64
            staat = np.abs(N[F[:, 0], 1]) < 0.3
            T, nor, nr = V[F[staat]], N[F[staat][:, 0]][:, [0, 2]], nr[staat]
            y = T[..., 1]
            laag = y - y.min(1, keepdims=True) < 0.05
            twee = laag.sum(1) == 2      # de driehoek met de onderkant van de muur
            T, laag, nor, nr = T[twee], laag[twee], nor[twee], nr[twee]
            p, top = T[laag].reshape(-1, 2, 3), T[..., 1].max(1)
            lang = np.hypot(p[:, 1, 0] - p[:, 0, 0], p[:, 1, 2] - p[:, 0, 2])
            onder, water = p[:, 0, 1], peil(p[:, 0, 0])
            # een balk herken je aan zijn hoogte (balk() in maak_vakken.py), want zijn kleur verschilt per vak en is soms die van de baksteen
            hout = (np.abs(onder - water + 0.9) < 0.04) & (np.abs(top - water - 0.3) < 0.04)
            kade = (nr == KADE) & (onder < water - 1.2) & (top - onder > 0.8)
            goed = (lang > 0.25) & (hout | kade)
            uit += [(*a[0, [0, 2]], *a[1, [0, 2]], d, t, *w) for a, d, t, w in zip(p[goed], kade[goed], top[goed], nor[goed])]
    return np.array(uit, float)


def _punten(s):
    p, w = [], []
    for i, (x0, z0, x1, z1, *_) in enumerate(s):
        n = max(2, int(np.ceil(np.hypot(x1 - x0, z1 - z0) / STAP)) + 1)
        f = np.linspace(0, 1, n)
        p.append(np.column_stack([x0 + (x1 - x0) * f, z0 + (z1 - z0) * f]))
        w += [i] * n
    return np.concatenate(p), np.array(w)


def verfijn(g):
    """Zet in g.fijn vlak bij een muur de echte afstand tot die muur. Water is min, land plus, net als op de kaart."""
    s = stukken()
    r = s[:, 2:4] - s[:, :2]
    r /= np.hypot(*r.T)[:, None]
    n = np.column_stack([-r[:, 1], r[:, 0]])
    m = (s[:, :2] + s[:, 2:4]) / 2
    # welke kant is land: kijk op de kaart aan beide kanten
    kijk = sum(g.op(g.fijn, *(m + n * a).T, 2) - g.op(g.fijn, *(m - n * a).T, 2) for a in (0.8, 1.6))
    n *= np.where(kijk >= 0, 1.0, -1.0)[:, None]
    neem = (s[:, 4] > 0) | ((s[:, 6:8] * n).sum(1) > 0)      # van een balk alleen de kant van het land
    s, n = s[neem], n[neem]
    p, wie = _punten(s)
    j, i = np.nonzero(np.abs(g.fijn) < BIJ + 0.8)
    q = np.column_stack([i * 0.5 + 0.25 + g.x0, j * 0.5 + 0.25 + g.z0])
    af, k = cKDTree(p).query(q, distance_upper_bound=BIJ)
    dicht = np.isfinite(af)
    k = k[dicht]
    erin = np.where(s[wie[k], 4] > 0, -0.04, 0.11)      # tot net achter de kademuur, en een stukje onder de balk van 0,14 m door
    langs = ((q[dicht] - p[k]) * n[wie[k]]).sum(1)
    g.fijn[j[dicht], i[dicht]] = np.where(np.abs(langs) > 0.02, np.sign(langs) * af[dicht], langs) + erin
    return s, n


def onder_bestrating(s, n, x, z, breed=4.6):
    """Hoogte van de bestrating van een kade op punten (x, z), inf waar geen kade is. n: richting van het land."""
    s, n = s[s[:, 4] > 0], n[s[:, 4] > 0]
    p, wie = _punten(s)
    q = np.column_stack([x, z])
    uit = np.full(len(q), np.inf)
    for a in np.arange(0.4, breed, 0.7):      # rijen punten over de bestrating
        af, k = cKDTree(p + n[wie] * a).query(q, distance_upper_bound=0.75)
        k = np.where(np.isfinite(af), k, 0)
        uit = np.where(np.isfinite(af), np.minimum(uit, s[wie[k], 5] + 0.25), uit)
    return uit
