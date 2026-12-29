"""Zet gras, bloemen, riet en struiken op de stukken oever van de plas die kaal bleven: wilde eilandjes en bochten in het park zonder beschoeiing.

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/wilde_oever.py      (na waterkant.py en beschoeiing.py, voor plint.py en nalopen.py)
waterkant.py volgt de lijnen van de gemeentekaart. Die missen de kleinste eilandjes en lopen op sommige plekken naast de grond van het spel. Hier komt de rand
uit de grond zelf (Bron/ondergrond.glb). Op de luchtfoto zijn het verwilderde plekken met struiken tot in het water, zonder planken.
Vult waterkant.json, struiken.json en graskaart.bin aan. Een tweede keer draaien vindt alleen nog wat de eerste keer kaal bleef.
"""
import json, os
import numpy as np
import shapely
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

import boomstammen
import glb
from beschoeiing import HAVEN, bij_sluis, in_vak
from gras import pak
from hoogte import Hoogte
from nalopen import paren
from oeverrand import bij_groen
from waterkant import BRON, N, golf, graskaart

VER = 15.0                # m van het vaarwater: verder weg zie je het niet
HOUT, PLANT = 1.2, 1.0    # m: zo dichtbij staat er al beschoeiing of een plant
STEIGER = 2.0             # m vrij
DROOG = 0.04              # m boven het water
STAP = 0.5                # m tussen twee pollen
KLEIN = 120.0             # m2: een eilandje dat zo klein is, krijgt ook struiken
HOOG = 21                 # hoogte van het gras op de kaart, per 2 cm
STRUIK = ((6, 4.2), (7, 5.1))      # nummer in scene.json, hoogte van het model in m


def grond():
    """Driehoeken van het land (n, 3, 3), welke daarvan groen zijn, en van elke driehoek het oppervlak van het stuk land waar hij bij hoort."""
    delen = [(n, v[t]) for n, v, t in glb.lees(os.path.join(BRON, 'ondergrond.glb')) if n not in ('bodem', 'water')]
    T, groen = np.concatenate([t for _, t in delen]), np.concatenate([np.full(len(t), n == 'natuur') for n, t in delen])
    a, b = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    vlak = np.abs(a[:, 0] * b[:, 2] - a[:, 2] * b[:, 0]) / 2
    T, groen, vlak = T[vlak > 1e-4], groen[vlak > 1e-4], vlak[vlak > 1e-4]      # zonder de rechte zijkanten
    u, i = np.unique(np.round(T.reshape(-1, 3)[:, [0, 2]] * 20).astype(np.int64), axis=0, return_inverse=True)
    F = i.ravel().reshape(-1, 3)
    _, stuk = connected_components(coo_matrix((np.ones(len(F) * 2), (np.r_[F[:, 0], F[:, 1]], np.r_[F[:, 1], F[:, 2]])), shape=(len(u),) * 2), directed=False)
    return T, groen, np.bincount(stuk[F[:, 0]], vlak)[stuk[F[:, 0]]], F


def hoogte(T, P):
    """Hoogte van het land op elk punt, nan waar geen land is."""
    wie, y = paren(T, P)
    uit = np.full(len(P), -np.inf)
    np.maximum.at(uit, wie, y)
    return np.where(np.isfinite(uit), uit, np.nan)


def rand(T, groen, groot, F):
    """Punten op de rand van het groen met water ernaast, de richting naar het water en hoe groot dat stuk land is."""
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    p = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])[..., [0, 2]].astype(float)
    midden, m, g = np.tile(T[..., [0, 2]].mean(1), (3, 1)), np.tile(groot, 3), np.tile(groen, 3)
    _, i, n = np.unique(np.sort(e, 1), axis=0, return_index=True, return_counts=True)
    i = i[(n == 1) & g[i]]
    P, W, M = [], [], []
    for (a, b), c, opp in zip(p[i], midden[i], m[i]):
        lang = np.hypot(*(b - a))
        if lang < 0.02:
            continue
        w = np.array([b[1] - a[1], a[0] - b[0]]) / lang
        w = w if (c - a) @ w < 0 else -w
        d = np.arange(0.125, max(lang, 0.13), 0.25)[:, None] / lang
        P.append(a + (b - a) * np.minimum(d, 1))
        W.append(np.tile(w, (len(d), 1)))
        M.append(np.full(len(d), opp))
    P, W, M = np.concatenate(P), np.concatenate(W), np.concatenate(M)
    ok = np.isnan(hoogte(T, P + W * 0.35)) & (np.nan_to_num(hoogte(T, P - W * 0.3), nan=-9) > DROOG)      # geen naad met een pad, en geen bodem die schuin onder water ligt
    return P[ok], W[ok], M[ok]


def uitdunnen(P, afstand, r):
    """Een deel van de punten, zo dat er geen twee dichter bij elkaar staan dan afstand."""
    boom, weg, uit = cKDTree(P), np.zeros(len(P), bool), []
    for i in r.permutation(len(P)):
        if not weg[i]:
            uit.append(i)
            weg[boom.query_ball_point(P[i], afstand)] = True
    return np.array(uit, int)


