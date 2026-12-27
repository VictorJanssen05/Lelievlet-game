"""Haalt in Bron/route_<n>.glb de stenen kade weg waar in het echt een groene oever ligt, en zet daar een houten beschoeiing neer.

    ACHTERLAND_CACHE=<map> python3 unreal/gereedschap/grond/groene_oever.py      (na gevels.py en voor route_grond.py; opnieuw draaien mag)
tools/route/maak_vakken.py legt een kade van baksteen zodra er binnen 3 m iets van bestrating of erf op de kaart staat. Langs het Schiekanaal en de Schie lag
daardoor kilometers kade met gras erdoorheen. Hier telt wat er op vier plekken achter de rand ligt, en op een erf of de luchtfoto groen is. Heeft de
gemeente er wel een kademuur staan, dan blijft de muur met zijn deksteen en gaan alleen de klinkers erachter weg.
"""
import glob, os
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
import shapely

import glb
import hekken
import luchtfoto
import oeverlijn
import soortkaart as K
from oeverlijn import BRON, HOUT, KADE
from soortkaart import NR
from waterkant import bij_sluis

STEEN = (KADE, 10 + 9 * 16 + 9 * 256, 7 + 6 * 16 + 6 * 256)      # muur, deksteen en klinkers op het palet
ACHTER = (0.8, 1.6, 2.6, 3.6)      # m achter de rand
GROEN = 0.03                       # luchtfoto.py: zo groen is een begroeid erf
HOOGST = 1.3                       # m boven het water; hogere kades zijn echt van steen
KORT = 6.0                         # m: kortere stukken blijven zoals de kant ernaast
BREED = 3.75                       # m, tot zo ver achter de muur ligt de bestrating


def groene_stukken(g, s, n):
    """Welke stukken kade een groene oever worden."""
    kade = s[:, 4] > 0
    m = (s[:, :2] + s[:, 2:4]) / 2
    soort = np.stack([g.op(g.soort, *(m + n * a).T, 2) for a in ACHTER], 1)
    foto = nd.uniform_filter(np.nan_to_num(luchtfoto.kaarten(g)[0]), 3)
    groen = np.stack([g.op(foto, *(m + n * a).T, 1) for a in ACHTER], 1)
    zacht = np.isin(soort, [NR[q] for q in ('gras', 'bosgrond', 'planten')]) | (np.isin(soort, [NR['erf'], NR['plein']]) & (groen > GROEN))
    goed = ((zacht.sum(1) >= 3) | (zacht[:, 0] & zacht[:, 1])) & kade & (s[:, 5] < K.peil(s[:, 0]) + HOOGST) & ~bij_sluis(m)
    # stukken die aan elkaar vast zitten horen bij elkaar: kleine gaten dicht, en korte stukjes weer terug naar steen
    eind = np.concatenate([s[:, :2], s[:, 2:4]])
    paren = cKDTree(eind).query_pairs(0.15, output_type='ndarray') % len(s)
    lang = np.hypot(*(s[:, 2:4] - s[:, :2]).T)

    def groep(aan):
        nr = np.arange(len(s))
        a, b = paren[aan[paren[:, 0]] & aan[paren[:, 1]]].T
        for _ in range(4000):
            w = nr.copy()
            np.minimum.at(w, a, nr[b])
            np.minimum.at(w, b, nr[a])
            if (w == nr).all():
                break
            nr = w
        return np.bincount(nr, np.where(aan, lang, 0), len(s))[nr]
    laag = kade & (s[:, 5] < K.peil(s[:, 0]) + HOOGST) & ~bij_sluis(m) & (zacht.sum(1) >= 1)
    goed |= laag & ~goed & (groep(kade & ~goed) < KORT)
    return goed & (groep(goed) >= KORT)


