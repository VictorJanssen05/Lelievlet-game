"""Maakt Bron/route_rand.glb: het land langs de vaarroute loopt door tot aan het water.

    python3 unreal/gereedschap/grond/route_rand.py
De grond van route.gd heeft om de 2 m een punt. In het vakje waar de waterlijn door loopt zakt hij al weg, en dan staat er water achter de beschoeiing.
Hier komt per vakje een stuk grond bij, precies tot de waterlijn. De namen van de materialen zijn die van route.gd, zie Python/plas/kaartgrond.py.
"""
import os, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', q) for q in ('route', 'omgeving')]
import numpy as np

import gedeeld      # tools/route: het peil langs de route
import glb
import soortkaart as K

LAGER = 0.05      # m onder de grond ernaast: dan steekt hij niet door de rand van een kade heen
RAND = 0.27       # m boven het water: net onder de bovenkant van de houten beschoeiing (tools/route/maak_vakken.py)
STAP = 2.0


def main():
    g = K.route()
    n, m = g.hoogte.shape
    zz, xx = np.mgrid[0:n, 0:m] * STAP
    xx, zz = xx + g.x0, zz + g.z0
    s = g.waterlijn()
    nat = s <= 0
    vier = [(0, 0), (0, 1), (1, 1), (1, 0)]
    tel = sum(nat[a:n - 1 + a, b:m - 1 + b].astype(int) for a, b in vier)
    j, i = np.nonzero((tel > 0) & (tel < 4))
    echt = g.op(g.soort, i * STAP + g.x0 + 1, j * STAP + g.z0 + 1, 2) != K.NIETS
    j, i = j[echt], i[echt]
    peil = gedeeld.hoog(i * STAP + g.x0 + 1, j * STAP + g.z0 + 1)
    per, over = {}, 0
    for a, b, p in zip(j, i, peil):
        hoek = [(a + q, b + r) for q, r in vier]
        droog = [g.hoogte[h] for h in hoek if not nat[h]]
        if min(droog) < p - 0.2:      # achter een kademuur: daar legt route.gd zelf al grond
            over += 1
            continue
        y = min(min(droog) - LAGER, p + RAND)
        punten = []
        for h, l in zip(hoek, hoek[1:] + hoek[:1]):
            if not nat[h]:
                punten.append((xx[h], g.hoogte[h] - LAGER, zz[h]))
            if nat[h] != nat[l]:
                f = s[h] / (s[h] - s[l])
                punten.append((xx[h] + (xx[l] - xx[h]) * f, y, zz[h] + (zz[l] - zz[h]) * f))
        vak = 'luchtfoto_%d_%d' % ((b * STAP + g.x0 - K.VAK_X) // K.VAK + 100, (a * STAP + g.z0) // K.VAK + 100)
        V, F = per.setdefault(vak, ([], []))
        k = len(V)
        V += punten
        F += [(k, k + q + 1, k + q) for q in range(1, len(punten) - 1)]
    delen = []
    for naam, (V, F) in sorted(per.items()):
        V, F = np.array(V), np.array(F)
        op = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1]
        F[op < 0] = F[op < 0][:, ::-1]      # naar boven gericht
        delen.append((naam, V, np.tile((0.0, 1.0, 0.0), (len(V), 1)), V[:, [0, 2]] / K.VAK, F))
    print(len(delen), 'vakken,', sum(len(d[4]) for d in delen), 'driehoeken,', over, 'vakjes achter een kade overgeslagen,',
          glb.schrijf(os.path.join(K.BRON, 'route_rand.glb'), 'route_rand', delen) // 1024, 'kB')


if __name__ == '__main__':
    main()
