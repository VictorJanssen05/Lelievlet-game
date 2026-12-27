"""Maakt Bron/waterkant.json en Bron/waterkant_gras.glb: gras dat over de beschoeiing hangt pollen riet ervoor en hoge halmen en bloemen erachter, zodat land en water in elkaar overlopen.

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/waterkant.py      (na gras.py, struiken.py en steigers/maak_steigers.py)
Op de plas loopt de beschoeiing over de lijnen "walbescherming" en "damwand" van de gemeentekaart (tools/omgeving/maak_bouwwerken.py). Alleen waar gras of bosgrond tot aan de rand komt:
niet bij steigers, kades, paden en het strand. Rij: [x, y, z, draai, breedte, hoogte]. Python/plas/waterkant.py zet ze neer.
Zet ook de losse boom op de landtong bij de Maasgroep goed: op de foto van Victor is dat een els met een donkere stam, geen berk.
"""
import json, os, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import shapely
from scipy.spatial import cKDTree

import glb
import raster as R
import soortkaart as K
from hoogte import Hoogte
from struiken import TONG, eiland

BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
N = 2400
STAP = 0.65                 # m tussen twee pollen
STEIGER = 2.0               # m vrij
SPRIETEN = 80
HAVEN = (-640.0, -545.0, -125.0, -15.0)      # het terrein van Maasgroep 18 en Stella Maris heeft zijn eigen kade: x van, x tot, z van, z tot
SLUIZEN = ((-839.8, 121.7), (-813.7, 133.5)), ((-3494.0, -370.1), (-3570.5, -325.1))      # as van de kolk: Kralingseverlaat en Bergsluis
LOSSE_BOOM = (-472.25, -54.75), [3.0, 0.62, 0.8]      # plek; els, hoogte en breedte


def graskaart():
    a = np.fromfile(os.path.join(BRON, 'graskaart.bin'), np.uint8).reshape(-1, 3)
    return np.repeat(a[:, 2], a[:, 0].astype(int) | a[:, 1].astype(int) << 8).reshape(N, N)


def golf(p):
    """Langzaam op en neer langs de oever, ongeveer -1 tot 1."""
    x, z = p[:, 0], p[:, 1]
    return 0.5 * np.sin(x * 0.31 + 2.0 * np.sin(z * 0.13)) + 0.5 * np.sin(z * 0.27 + x * 0.09 + 1.3)


def rand(H):
    """Punten op de beschoeiing, met de richting naar het water."""
    P, W = [], []
    for g, p in R.lees_bgt('scheiding_lijn', 0):
        if p.get('type') not in ('walbescherming', 'damwand'):
            continue
        for q in getattr(g, 'geoms', [g]):
            if q.geom_type != 'LineString' or q.length < STAP:
                continue
            d = np.arange(STAP / 2, q.length, STAP)
            a = shapely.get_coordinates(shapely.line_interpolate_point(q, d))[:, :2]
            b = shapely.get_coordinates(shapely.line_interpolate_point(q, np.maximum(d - 0.1, 0)))[:, :2]
            c = shapely.get_coordinates(shapely.line_interpolate_point(q, np.minimum(d + 0.1, q.length)))[:, :2]
            t = (c - b) / np.maximum(np.linalg.norm(c - b, axis=1), 1e-6)[:, None]
            n = np.column_stack([-t[:, 1], t[:, 0]])
            n *= np.where(H.sdf(a + n) > H.sdf(a - n), -1.0, 1.0)[:, None]
            P.append(a)
            W.append(n)
    P, W = np.concatenate(P), np.concatenate(W)
    goed = (np.abs(P).max(1) < 1190) & (np.abs(H.sdf(P)) < 2.2) & (H.sdf(P + W) < 0) & (H.sdf(P - W) > 0)
    return P[goed], W[goed]


def bij_sluis(P):
    uit = np.zeros(len(P), bool)
    for a, b in SLUIZEN:
        a, r = np.array(a), np.array(b) - a
        lang = np.hypot(*r)
        r /= lang
        langs, dwars = (P - a) @ r, (P - a) @ [-r[1], r[0]]
        uit |= (langs > -45) & (langs < lang + 45) & (np.abs(dwars) < 30)
    return uit