def balk(a, b, n, y):
    """Zoals balk() in maak_vakken.py: 0,14 m dik, van 0,9 m onder tot 0,3 m boven het water. oeverlijn.py herkent hem aan zijn kleur."""
    P, N, F = [], [], []
    t = (b - a) / np.hypot(*(b - a))
    a, b = a - t * 0.03, b + t * 0.03
    for r, q in ((n, [(a + n * 0.07, b + n * 0.07)]), (-n, [(b - n * 0.07, a - n * 0.07)])):
        for u, w in q:
            i = len(P)
            P += [(u[0], y - 0.9, u[1]), (w[0], y - 0.9, w[1]), (w[0], y + 0.3, w[1]), (u[0], y + 0.3, u[1])]
            N += [(r[0], 0, r[1])] * 4
            F += [(i, i + 1, i + 2), (i, i + 2, i + 3)]
    i = len(P)
    P += [(*q[:1], y + 0.3, q[1]) for q in (a + n * 0.07, b + n * 0.07, b - n * 0.07, a - n * 0.07)]
    N += [(0, 1, 0)] * 4
    F += [(i, i + 1, i + 2), (i, i + 2, i + 3)]
    P, N, F = np.array(P, float), np.array(N, float), np.array(F)
    om = (np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]) * N[F[:, 0]]).sum(1) < 0      # de voorkant naar buiten
    F[om] = F[om][:, ::-1]
    return P, N, F


def main():
    g = K.route()
    s, n = g.muren
    goed = groene_stukken(g, s, n)
    lang = np.hypot(*(s[:, 2:4] - s[:, :2]).T)
    muur = shapely.distance(shapely.points((s[:, :2] + s[:, 2:4]) / 2), hekken.kademuren(g)) < 1.5
    print('kade:', round(lang[s[:, 4] > 0].sum()), 'm, waarvan groene oever:', round(lang[goed].sum()), 'm; muur blijft bij', round(lang[goed & muur].sum()), 'm')
    p, wie = oeverlijn._punten(s[:, :4])
    p, wie = p[s[wie, 4] > 0], wie[s[wie, 4] > 0]
    rijen = np.concatenate([p + n[wie] * a for a in np.arange(0.0, BREED, 0.2)])
    bij, van = cKDTree(rijen), np.tile(wie, len(np.arange(0.0, BREED, 0.2)))
    uv = (np.array([HOUT % 64, HOUT // 64]) + 0.5) / 64
    for pad in sorted(glob.glob(os.path.join(BRON, 'route_[0-9]*.glb'))):
        delen = glb.delen(pad)
        nr = next((i for i, d in enumerate(delen) if d[0] == 'palet'), None)
        if nr is None:
            continue
        _, V, N, U, F, *meer = delen[nr]
        c = np.floor(U[F].mean(1) * 64).astype(int)
        T = V[F].mean(1)
        af, k = bij.query(T[:, [0, 2]])
        dichtst = van[k]
        weg = np.isin(c[:, 0] + c[:, 1] * 64, STEEN) & (af < 0.4) & goed[dichtst] & (np.abs(T[:, 1] - s[dichtst, 5]) < 2.0)
        weg &= ~muur[dichtst] | (c[:, 0] + c[:, 1] * 64 == STEEN[2])
        if not weg.any():
            continue
        F = F[~weg]
        doos = [balk(s[i, :2], s[i, 2:4], n[i], float(K.peil(s[i, 0]))) for i in np.unique(dichtst[weg]) if not muur[i]]
        begin = len(V)
        for P, M, D in doos:
            V, N, F = np.vstack([V, P]), np.vstack([N, M]), np.vstack([F, D + len(V)])
        U = np.vstack([U, np.tile(uv, (len(V) - begin, 1))])
        meer = [np.vstack([m, np.zeros((len(V) - begin, 2))]) for m in meer]
        houd, F = np.unique(F, return_inverse=True)
        delen[nr] = ('palet', V[houd], N[houd], U[houd], F.reshape(-1, 3), *(m[houd] for m in meer))
        glb.schrijf(pad, os.path.basename(pad)[:-4], delen)
        print(os.path.basename(pad), int(weg.sum()), 'driehoeken steen weg,', len(doos), 'stukken hout')


if __name__ == '__main__':
    main()
