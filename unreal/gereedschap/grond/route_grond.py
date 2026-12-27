"""Maakt de grond in Bron/route_<n>.glb opnieuw, met dezelfde hoogtes maar met de oever op de goede plek.

    python3 unreal/gereedschap/grond/route_grond.py      (na export.gd, daarna route_rand.py)
route.gd weet alleen op 2,5 m nauwkeurig waar het water begint, en legt achter kades losse vlakke stukken neer. Daardoor stak er op veel plekken gras door de
kademuur of voor de beschoeiing uit. Hier telt de gemeentekaart (0,5 m). Van elk vak van 250 m blijven alleen de punten over die nodig zijn: de rand, alles
bij het water, en waar de grond anders meer dan FOUT m zou afwijken. De rest van het model (huizen, kades, bruggen) blijft zoals het is.
"""
import glob, os
import numpy as np
from scipy.interpolate import LinearNDInterpolator
from scipy.spatial import Delaunay

import glb
import oeverlijn
import soortkaart as K

FOUT = 0.05       # m
BIJ = 5.0         # m van de waterlijn: hier blijft elk punt
ONDER = 0.8       # m onder water ligt de bodem bij de kant: dan steekt er niets boven uit
STAP = 2.0
N = int(K.VAK / STAP) + 1


def hoogtes(g):
    """Hoogte en normaal op alle punten van 2 m; in het vaarwater ligt de grond onder water."""
    n, m = g.hoogte.shape
    xx = np.arange(m)[None, :] * STAP
    s = g.waterlijn()
    h = np.where(s <= 0, np.minimum(g.hoogte, K.peil(xx + g.x0) - ONDER), g.hoogte)
    zz = np.arange(n)[:, None] * STAP + g.z0
    x, z = np.broadcast_arrays(xx + g.x0, zz)
    h = np.minimum(h, oeverlijn.onder_bestrating(*g.muren, x.ravel(), z.ravel()).reshape(h.shape) - 0.08)      # anders steekt er gras door de klinkers
    dz, dx = np.gradient(g.hoogte, STAP)      # normaal van het land zelf, anders krijgt de oever een donkere rand
    nor = np.dstack([-dx, np.ones_like(dx), -dz])
    return h, nor / np.linalg.norm(nor, axis=2, keepdims=True), s


def vak(h, s):
    """Punten (rij, kolom) en driehoeken voor een vak van N bij N hoogtes."""
    r, k = np.mgrid[0:N, 0:N]
    alle = np.column_stack([r.ravel(), k.ravel()])
    neem = (r == 0) | (k == 0) | (r == N - 1) | (k == N - 1) | (np.abs(s) < BIJ)
    neem[::25, ::25] = True
    for _ in range(12):
        p = np.argwhere(neem)
        d = Delaunay(p)
        fout = np.abs(LinearNDInterpolator(d, h[neem])(alle).reshape(N, N) - h)
        # per blokje van 5 bij 5 alleen de slechtste erbij: dat houdt het aantal klein
        if fout.max() <= FOUT:
            break
        f = np.pad(fout, ((0, -N % 5), (0, -N % 5)))
        q = f.reshape(f.shape[0] // 5, 5, -1, 5).transpose(0, 2, 1, 3).reshape(f.shape[0] // 5, f.shape[1] // 5, 25)
        a, b = np.nonzero(q.max(2) > FOUT)
        w = q[a, b].argmax(1)
        neem[a * 5 + w // 5, b * 5 + w % 5] = True
    p = np.argwhere(neem)
    return p, Delaunay(p).simplices


def main():
    g = K.route()
    h, nor, s = hoogtes(g)
    for pad in sorted(glob.glob(os.path.join(K.BRON, 'route_[0-9]*.glb'))):
        delen, tel = [], 0
        for d in glb.delen(pad):
            if not d[0].startswith('luchtfoto_'):
                delen.append(d)
                continue
            i, j = map(int, d[0].split('_')[1:3])
            a, c = (int(q / STAP) for q in g.vakken[i, j])
            w = slice(a, a + N), slice(c, c + N)
            p, F = vak(h[w], s[w])
            r, k = p.T
            nat = (s[w][r, k] <= 0)[F]
            F = F[nat.all(1) | ~nat.any(1)]      # op de waterlijn zelf ligt route_rand.glb, precies tot de muur
            V = np.column_stack([k * STAP + c * STAP + g.x0, h[w][r, k], r * STAP + a * STAP + g.z0])
            op = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])[:, 1]
            F = np.where(op[:, None] < 0, F[:, ::-1], F)
            delen.append((d[0], V, nor[w][r, k], np.column_stack([k, r]) / (N - 1.0), F))
            tel += len(F)
        oud = os.path.getsize(pad)
        print('%s: %d driehoeken grond, %.1f naar %.1f MB' % (os.path.basename(pad), tel, oud / 1e6, glb.schrijf(pad, os.path.basename(pad)[:-4], delen) / 1e6))


if __name__ == '__main__':
    main()
