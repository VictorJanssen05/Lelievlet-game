"""Muren van opvallende gebouwen langs de vaarroute in hun echte kleur, in route_<n>.glb.

    python3 unreal/gereedschap/grond/gevelkleur.py      (na gevels.py, voor route_ramen.py)
Uit Godot krijgt elk huis een kleur die alleen past bij het bouwjaar. In de tabel staan de gebouwen waarvan de luchtfoto (PDOK, schuin genomen) laat zien
dat het anders is. Zet er alleen gebouwen in waarvan je de kleur echt gezien hebt. Een tweede keer draaien verandert niets.
"""
import glob, os
import numpy as np

import glb
from route_ramen import BRON, muren

ROOD, OKER = (10, 5, 4), (11, 8, 5)      # r, g, b van 0 tot 15, het palet van gereedschap/export/basis.gd

# midden (x, z) en straal in m; welke kant de muur op kijkt (x, z); welk stuk van de muren: afstand tot het midden in die richting; kleur
GEBOUWEN = [
    # de twee woontorens aan de Coolhaven: de lange muren zijn zalmrood
    ((-3903, 2865), 32, (0.92, -0.39), (-99, 99), ROOD), ((-3903, 2865), 32, (-0.92, 0.39), (-99, 99), ROOD),
    ((-4055, 2930), 32, (0.92, -0.39), (-99, 99), ROOD), ((-4055, 2930), 32, (-0.92, 0.39), (-99, 99), ROOD),
    # de gevangenis aan de Schie: buiten oker, rond de binnenplaatsen rood
    ((-5535, 1108), 100, (0.79, -0.61), (15, 99), OKER), ((-5535, 1108), 100, (-0.79, 0.61), (15, 99), OKER),
    ((-5535, 1108), 100, (0.79, -0.61), (-99, 15), ROOD), ((-5535, 1108), 100, (-0.79, 0.61), (-99, 15), ROOD),
]


def verf(v, uv, f, raam):
    """uv met de nieuwe kleuren; geeft ook hoeveel m2 muur er anders is. raam: het is de uv2 van een muur met ramen, zie gevels.py."""
    q, uv, m2 = v[f].astype(float), uv.copy(), 0.0
    if not any(np.hypot(*(q.mean(1)[:, [0, 2]] - m).T).min() < r for m, r, *_ in GEBOUWEN):
        return uv, m2
    for i, n, x0, x1 in muren(q):
        w = q[i].reshape(-1, 3)
        if np.ptp(w[:, 1]) < 3.0:      # kade of muurtje
            continue
        c = np.array([w[:, 0].mean(), w[:, 2].mean()])
        for midden, straal, kant, (dichtst, verst), (r, g, b) in GEBOUWEN:
            ver = (c - midden) @ n
            if np.hypot(*(c - midden)) < straal and n @ np.array(kant) > 0.97 and dichtst <= ver < verst:
                nr = r + 16 * g + 256 * b
                if raam:
                    uv[np.unique(f[i]), 0] = np.round(np.array([r, g, b]) * 9 / 15) @ [100, 10, 1]
                else:
                    uv[np.unique(f[i])] = [(nr % 64 + 0.5) / 64, (nr // 64 + 0.5) / 64]
                m2 += (x1 - x0) * np.ptp(w[:, 1])
                break
    return uv, m2


def main():
    for pad in sorted(glob.glob(os.path.join(BRON, 'route_[0-9]*.glb'))):
        delen, m2 = glb.delen(pad), 0.0
        for k, d in enumerate(delen):
            waar = {'palet': 3, 'gevel': 6}.get(d[0])
            if waar:
                uv, erbij = verf(d[1], d[waar], d[4], d[0] == 'gevel')
                delen[k], m2 = (*d[:waar], uv, *d[waar + 1:]), m2 + erbij
        if m2:
            glb.schrijf(pad, os.path.basename(pad)[:-4], delen)
            print(os.path.basename(pad), round(m2), 'm2 muur in de echte kleur')


if __name__ == '__main__':
    main()
