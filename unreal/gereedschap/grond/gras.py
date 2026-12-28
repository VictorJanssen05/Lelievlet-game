"""Maakt Bron/graskaart.bin (hoe hoog het gras is, per m2) en Bron/groei_weide.glb en groei_kort*.glb (een pol van 1 m2 met losse sprieten; kort is waar gemaaid wordt) en groei_gazon.glb (vlak om je heen).

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/gras.py
Dit is het gras dat je vanaf de boot ziet, tot VER m van het water. Gemaaid op de velden, hoger langs de waterkant, onder bomen en tegen struiken:
zo lopen gras, struiken en oever in elkaar over. Geen gras op paden, wegen en zand, en geen hoge rand bij steigers.
Kaart: 2400 x 2400 vakjes van -1200 tot 1200, hoogte per 2 cm, gelijke waarden als aantal (u16) en waarde (u8). zeilkern/wal/groei.cpp leest hem.
"""
import json, os, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
import shapely

import glb
import plek
import raster as R
from haven_nat import NAT
from hoogte import Hoogte
from masker import _bos, _pad, _zand
from struiken import TONG
from vlakken import LAGEN, ZACHT

BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
N = 2400
VER, VER_BOS, DUN = 40.0, 14.0, 18.0      # m van het water
GEMAAID, BOOM, KANT, STRUIK, BOS = 0.16, 0.28, 0.42, 0.38, 0.48      # m
SPRIETEN = 170
KORT = 900      # sprieten per pol gemaaid gras, elk een driehoek
DICHT = 1700      # hetzelfde, vlak om je heen (groei_gazon.glb)
KORTE = ('kort', 'kort_b', 'kort_c')      # drie verschillende pollen door elkaar
GAZON = 0.12      # m
RUIG = 0.40      # m: op de landtong bij de Maasgroep wordt niet gemaaid (foto van Victor)


def vlak(kies, lagen, per_m=4):
    """Welk deel van elke m2 zo is, 0 tot 1."""
    im = Image.new('L', (N * per_m, N * per_m), 0)
    for laag in lagen:
        R.teken(im, [g for g, p in R.lees_bgt(laag, 0) if kies(laag, p)], 1, plek.GROND, per_m)
    return np.asarray(im, np.float32).reshape(N, per_m, N, per_m).mean((1, 3))


def bij(punten, midden, straal):
    d, _ = cKDTree(punten).query(midden, distance_upper_bound=straal)
    return (d < straal).reshape(N, N)


def kaart():
    g = np.arange(N) + 0.5 - 1200
    m = np.stack(np.meshgrid(g, g), -1).reshape(-1, 2)
    s = Hoogte(shapely.box(-9999, -9999, -9998, -9998)).sdf(m).reshape(N, N)
    grond = ('begroeidterreindeel', 'onbegroeidterreindeel', 'ondersteunendwegdeel')
    bos = vlak(_bos, grond) > 0.5
    zand = vlak(_zand, grond + ('wegdeel',)) > 0
    # overal waar de grond als gras getekend is (vlakken.py), ook op erven en slootkanten: anders zie je daar een kaal groen vlak
    gras = vlak(lambda q, p: LAGEN[q](p) == ZACHT and not (_bos(q, p) or _pad(q, p) or _zand(q, p)), [q for q in LAGEN if q not in ('pand', 'waterdeel')])
    gras = (gras > 0.8) | ((gras > 0.4) & (s < 1.5))      # aan de waterkant tot op de rand
    dicht = (vlak(lambda q, p: q == 'pand' or LAGEN[q](p) != ZACHT, [q for q in LAGEN if q != 'waterdeel']) > 0.05) | (vlak(_pad, grond) > 0.05) | zand
    with open(os.path.join(BRON, 'scene.json')) as f:
        bomen = np.array([(t[1], t[3]) for t in json.load(f)['bomen']])
    steiger = np.concatenate([v for n in ('haven_0', 'haven_1', 'haven_2', 'steigers') for _, v, _ in glb.lees(os.path.join(BRON, n + '.glb'))])
    steiger = np.unique(steiger[(steiger[:, 1] > -0.5) & (steiger[:, 1] < 1.6)][:, [0, 2]].round(0), axis=0)
    kaal = bij(steiger, m, 4.0) | nd.binary_dilation(zand, iterations=6)
    h = np.zeros((N, N), np.float32)
    h[gras & (s < VER)] = GEMAAID
    for waar, hoog in ((bij(bomen, m, 1.3), BOOM), ((s < 1.7) & ~kaal, KANT), (nd.binary_dilation(bos, iterations=2) & ~kaal, STRUIK)):
        h = np.where((h > 0) & waar, np.maximum(h, hoog), h)
    x, z = m[:, 0].reshape(N, N), m[:, 1].reshape(N, N)
    tong = (x > TONG[0]) & (x < TONG[1]) & (z > TONG[2]) & (z < TONG[3])
    h = np.where((h > 0) & tong, np.where(s < 2.5, RUIG * 1.35, RUIG), h)
    h[(s > DUN) & (np.add.outer(np.arange(N), np.arange(N)) % 2 == 0)] = 0      # verder naar achteren om en om: zo zijn er geen gaten
    h[bos & (s < VER_BOS)] = BOS
    h[dicht | (s < 0.05) | bij(steiger, m, 1.0) | shapely.intersects_xy(NAT.buffer(0.7), m[:, 0], m[:, 1]).reshape(N, N)] = 0
    return h


