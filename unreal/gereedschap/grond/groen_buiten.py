"""Gras en struiken langs de vaarroute en in Harderhaven, op de plekken van de gemeentekaart (soortkaart.py).

    python3 unreal/gereedschap/grond/groen_buiten.py
Maakt Bron/grasstrook.bin (gras langs de route, per vak van 40 m met de hoogte van de grond; zeilkern/wal/groei.cpp leest hem), Bron/harderhaven/graskaart.bin
(zoals gras.py), Bron/struiken_route.json en Bron/harderhaven/struiken.json (zoals struiken.py). Draai dit na export.gd.
"""
import glob, json, os, struct
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import glb
import soortkaart as K
from gras import BOOM, BOS, GEMAAID, KANT, STRUIK, pak
from soortkaart import BRON, NR
from struiken import OPEN, SOORTEN, kronen, vlekken
from waterkant import bij_sluis

VER, VER_BOS, DUN = 45.0, 16.0, 20.0      # m van het water: gras, hoog gras onder struiken, en vanaf waar het dunner staat
STRUIK_VER = 22.0                         # m van het water
STEIGER = 3.0                             # m vrij rond steigers, palen en muren
HUIS = 28.0                               # m: zo dicht bij een huis geen wilgen tot in het water, daar kijk je vanaf de boot tegen de gevels aan
M = 40                                    # m, een vak van WEI in groei.cpp


def lees(naam):
    with open(os.path.join(BRON, naam)) as f:
        return json.load(f)


def bouwsels(namen, onder=3.0):
    """Punten van steigers, kades en palen vlak boven het water."""
    p = [v for n in namen for _, v, _ in glb.lees(os.path.join(BRON, n + '.glb'))]
    p = np.concatenate(p)
    return np.unique(p[(p[:, 1] > -0.5) & (p[:, 1] < onder)][:, [0, 2]].round(0), axis=0)


def gevels(patroon):
    """Hoekpunten van de huizen: het onderdeel gevel van de stadsdelen."""
    paden = sorted(glob.glob(os.path.join(BRON, patroon)))
    p = np.concatenate([v[:, [0, 2]] for q in paden for n, v, _ in glb.lees(q) if n == 'gevel'])
    return np.unique(p.round(0), axis=0)


def rooster(g, stap=1.0):
    n, m = g.water.shape
    x, z = np.arange(0, m, stap) + g.x0 + stap / 2, np.arange(0, n, stap) + g.z0 + stap / 2
    return np.meshgrid(x, z)


def nabij(punten, x, z, straal):
    d, _ = cKDTree(punten).query(np.stack([x, z], -1), distance_upper_bound=straal)
    return d < straal


def gras(g, bomen, vast):
    """Hoogte van het gras per m2 (m), 0 is geen gras."""
    deel = lambda namen: np.isin(g.soort, [NR[n] for n in namen]).reshape(g.water.shape[0], 2, -1, 2).mean((1, 3))
    x, z = rooster(g)
    s = g.water
    dichtbij = (s > 0.05) & (s < VER)
    veld, bos = deel(('gras',)) > 0.7, deel(('bosgrond', 'planten')) > 0.6
    h = np.zeros(s.shape, np.float32)
    h[veld & dichtbij] = GEMAAID
    rand = nd.binary_dilation(bos, iterations=2)
    boom = np.zeros(s.shape, bool)
    boom[dichtbij] = nabij(bomen, x[dichtbij], z[dichtbij], 1.3)
    los = np.ones(s.shape, bool)
    los[dichtbij] = ~nabij(vast, x[dichtbij], z[dichtbij], 1.2)
    for waar, hoog in ((boom, BOOM), (s < 2.0, KANT), (rand, STRUIK)):
        h = np.where((h > 0) & waar, np.maximum(h, hoog), h)
    h[(s > DUN) & (np.random.default_rng(5).random(s.shape) < 0.5)] = 0
    h[bos & (s > 0.05) & (s < VER_BOS)] = BOS
    h[~los] = 0
    return h


def zonder_kade(g, h):
    """Bij de Bergsluis ligt aan het water een kade: het gras daaronder hing er als een gordijn uit. Alleen voor de route, Harderhaven heeft andere coordinaten."""
    x, z = rooster(g)
    kade = np.nonzero((h > 0) & (g.water < 2.6))
    weg = bij_sluis(np.column_stack([x[kade], z[kade]]))
    h[kade[0][weg], kade[1][weg]] = 0
    return h


