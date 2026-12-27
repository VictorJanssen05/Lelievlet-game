"""Maakt Bron/ondergrond.glb: het land zoals het op de gemeentekaart staat, elk pad en elke weg met zijn eigen materiaal.

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/maak_ondergrond.py      (eerst: tools/omgeving/haal.py ahn foto bgt)
Nodig: numpy, scipy, shapely 2.1, mapbox_earcut, pillow, tifffile. Daarna masker.py, sluis.py en haven_nat.py. Welke texturen erop komen: Python/plas/ondergrond.py.
"""
import os, sys, time
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import shapely

import glb
from hoogte import Hoogte, KANT
from snijden import Snijder, cellen, rand, samen
from vlakken import RICHTING, hoek, vlakken

BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
DICHTBIJ = 50.0      # m van de oever: tot hier kleine vakjes


def erf():
    """Omtrek van het erf van Maasgroep 18: dat ligt als eigen vloer in haven_0.glb."""
    v, f = next((v, f) for n, v, f in glb.lees(os.path.join(BRON, 'haven_0.glb')) if n.startswith('erf'))
    t = shapely.polygons(v[f][:, :, [0, 2]].astype(float))
    return shapely.union_all(shapely.buffer(t[shapely.area(t) > 0.01], 0.05))


def wand(P, boven, onder, h):
    """Rechte wand onder een rand, van het land naar het water of de sloot."""
    a, b = P[:, 0], P[:, 1]
    ya, yb = (Hoogte.op(h, q)[0] for q in (a, b))
    oa, ob = (np.full(len(a), onder) if np.isscalar(onder) else onder for _ in range(2))
    v = np.stack([np.column_stack([a[:, 0], ya + boven, a[:, 1]]), np.column_stack([b[:, 0], yb + boven, b[:, 1]]),
                  np.column_stack([b[:, 0], ob, b[:, 1]]), np.column_stack([a[:, 0], oa, a[:, 1]])], 1)
    r = b - a
    n = np.column_stack([-r[:, 1], np.zeros(len(r)), r[:, 0]])
    n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9
    k = np.arange(len(a))[:, None] * 4
    return v.reshape(-1, 3), np.repeat(n, 4, 0), np.concatenate([k + [0, 1, 2], k + [0, 2, 3]])


def rok(h, diep=5.0):
    """Een wand langs de vier randen van de kaart: de grove grond daarbuiten (grond_ver.glb) ligt niet overal even hoog, en in die kier was het zwart."""
    g = np.arange(-1200.0, 1200.1, 2.0)
    P = np.concatenate([np.stack([np.column_stack(a), np.column_stack(b)], 1) for r in (-1200.0, 1200.0) for a, b in (
        ((g[:-1], np.full(len(g) - 1, r)), (g[1:], np.full(len(g) - 1, r))), ((np.full(len(g) - 1, r), g[:-1]), (np.full(len(g) - 1, r), g[1:])))])
    v, n, f = wand(P, 0.0, Hoogte.op(h, P[:, 0])[0] - diep, h)
    return v, np.tile([0.0, 1.0, 0.0], (len(v), 1)), v[:, [0, 2]], np.concatenate([f, f[:, ::-1]])      # van beide kanten te zien


def main():
    t0 = time.time()
    H = Hoogte(erf())
    vl = vlakken(H.sdf)
    print({s: len(v) for s, v in vl.items()}, '%.0f s' % (time.time() - t0), flush=True)
    s4 = H.s4.reshape(600, 8, 600, 8).min((1, 3))
    fijn = (s4 < DICHTBIJ) & (H.s4.reshape(600, 8, 600, 8).max((1, 3)) > -4.0)
    H.grof(~fijn)
    sn = Snijder(cellen(fijn))
    print(len(sn.vak), 'vakjes', flush=True)
    delen = {}
    for soort, lijst in vl.items():
        h = H.bodem if soort == 'bodem' else H.land
        Ps, Ys, Ns, Us, Fs, m = [], [], [], [], [], 0
        for v in lijst:
            P, F = sn.deel(v)
            if not len(F):
                continue
            y, n = Hoogte.op(h, P)
            if soort == 'water':      # een sloot ligt vlak, iets onder de laagste oever
                rnd = shapely.get_coordinates(v.exterior)
                peil = np.percentile(Hoogte.op(h, rnd)[0], 10) - 0.35
                y, n = np.full(len(P), peil), np.tile([0.0, 1.0, 0.0], (len(P), 1))
                W, wn, wf = wand(rand(v), 0.0, peil - 0.02, h)
                delen.setdefault('natuur', []).append((W, wn, W[:, [0, 2]], wf))
            if soort in RICHTING:
                a, c = hoek(v), shapely.get_coordinates(v.centroid)[0]
                q = P - c
                U = np.column_stack([q[:, 0] * np.cos(a) + q[:, 1] * np.sin(a), -q[:, 0] * np.sin(a) + q[:, 1] * np.cos(a)])
            else:
                U = P
            Ps.append(P); Ys.append(y); Ns.append(n); Us.append(U); Fs.append(F + m)
            m += len(P)
        P, n, U, F = np.concatenate(Ps), np.concatenate(Ns), np.concatenate(Us), np.concatenate(Fs)
        delen.setdefault(soort, []).append((np.column_stack([P[:, 0], np.concatenate(Ys), P[:, 1]]), n, U, F))
        if soort == 'bodem':
            for v in lijst:
                r = rand(v)
                r = r[np.abs(r).max((1, 2)) < 1199.9]
                W, wn, wf = wand(r, 0.0, -KANT - 0.3, H.land)
                delen.setdefault('natuur', []).append((W, wn, W[:, [0, 2]], wf))
        print(soort, len(F), 'driehoeken %.0f s' % (time.time() - t0), flush=True)
    delen['natuur'].append(rok(H.land))
    uit = []
    for soort in sorted(delen):
        m, Q = 0, []
        for V, n, U, F in delen[soort]:
            Q.append((V, n, U, F + m))
            m += len(V)
        V, n, U, F = (np.concatenate(q) for q in zip(*Q))
        (V, n, U), F = samen(V, n, U, F=F)
        uit.append((soort, V, n, U, F))
    b = glb.schrijf(os.path.join(BRON, 'ondergrond.glb'), 'ondergrond', uit)
    print('ondergrond.glb %.1f MB, %d driehoeken' % (b / 1e6, sum(len(q[4]) for q in uit)))


if __name__ == '__main__':
    main()