def rand_route():
    """Langs de vaarroute staan de planken als model in route_<n>.glb (oeverlijn.py): punten erop, richting naar het water en de hoogte van de bovenkant."""
    g = K.route()
    s, land = g.muren
    neem = (s[:, 4] == 0) & (s[:, 5] < K.peil(s[:, 0]) + 0.6)
    P, W, Y = [], [], []
    for (x0, z0, x1, z1, _, top, *_), n in zip(s[neem], land[neem]):
        lang = np.hypot(x1 - x0, z1 - z0)
        d = np.arange(STAP / 2, max(lang, STAP * 0.6), STAP) / lang
        P.append(np.column_stack([x0 + (x1 - x0) * d, z0 + (z1 - z0) * d]))
        W.append(np.tile(-n, (len(d), 1)))
        Y.append(np.full(len(d), top))
    P, W, Y = np.concatenate(P), np.concatenate(W), np.concatenate(Y)
    groen = np.any([np.isin(g.op(g.soort, *(P - W * d).T, 2), [K.NR[q] for q in ('gras', 'bosgrond', 'planten')]) for d in (0.6, 1.2)], 0)
    groen &= ~bij_sluis(P)      # daar maakt gereedschap/sluis de oever
    return P[groen], W[groen], np.maximum(np.minimum(g.land(*(P - W * 0.5).T), Y), K.peil(P[:, 0]) + 0.1)[groen]


def terug(r):
    """Hoe ver een pol achter de rand staat (m): meestal zo dat je de planken ziet (beschoeiing.py), soms hangt hij erover."""
    return 0.12 if r.random() < 0.22 else r.uniform(0.36, 0.50)


def kruiden(P, W, gras, H):
    """Hoge halmen en bloemen in groepjes net achter de rand, en verspreid over de landtong bij de Maasgroep waar niet gemaaid wordt: {soort: rijen}."""
    r, uit = np.random.default_rng(21), {}
    plek = [p - w * r.uniform(0.35, 1.5) + np.array([-w[1], w[0]]) * r.uniform(-0.3, 0.3)
            for p, w, g in zip(P, W, golf(P * 1.7)) for _ in range(3) if r.random() < (0.55 if g > 0.45 else 0.05)]
    plek += list(np.column_stack([r.uniform(TONG[0], TONG[1], 1500), r.uniform(TONG[2], TONG[3], 1500)]))
    plek = np.array(plek)
    i = (plek + N / 2).astype(int)
    plek = plek[(gras[i[:, 1], i[:, 0]] > 0) & (H.sdf(plek) > 0.25)]
    y, groep = Hoogte.op(H.land, plek)[0], golf(plek * 2.3 + 40)
    for p, h, g in zip(plek, y, groep):
        soort = 'gras' if r.random() < 0.62 else 'paars' if g > 0.4 else 'wit' if g > -0.3 else 'geel'
        maat = r.uniform(0.45, 0.85)
        uit.setdefault('hoog_' + soort, []).append([round(float(q), 2) for q in (p[0], h - 0.02, p[1], r.uniform(0, 360), maat, maat * r.uniform(0.85, 1.15))])
    return uit


def model():
    """Een strook van ongeveer een meter: sprieten die vanaf de kant omhoog komen en over het water buigen. +x is naar het water; de hoogte in de plant staat in uv.x."""
    r = np.random.default_rng(8)
    V, W, U, F = [], [], [], []
    for _ in range(SPRIETEN):
        voet = np.array([r.uniform(-0.45, 0.02), r.uniform(-0.5, 0.5)])
        hoog, ver, zak, breed = r.uniform(0.22, 0.62), r.uniform(0.25, 0.62), r.uniform(0.15, 0.75), r.uniform(0.006, 0.012)
        naar = np.array([1.0, r.normal(0, 0.45)])
        naar /= np.linalg.norm(naar)
        dwars, n0 = np.array([-naar[1], naar[0]]), len(V)
        for t in (0.0, 0.35, 0.7, 1.0):
            for kant in ((-1, 1) if t < 1 else (0,)):
                q = voet + naar * ver * t ** 1.5 + dwars * breed * kant * (1 - 0.4 * t)
                V.append((q[0], hoog * np.sin(min(t * 2.4, np.pi / 2)) - zak * max(t - 0.45, 0) ** 1.4 * 2.0, q[1]))
                n = np.array([naar[0] * 0.3, 1.0, naar[1] * 0.3])
                W.append(n / np.linalg.norm(n))
                U.append((0.15 + 0.75 * t, 0.0))
        F += [(n0, n0 + 1, n0 + 3), (n0, n0 + 3, n0 + 2), (n0 + 2, n0 + 3, n0 + 5), (n0 + 2, n0 + 5, n0 + 4), (n0 + 4, n0 + 5, n0 + 6)]
    return np.array(V), np.array(W), np.array(U), np.array(F)