def struiken(g, bomen, vast, zaad, ruim=1.0):
    """Waar plantsoen of bosgrond op de kaart staat: vooraan breed en laag, naar achteren hoger, in golven zodat het geen heg wordt. ruim: keer zo ver uit elkaar."""
    r = np.random.default_rng(zaad)
    rijen = []
    for maat, van, tot in ((1.8, 0.5, 5.0), (3.2, 5.0, STRUIK_VER)):
        maat *= ruim
        x, z = rooster(g, maat)
        x, z = (q.ravel() + r.uniform(-0.4, 0.4, q.size) * maat for q in (x, z))
        s = g.op(g.water, x, z, 1)
        goed = (s > van) & (s < tot) & np.isin(g.op(g.soort, x, z, 2), [NR['bosgrond'], NR['planten']])
        x, z = x[goed], z[goed]
        goed = ~nabij(vast, x, z, STEIGER) & ~nabij(bomen, x, z, 1.5)
        x, z = x[goed], z[goed]
        golf = np.sin(x * 0.11 + 2.0 * np.sin(z * 0.07)) * 0.5 + np.sin(z * 0.13 + 1.3) * 0.5
        hoog = np.clip((1.3 if tot < 6 else 2.2) + 0.9 * golf, 0.8, 4.0) * r.uniform(0.75, 1.25, len(x))
        y = g.land(x, z)
        for a, b, c, h in zip(x, y, z, hoog):
            nr, echt = (6, 4.2) if r.random() < 0.6 else (7, 5.1)
            if tot > 6 and r.random() < 0.12:      # hier en daar een jonge els of wilg erboven uit
                nr, echt = [(q[0], q[1]) for q in SOORTEN[:2]][r.integers(2)]
                h *= 2.2
            f = h / echt
            rijen.append([nr] + [round(float(q), 2) for q in (a, b - 0.1, c, f, min(f * r.uniform(1.0, 1.4), 1.3), r.uniform(0, 360))])
    return rijen


def wilgen(g, vast, huizen, zaad):
    """Volle wilgen en elzen tot in het water, zoals langs de plas: in groepen, met stukken lager struikgewas ertussen. Bij huizen niet."""
    r = np.random.default_rng(zaad)
    x, z = (q.ravel() + r.uniform(-0.4, 0.4, q.size) for q in rooster(g))
    s = g.op(g.water, x, z, 1)
    golf = np.sin(x * 0.045 + 1.7 * np.sin(z * 0.03)) * 0.5 + np.sin(z * 0.06 + x * 0.02) * 0.5
    goed = (s > 1.6) & (s < 7.0) & (golf > -0.1) & np.isin(g.op(g.soort, x, z, 2), [NR['bosgrond'], NR['planten']])
    x, z, s, golf = (q[goed] for q in (x, z, s, golf))
    groepje = vlekken(np.column_stack([x, z]))      # dezelfde gaten als langs de plas, anders wordt een lange groep een muur
    goed = ~nabij(vast, x, z, STEIGER + 1.5) & ~nabij(huizen, x, z, HUIS) & (groepje > OPEN)
    x, z, s, golf, groepje = (q[goed] for q in (x, z, s, golf, groepje))
    h = (3.4 + 3.6 * golf + r.uniform(0, 1.2, len(x))) * np.interp(groepje, (OPEN, 0.6), (0.65, 1.1))
    return kronen(r, np.column_stack([x, z]), s, h, g.land(x, z), np.zeros(len(x), bool))


def strook(g, h):
    """Alleen vakken met gras, voorbij de kaart van de plas (x < -1200)."""
    kop, gr = [], []
    n = 0
    for j in range(g.z0 // M, (g.z0 + h.shape[0]) // M + 1):
        for i in range(g.x0 // M, -1200 // M):
            x, z = i * M - g.x0, j * M - g.z0
            if x < 0 or z < 0:
                continue
            q = h[z:z + M, x:x + M]
            if q.shape != (M, M) or not q.any():
                continue
            a, b = np.meshgrid(np.arange(M // 2 + 1) * 2.0 + i * M, np.arange(M // 2 + 1) * 2.0 + j * M)
            kop.append(struct.pack('<hh', i, j) + np.round(g.land(a, b) * 100).astype('<i2').tobytes())
            gr.append(np.round(q * 50).astype(np.uint8))
            n += 1
    return struct.pack('<i', n) + b''.join(kop) + pak(np.stack(gr)), n


def schrijf(naam, rijen):
    with open(os.path.join(BRON, naam), 'w') as f:
        json.dump(rijen, f, separators=(',', ':'))


def main():
    g = K.route()
    bomen = np.array([(t[1], t[3]) for t in lees('scene.json')['route_bomen']])
    vast = bouwsels(('route_sluis',), 4.0)
    b, n = strook(g, zonder_kade(g, gras(g, bomen, vast)))
    with open(os.path.join(BRON, 'grasstrook.bin'), 'wb') as f:
        f.write(b)
    r = struiken(g, bomen, vast, 11) + wilgen(g, vast, gevels('route_*.glb'), 21)
    schrijf('struiken_route.json', r)
    print('route:', n, 'vakken gras,', len(b) // 1024, 'kB,', len(r), 'struiken')
    g = K.harderhaven()
    bomen = np.array([(t[1], t[3]) for t in lees('harderhaven/scene.json')['bomen']])
    vast = bouwsels(['harderhaven/' + q for q in ('haven', 'steigers', 'jachtboten', 'haven_boten')])
    h = gras(g, bomen, vast)
    with open(os.path.join(BRON, 'harderhaven', 'graskaart.bin'), 'wb') as f:
        n = f.write(pak(np.round(h * 50).astype(np.uint8)))
    r = struiken(g, bomen, vast, 12, 1.6) + wilgen(g, vast, gevels('harderhaven/stad_*.glb'), 22)
    schrijf('harderhaven/struiken.json', r)
    print('Harderhaven:', int((h > 0).sum()), 'm2 gras,', n // 1024, 'kB,', len(r), 'struiken')


if __name__ == '__main__':
    main()
