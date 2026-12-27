"""Maakt Bron/route_rand.glb: het land langs de vaarroute loopt door tot aan het water.

    python3 unreal/gereedschap/grond/route_rand.py
De grond (route_grond.py) heeft om de 2 m een punt. In het vakje waar de waterlijn door loopt zakt hij al weg, en dan staat er water achter de beschoeiing.
Hier komt per vakje een stuk grond bij, precies tot de waterlijn. De namen van de materialen zijn die van route.gd, zie Python/plas/kaartgrond.py.
"""
import os
import numpy as np
from scipy import ndimage as nd

import glb
import route_grond
import soortkaart as K

RAND = 0.27       # m boven het water: net onder de bovenkant van de houten beschoeiing (tools/route/maak_vakken.py)
STAP = 2.0
FIJN = 4            # zo fijn volgt de rand het water: vakjes van STAP / FIJN m


def vakje(s, h):
    """Een vakje van STAP m, tot aan de waterlijn. s: m tot het water op FIJN + 1 bij FIJN + 1 punten, h: hoogte op de hoeken nw, no, zo, zw."""
    f = np.arange(FIJN + 1) / FIJN
    hoogte = lambda z, x: (h[0] * (1 - x) + h[1] * x) * (1 - z) + (h[3] * (1 - x) + h[2] * x) * z
    if (s > 0).all():
        return np.array([(0, h[0], 0), (STAP, h[1], 0), (STAP, h[2], STAP), (0, h[3], STAP)], float), np.array([(0, 2, 1), (0, 3, 2)])
    V, F = [], []
    for a in range(FIJN):
        for b in range(FIJN):
            hoek = [(a, b), (a, b + 1), (a + 1, b + 1), (a + 1, b)]
            rand = []
            for k, l in zip(hoek, hoek[1:] + hoek[:1]):
                if s[k] > 0:
                    rand.append((f[k[0]], f[k[1]]))
                if (s[k] > 0) != (s[l] > 0):
                    t = s[k] / (s[k] - s[l])
                    rand.append((f[k[0]] + (f[l[0]] - f[k[0]]) * t, f[k[1]] + (f[l[1]] - f[k[1]]) * t))
            F += [(len(V), len(V) + q + 1, len(V) + q) for q in range(1, len(rand) - 1)]
            V += [(x * STAP, hoogte(z, x), z * STAP) for z, x in rand]
    return np.array(V, float).reshape(-1, 3), np.array(F, int).reshape(-1, 3)


def main():
    g = K.route()
    n, m = g.hoogte.shape
    grond, _, s = route_grond.hoogtes(g)
    nat = s <= 0
    vier = [(0, 0), (0, 1), (1, 1), (1, 0)]
    fijn = g.fijn[:(n - 1) * 4, :(m - 1) * 4].reshape(n - 1, 4, m - 1, 4)      # ook waar alleen een hoekje land is
    j, i = np.nonzero((fijn.max((1, 3)) > -0.35) & (fijn.min((1, 3)) < 0.35))
    echt = g.op(g.soort, i * STAP + g.x0 + 1, j * STAP + g.z0 + 1, 2) != K.NIETS
    echt &= np.abs(g.op(g.water, i * STAP + g.x0 + 1, j * STAP + g.z0 + 1, 1)) < 4      # geen sloten
    j, i = j[echt], i[echt]
    per = {}
    lat = np.arange(FIJN + 1) * STAP / FIJN
    water = lambda x, z: sum(g.op(g.fijn, x + lat[None, :] + a, z + lat[:, None] + b, 2) for a in (-0.2, 0.2) for b in (-0.2, 0.2)) / 4
    # hoogte op elk punt; in het water die van de laagste droge buur, zodat vakjes naast elkaar precies aansluiten
    buur = nd.minimum_filter(np.where(nat, 99.0, g.hoogte), 3)
    h = np.where(nat, np.minimum(buur, K.peil(np.arange(m) * STAP + g.x0)[None, :] + RAND), grond)
    for a, b in zip(j, i):
        hoek = [(a + q, b + r) for q, r in vier]
        punten, F1 = vakje(water(b * STAP + g.x0, a * STAP + g.z0), [h[q] for q in hoek])
        punten += (b * STAP + g.x0, 0.0, a * STAP + g.z0)
        vak = 'luchtfoto_%d_%d' % ((b * STAP + g.x0 - K.VAK_X) // K.VAK + 100, (a * STAP + g.z0) // K.VAK + 100)
        V, F = per.setdefault(vak, ([], []))
        k = len(V)
        V.extend(punten)
        F.extend(F1 + k)
    delen = []
    for naam, (V, F) in sorted((k, w) for k, w in per.items() if w[1]):
        V, nr = np.unique(np.round(np.array(V), 3), axis=0, return_inverse=True)
        F = nr.reshape(-1)[np.array(F)]
        F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
        op = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1]
        F[op < 0] = F[op < 0][:, ::-1]      # naar boven gericht
        delen.append((naam, V, np.tile((0.0, 1.0, 0.0), (len(V), 1)), V[:, [0, 2]] / K.VAK, F))
    print(len(delen), 'vakken,', sum(len(d[4]) for d in delen), 'driehoeken,',
          glb.schrijf(os.path.join(K.BRON, 'route_rand.glb'), 'route_rand', delen) // 1024, 'kB')


if __name__ == '__main__':
    main()