def losse_boom():
    pad = os.path.join(BRON, 'scene.json')
    with open(pad, encoding='utf-8') as f:
        s = json.load(f)
    (x, z), (soort, hoog, breed) = LOSSE_BOOM
    raak = [t for t in s['bomen'] if abs(t[1] - x) < 0.6 and abs(t[3] - z) < 0.6]
    for t in raak:
        t[0], t[4], t[5] = soort, hoog, breed
    with open(pad, 'w', encoding='utf-8') as f:
        json.dump(s, f, separators=(',', ':'), ensure_ascii=False)
    return len(raak)


def main():
    H = Hoogte(shapely.box(-9999, -9999, -9998, -9998))
    P, W = rand(H)
    gras = graskaart()
    binnen = [((P - W * d) + N / 2).astype(int) for d in (0.6, 1.2)]
    groen = np.maximum(*[gras[q[:, 1], q[:, 0]] for q in binnen])
    steiger = np.concatenate([v for n in ('haven_0', 'haven_1', 'haven_2', 'steigers') for _, v, _ in glb.lees(os.path.join(BRON, n + '.glb'))])
    steiger = cKDTree(np.unique(steiger[(steiger[:, 1] > -0.5) & (steiger[:, 1] < 1.6)][:, [0, 2]].round(0), axis=0))
    haven = (P[:, 0] > HAVEN[0]) & (P[:, 0] < HAVEN[1]) & (P[:, 1] > HAVEN[2]) & (P[:, 1] < HAVEN[3])
    goed = (groen > 0) & ~haven & (steiger.query(P)[0] > STEIGER)
    P, W = P[goed], W[goed]
    r, g = np.random.default_rng(4), golf(P)
    y = Hoogte.op(H.land, P - W * 0.5)[0]
    draai = np.degrees(np.arctan2(-W[:, 1], W[:, 0]))
    uit = {'gras': [], 'riet': []}
    rij = lambda p, h, a, b, c: [round(float(q), 2) for q in (p[0], h, p[1], a, b, c)]
    op_eiland = eiland(P - W * 1.5) > 0
    for i in range(len(P)):
        if op_eiland[i] or r.random() < 0.92:      # het gras staat achter de dekplank en hangt er hier en daar overheen; op het eiland is het wilder
            ruig = 1.3 if op_eiland[i] else 1.0
            uit['gras'].append(rij(P[i] - W[i] * terug(r), min(y[i], 0.30) - 0.02, draai[i] + r.uniform(-12, 12), ruig * r.uniform(0.85, 1.2), ruig * (1.0 + 0.45 * g[i]) * r.uniform(0.75, 1.25)))
        if op_eiland[i] and g[i] < -0.25:      # riet in de bochten waar geen struik hangt
            for _ in range(3):
                q = P[i] + W[i] * r.uniform(0.15, 0.7) + np.array([-W[i][1], W[i][0]]) * r.uniform(-0.3, 0.3)
                uit['riet'].append(rij(q, -0.28, r.uniform(0, 360), 1.0, r.uniform(0.65, 1.0)))
    uit.update(kruiden(P, W, gras, H))
    PR, WR, YR = rand_route()
    neem = cKDTree(P).query(PR)[0] > 0.5
    PR, WR, YR = PR[neem], WR[neem], YR[neem]
    for p, w, h, a in zip(PR, WR, YR, golf(PR)):
        if r.random() < 0.90:
            uit['gras'].append(rij(p - w * terug(r), h - 0.02, np.degrees(np.arctan2(-w[1], w[0])) + r.uniform(-12, 12), r.uniform(0.85, 1.2), (1.0 + 0.45 * a) * r.uniform(0.75, 1.25)))
    print(len(PR), 'plekken langs de vaarroute, hoogte boven het water', np.percentile(YR - K.peil(PR[:, 0]), [0, 50, 100]).round(2))
    with open(os.path.join(BRON, 'waterkant.json'), 'w') as f:
        json.dump(uit, f, separators=(',', ':'))
    glb.schrijf(os.path.join(BRON, 'waterkant_gras.glb'), 'waterkant_gras', [('gras', *model())])
    print({k: len(v) for k, v in uit.items()}, len(model()[3]), 'driehoeken per pol;', losse_boom(), 'losse boom')


if __name__ == '__main__':
    main()