def pak(a):
    """Achter elkaar gelijke waarden als aantal (u16) en waarde (u8)."""
    a = a.ravel()
    begin = np.flatnonzero(np.r_[True, a[1:] != a[:-1]])
    lang = np.diff(np.r_[begin, len(a)])
    uit = bytearray()
    for w, n in zip(a[begin].tolist(), lang.tolist()):
        while n:
            k = min(n, 65535)
            uit += k.to_bytes(2, 'little') + bytes([w])
            n -= k
    return bytes(uit)


def pol():
    """Sprieten van 1 m hoog (het spel maakt ze korter), elk drie knikken en een punt. De hoogte in de plant staat in uv.x."""
    r = np.random.default_rng(3)
    V, W, U, F = [], [], [], []
    for _ in range(SPRIETEN):
        voet, hoek, naar = r.uniform(-0.56, 0.56, 2), r.uniform(0, np.pi), r.uniform(0, 2 * np.pi)
        lang, breed, buig = r.uniform(0.35, 1.0) ** 1.3, r.uniform(0.007, 0.015), r.uniform(0.08, 0.45)
        dwars, weg = np.array([np.cos(hoek), np.sin(hoek)]), np.array([np.cos(naar), np.sin(naar)])
        n0 = len(V)
        for t in (0.0, 0.5, 1.0):
            for kant in ((-1, 1) if t < 1 else (0,)):
                p = voet + dwars * breed * kant * (1 - 0.35 * t) + weg * buig * t * t
                V.append((p[0], lang * t * (1 - 0.12 * t), p[1]))
                n = np.array([weg[0] * 0.25, 1.0, weg[1] * 0.25])      # naar boven, dan vangt een spriet evenveel licht als de grond
                W.append(n / np.linalg.norm(n))
                U.append((lang * t, 0.0))
        F += [(n0, n0 + 1, n0 + 3), (n0, n0 + 3, n0 + 2), (n0 + 2, n0 + 3, n0 + 4)]
    return np.array(V), np.array(W), np.array(U), np.array(F)


def kort(zaad, KORT=KORT):
    """Gemaaid gras: korte sprieten die bijna recht staan, in plukjes. Een pol loopt naar buiten uit en valt over zijn buren heen, dus er is geen rand of rij te zien."""
    r = np.random.default_rng(zaad)
    pluk = r.normal(0, 0.42, (KORT // 9, 2))
    voet = np.concatenate([pluk[r.integers(0, len(pluk), KORT // 2)] + r.normal(0, 0.07, (KORT // 2, 2)), r.normal(0, 0.52, (KORT - KORT // 2, 2))])
    voet *= np.minimum(1.0, 1.25 / np.maximum(np.hypot(*voet.T), 0.01))[:, None]
    n = len(voet)
    a = r.uniform(0, 2 * np.pi, (2, n))
    dwars, weg = (np.column_stack([np.cos(q), np.sin(q)]) for q in a)
    lang = r.beta(2.2, 2.0, n) * 0.75 + 0.25
    breed, buig = r.uniform(0.004, 0.009, n), np.abs(r.normal(0, 0.035, n)) + 0.005
    V = np.zeros((n, 3, 3))
    for k, p in enumerate((voet - dwars * breed[:, None], voet + dwars * breed[:, None], voet + weg * buig[:, None])):
        V[:, k, 0], V[:, k, 2] = p.T
    V[:, 2, 1] = lang
    W = np.repeat(np.column_stack([weg[:, 0] * 0.25, np.ones(n), weg[:, 1] * 0.25]), 3, axis=0)
    U = np.column_stack([V[:, :, 1].ravel(), np.repeat(r.random(n), 3)])      # uv.y: elke spriet een eigen kleur
    return V.reshape(-1, 3), W / np.linalg.norm(W, axis=1, keepdims=True), U, np.arange(3 * n).reshape(-1, 3)


def main():
    h = kaart()
    with open(os.path.join(BRON, 'graskaart.bin'), 'wb') as f:
        n = f.write(pak(np.round(h * 50).astype(np.uint8)))
    print('m2 per hoogte', {round(float(q), 2): int((h == q).sum()) for q in np.unique(h)}, n // 1024, 'kB')
    print(glb.schrijf(os.path.join(BRON, 'groei_weide.glb'), 'groei_weide', [('gras', *pol())]) // 1024, 'kB pol')
    for i, naam in enumerate(KORTE):
        print(glb.schrijf(os.path.join(BRON, 'groei_%s.glb' % naam), 'groei_' + naam, [('gras', *kort(4 + i))]) // 1024, 'kB', naam)
    v, n, uv, f = kort(9, DICHT)      # dit model komt in de plaats van dat van export.gd; het is al zo laag als in het echt
    print(glb.schrijf(os.path.join(BRON, 'groei_gazon.glb'), 'groei_gazon', [('gras', v * [1, GAZON, 1], n, uv, f)]) // 1024, 'kB gazon')


if __name__ == '__main__':
    main()
