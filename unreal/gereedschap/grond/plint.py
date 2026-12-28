"""Zet een plint onder huizen die boven de grond zweven, zodat hun muren tot in de grond lopen.

    python3 unreal/gereedschap/grond/plint.py [plas] [harderhaven]      (na gevels, route_ramen en alles wat grond maakt; voor nalopen.py)
De huizen (3D BAG) en de grond (hoogtekaart, grof in de verte) komen uit verschillende bronnen en schelen soms een paar meter. Onder de open onderrand van
zo'n huis komt een strook muur in de kleur van het huis. Een overstek, balkon of dakopbouw blijft zoals hij is: daar staat al een muur onder, of het
hangt met opzet. Een tweede keer draaien verandert bijna niets.
"""
import glob, os, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

import glb
from nalopen import DAKEN, K, modellen, paren

GAT = (0.4, 6.0)       # m: zweeft een huis minder, dan zie je het niet; meer, dan is het een overstek
GEVEL = 2.2            # m: losse gevels alleen als ze zo laag hangen
GROOT = (4.0, 2.2)     # m: zo breed en hoog moet een stuk zijn
DIEP = 0.3             # m: zo ver de grond in


def stukken(v, t):
    """Welke punten aan elkaar vastzitten: per hoekpunt het nummer van zijn plek, de plekken, en per plek het stuk."""
    u, plek = np.unique(np.round(v * 20).astype(np.int64), axis=0, return_inverse=True)
    T = plek.ravel()[t]
    _, stuk = connected_components(coo_matrix((np.ones(len(T) * 2), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), shape=(len(u),) * 2), directed=False)
    return T, u / 20.0, stuk


def eronder(vlakken, P):
    """Het hoogste vlak dat onder elk punt ligt."""
    wie, y = paren(vlakken, P[:, [0, 2]])
    ok = y <= P[wie, 1] + 0.3
    uit = np.full(len(P), -1e9)
    np.maximum.at(uit, wie[ok], y[ok])
    return uit


def randen(T, x, stuk):
    """Open onderranden: driehoek, en de twee plekken in de draairichting van die driehoek."""
    laagst = np.full(stuk.max() + 1, 1e9)
    np.minimum.at(laagst, stuk, x[:, 1])
    e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
    wie = np.tile(np.arange(len(T)), 3)
    _, i, n = np.unique(np.sort(e, 1), axis=0, return_index=True, return_counts=True)
    i = i[n == 1]
    e, wie = e[i], wie[i]
    ok = (e[:, 0] != e[:, 1]) & (x[e, 1] < laagst[stuk[e]] + 0.1).all(1)
    return wie[ok], e[ok]


def loop(naam):
    b = K.BRON if naam == 'plas' else os.path.join(K.BRON, naam)
    grond, dak, _ = modellen(b, naam)
    grond, dak = np.asarray(grond, 'f4'), np.asarray(dak, 'f4')
    paden = [p for p in sorted(glob.glob(os.path.join(b, '*.glb')))
             if os.path.basename(p).startswith(('stad_', 'route_huizen')) or os.path.basename(p)[6:-4].isdigit() and os.path.basename(p).startswith('route_')]
    alles = np.concatenate([v[t].reshape(-1, 3) for p in paden for n, v, t in glb.lees(p) if n in DAKEN])
    boom = cKDTree(alles[:, [0, 2]])
    for pad in paden:
        delen = glb.delen(pad)
        nr = {d[0]: i for i, d in enumerate(delen)}
        if 'palet' not in nr:
            continue
        pal = delen[nr['palet']]
        kleur = cKDTree(pal[1])
        nieuw, huizen = [], 0
        for soort in DAKEN:
            if soort not in nr:
                continue
            _, v, _, uv, t = delen[nr[soort]][:5]
            T, x, stuk = stukken(v, t)
            mn, mx = np.full((stuk.max() + 1, 3), 1e9), np.full((stuk.max() + 1, 3), -1e9)
            np.minimum.at(mn, stuk, x)
            np.maximum.at(mx, stuk, x)
            wie, e = randen(T, x, stuk)
            s = stuk[e[:, 0]]
            maat = mx - mn
            ok = (maat[s][:, [0, 2]] > GROOT[0]).all(1) & (maat[s, 1] > GROOT[1])
            wie, e, s = wie[ok], e[ok], s[ok]
            if not len(e):
                continue
            A, B = x[e[:, 0]], x[e[:, 1]]
            M = (A + B) / 2
            naar = (mn + mx)[s] / 2 - M
            naar[:, 1] = 0
            M = M + naar / np.maximum(np.linalg.norm(naar, axis=1), 1e-6)[:, None] * 0.2
            g = eronder(grond, M)
            gat = np.where(g > -1e8, M[:, 1] - np.maximum(g, eronder(dak, M)), 0)
            orde = np.argsort(s, kind='stable')
            for q in np.split(orde, np.flatnonzero(np.diff(s[orde])) + 1):
                m, k = np.median(gat[q]), s[q[0]]
                if not GAT[0] < m < (GAT[1] if soort == 'palet' else GEVEL):
                    continue
                # staat er al een muur van een ander stuk onder?
                c = (mn[k] + mx[k])[[0, 2]] / 2
                p = alles[boom.query_ball_point(c, float(np.hypot(*maat[k][[0, 2]]) / 2 + 1))]
                p = p[((p[:, [0, 2]] > mn[k][[0, 2]] - 0.7) & (p[:, [0, 2]] < mx[k][[0, 2]] + 0.7)).all(1)]
                if p[:, 1].min() < np.median(g[q]) + GAT[0]:
                    continue
                huizen += 1
                for r in q[gat[q] > 0.1]:
                    a, d = A[r], B[r]
                    laag = M[r, 1] - gat[r] - DIEP
                    n = np.cross(*(np.diff(v[t[wie[r]]], axis=0)))
                    n[1] = 0
                    if np.linalg.norm(n) < 1e-6:
                        continue
                    w = uv[t[wie[r]][0]] if soort == 'palet' else pal[3][kleur.query(a)[1]]
                    nieuw.append((np.array([d, a, [a[0], laag, a[2]], [d[0], laag, d[2]]]), n / np.linalg.norm(n), w))
        if nieuw:
            k = len(nieuw)
            f = (np.array([[0, 1, 2], [0, 2, 3]])[None] + len(pal[1]) + np.arange(k)[:, None, None] * 4).reshape(-1, 3)
            delen[nr['palet']] = ('palet', np.concatenate([pal[1]] + [q[0] for q in nieuw]), np.concatenate([pal[2], np.repeat([q[1] for q in nieuw], 4, 0)]),
                                  np.concatenate([pal[3], np.repeat([q[2] for q in nieuw], 4, 0)]), np.concatenate([pal[4].astype(np.int64), f]), *pal[5:])
            glb.schrijf(pad, os.path.basename(pad)[:-4], delen)
        print('%s %s: %d huizen, %d stroken' % (naam, os.path.basename(pad), huizen, len(nieuw)))


if __name__ == '__main__':
    for gebied in sys.argv[1:] or ('plas', 'harderhaven'):
        loop(gebied)