def main():
    H, r = Hoogte(shapely.box(-9999, -9999, -9998, -9998)), np.random.default_rng(31)
    T, groen, groot, F = grond()
    P, W, M = rand(T, groen, groot, F)
    lees = lambda f: json.load(open(os.path.join(BRON, f)))
    water, struiken = lees('waterkant.json'), lees('struiken.json')
    hout = cKDTree([(q[1], q[3]) for q in lees('beschoeiing.json')])
    plant = cKDTree([(q[0], q[2]) for v in water.values() for q in v])
    steiger = np.concatenate([v for n in ('haven_0', 'haven_1', 'haven_2', 'steigers') for _, v, _ in glb.lees(os.path.join(BRON, n + '.glb'))])
    steiger = cKDTree(np.unique(steiger[(steiger[:, 1] > -0.5) & (steiger[:, 1] < 1.6)][:, [0, 2]].round(0), axis=0))
    ok = (np.abs(P).max(1) < 1185) & (P[:, 0] > -830) & (H.sdf(P) < VER)
    P, W, M = P[ok], W[ok], M[ok]
    ok = (bij_groen(P) | (M < KLEIN)) & ~in_vak(P, HAVEN) & ~bij_sluis(P) & ~boomstammen.erbij(P) & (steiger.query(P)[0] > STEIGER)
    ok &= (hout.query(P)[0] > HOUT) & (plant.query(P)[0] > PLANT)
    P, W, M = P[ok], W[ok], M[ok]
    print('%d m kale oever, waarvan %d m op eilandjes' % (len(P) / 4, (M < KLEIN).sum() / 4))
    if not len(P):
        return
    dichtbij = cKDTree(P).query(T[..., [0, 2]].mean(1))[0] < 25.0      # de rest van het land doet niet meer mee, dat scheelt minuten
    T, groen, groot = T[dichtbij], groen[dichtbij], groot[dichtbij]
    i = uitdunnen(P, STAP, r)
    y, g = hoogte(T, P[i] - W[i] * 0.3), golf(P[i])
    erin = P[i] - W[i] * r.uniform(0.25, 1.1, len(i))[:, None]      # hoge halmen iets van de rand
    rij = lambda p, h, *a: [round(float(q), 2) for q in (p[0], h, p[1], *a)]
    nieuw = {'gras': 0, 'riet': 0, 'hoog': 0}
    for p, w, h, a, q, hq, klein in zip(P[i], W[i], y, g, erin, hoogte(T, erin), M[i] < KLEIN):
        draai = np.degrees(np.arctan2(-w[1], w[0]))
        water['gras'].append(rij(p - w * r.uniform(0.0, 0.2), h - 0.03, draai + r.uniform(-14, 14), r.uniform(1.1, 1.5), (1.25 + 0.4 * a) * r.uniform(0.8, 1.25)))
        nieuw['gras'] += 1
        if r.random() < 0.55:
            soort = 'gras' if r.random() < 0.7 else 'paars' if a > 0.3 else 'wit' if a > -0.3 else 'geel'
            maat = r.uniform(0.5, 0.95)
            if np.isfinite(hq):
                water['hoog_' + soort].append(rij(q, hq - 0.02, r.uniform(0, 360), maat, maat * r.uniform(0.85, 1.15)))
                nieuw['hoog'] += 1
        if a < (0.45 if klein else -0.1) and r.random() < 0.8:      # op een eilandje bijna rondom, anders zie je de kale zijkant
            water['riet'].append(rij(p + w * r.uniform(0.15, 0.6), -0.28, r.uniform(0, 360), 1.0, r.uniform(0.6, 0.95)))
            nieuw['riet'] += 1
    # wat erachter ligt: hoog gras op de kaart, en op de eilandjes struiken
    k = np.arange(N) + 0.5 - N / 2
    m = np.stack(np.meshgrid(k, k), -1).reshape(-1, 2)
    bij = np.flatnonzero(cKDTree(P).query(m, distance_upper_bound=6.0)[0] < 6.0)
    d = cKDTree(P[M < KLEIN]).query(m[bij])[0]
    op = np.isfinite(hoogte(T[groen & (groot < KLEIN)], m[bij])) & (d < 6.0)
    dicht = np.isfinite(hoogte(T[groen], m[bij])) & (cKDTree(P).query(m[bij])[0] < 1.6)
    kaart = graskaart().ravel().copy()
    c = bij[(op | dicht) & (kaart[bij] < HOOG)]
    kaart[c] = HOOG
    q = np.concatenate([P[M < KLEIN] - W[M < KLEIN] * a for a in (0.5, 1.2, 2.2, 3.4)])
    q = q[np.isfinite(hoogte(T[groen & (groot < KLEIN)], q))]
    oud = cKDTree([(t[1], t[3]) for t in struiken])
    n = len(struiken)
    q = q[uitdunnen(q, 1.9, r)] if len(q) else q
    for p, h in zip(q, hoogte(T, q)):
        if oud.query(p)[0] < 1.2:
            continue
        soort, model = STRUIK[int(r.random() < 0.35)]
        maat = r.uniform(1.3, 2.9) / model
        struiken.append([soort, *(round(float(a), 2) for a in (p[0], h - 0.1, p[1], maat, maat * r.uniform(1.0, 1.35), r.uniform(0, 360)))])
    print(nieuw, len(struiken) - n, 'struiken,', len(c), 'm2 gras')
    for f, w in (('waterkant.json', water), ('struiken.json', struiken)):
        with open(os.path.join(BRON, f), 'w') as uit:
            json.dump(w, uit, separators=(',', ':'))
    with open(os.path.join(BRON, 'graskaart.bin'), 'wb') as f:
        f.write(pak(kaart.reshape(N, N)))


if __name__ == '__main__':
    main()
