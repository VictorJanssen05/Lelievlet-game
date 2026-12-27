"""De overkant bij Harderhaven: bos en land tot 7 km, zodat je over het Veluwemeer geen lege horizon ziet: Bron/harderhaven/bos.json en grond_ver.glb.

    PLEK=harderhaven VER_CACHE=<map> python3 unreal/gereedschap/grond/harderhaven_ver.py      (haalt de eerste keer ongeveer 200 MB op)
Plek en hoogte van de bomen: AHN op 2 m (CC0); wat een huis is, komt uit de BGT (CC0) en telt niet mee. Alleen wat je vanaf het water kunt zien.
De grens tussen land en water verder weg komt uit data/harderhaven/kaart.json ("ver"). Rij in bos.json: zoals in bos.py. Draai dit na export.gd en groen_buiten.py.
"""
import base64, concurrent.futures as cf, json, os, sys, urllib.parse
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import tifffile
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import bos, glb, soortkaart
from achterland import OOG, SPEELT, Zicht
from ophalen import haal
from soortkaart import BRON, DATA

CACHE = os.environ.get('VER_CACHE', os.path.join(HIER, 'cache_harderhaven_ver'))      # niet in git
RD = 'http://www.opengis.net/def/crs/EPSG/0/28992'
OX, OY, PEIL_NAP = 170880, 486470, -0.2      # zie tools/omgeving/plek.py
HALF, T, STAP = 7000, 1000, 2                # m: tot hoe ver, kant van een tegel, vakje van de hoogtekaart
N = 2 * HALF // STAP
KUST = 1300.0                                # m: zo diep vanaf het water zoeken we bomen
VANAF = 25.0                                 # m van het water; dichterbij staan de bomen van scene.json en de struiken
LAND, LAND_VAN, LAND_STAP = 9000, 2000, 50   # m: tot hoe ver er land ligt, vanaf waar (daarvoor ligt grond.glb), en de maat van een vakje


def cel(p, per=1):
    q = np.clip(((np.asarray(p) + HALF) / (STAP * per)).astype(int), 0, N // per - 1)
    return q[..., 1], q[..., 0]


def land_ver():
    """sdf van het verre land (m, boven 0 is land) als functie van x en z."""
    with open(os.path.join(DATA, 'harderhaven', 'kaart.json')) as f:
        v = json.load(f)['ver']
    a = np.frombuffer(base64.b64decode(v['sdf']), 'i1').reshape(v['n'], v['n']).astype(np.float32) * v['stap']
    return lambda x, z: nd.map_coordinates(a, [(np.asarray(z) + v['half']) / (2 * v['half']) * v['n'] - 0.5, (np.asarray(x) + v['half']) / (2 * v['half']) * v['n'] - 0.5], order=1, mode='nearest')


def tegels(sdf):
    uit = []
    for x in range(-HALF, HALF, T):
        for z in range(-HALF, HALF, T):
            g = np.arange(50, T, 100)
            s = sdf(*np.meshgrid(x + g, z + g))
            if ((s > -200) & (s < KUST)).any() or max(abs(x + T / 2), abs(z + T / 2)) < 2000:
                uit.append((x, z))
    return uit


def hoogte(w):
    soort, x, z = w
    a, d = OX + x, OY - z
    return haal('https://service.pdok.nl/rws/ahn/wcs/v1_0?service=WCS&version=2.0.1&request=GetCoverage&coverageId=%s_05m&format=image/tiff'
                '&subset=x(%d,%d)&subset=y(%d,%d)&scalefactor=%.2f' % (soort, a, a + T, d - T, d, 0.5 / STAP), os.path.join(CACHE, soort, '%d_%d.tif' % (x, z)))


def raster(soort, lijst):
    uit = np.full((N, N), np.nan, np.float32)
    with cf.ThreadPoolExecutor(6) as ex:
        for (x, z), pad in zip(lijst, ex.map(hoogte, [(soort, *q) for q in lijst])):
            t = tifffile.imread(pad).astype(np.float32)
            t[np.abs(t) > 1e4] = np.nan
            j, i, m = (z + HALF) // STAP, (x + HALF) // STAP, T // STAP
            uit[j:j + m, i:i + m] = t[:m, :m] - PEIL_NAP
    return uit


def panden(t):
    x, z = t
    a, d, uit, n = OX + x, OY - z, [], 0
    url = 'https://api.pdok.nl/lv/bgt/ogc/v1/collections/pand/items?' + urllib.parse.urlencode(
        {'f': 'json', 'limit': 1000, 'crs': RD, 'bbox-crs': RD, 'bbox': '%d,%d,%d,%d' % (a, d - T, a + T, d)})
    while url:
        with open(haal(url, os.path.join(CACHE, 'pand', '%d_%d_%d.json' % (x, z, n))), encoding='utf8') as f:
            q = json.load(f)
        uit += [p['geometry'] for p in q.get('features', [])]
        url, n = next((l['href'] for l in q.get('links', []) if l['rel'] == 'next'), None), n + 1
    return uit


def huizen(lijst):
    im = Image.new('L', (N, N), 0)
    d = ImageDraw.Draw(im)
    with cf.ThreadPoolExecutor(6) as ex:
        for g in (g for q in ex.map(panden, lijst) for g in q):
            for v in (g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]):
                if g['type'] in ('Polygon', 'MultiPolygon'):
                    d.polygon([((p[0] - OX + HALF) / STAP, (OY - p[1] + HALF) / STAP) for p in v[0]], fill=1)
    return nd.binary_dilation(np.asarray(im) > 0, iterations=2)


def bomen(toeval, hoog, grond, zicht, sdf, g):
    p, h = bos.toppen(hoog)
    p = (p + bos.HALF) * STAP - HALF
    dicht = (np.abs(p) < 1199).all(1)
    s = sdf(p[:, 0], p[:, 1])
    s[dicht] = g.water[tuple((p[dicht][:, ::-1] + 1200).astype(int).T)]
    with open(os.path.join(BRON, 'harderhaven', 'scene.json')) as f:
        al = cKDTree(np.array([(t[1], t[3]) for t in json.load(f)['bomen']]))
    ver = np.abs(p).max(1)
    kans = np.clip(2600.0 / np.hypot(*p.T), 0.35, 1.0)      # ver weg zie je de losse bomen niet meer
    goed = (s > VANAF) & (h > 4.5) & (al.query(p)[0] > 5.0) & (toeval.random(len(p)) < kans)
    p, h, ver = p[goed], h[goed], ver[goed]
    y = grond[cel(p)]
    ziet = zicht.ziet(p, y + h, 12.0)
    print(len(p), 'bomen,', ziet.sum(), 'te zien vanaf het water, voorbij 2 km:', (ver[ziet] > 2000).sum())
    p, h, y = p[ziet], h[ziet], y[ziet]
    k = bos.kies(toeval, p, h)
    dik = 1.0 + 0.5 * np.clip((np.hypot(*p.T) - 1500) / 3000, 0, 1)      # minder bomen, dus bredere kronen
    return [[int(a[0])] + [round(float(q), 2) for q in (x, b - 0.2, z, a[1], a[2] * w, toeval.uniform(0, 360))] for (x, z), b, a, w in zip(p, y, k, dik)]


def verre_grond(grond, sdf):
    """Vakken van LAND_STAP m rond grond.glb; onder water loopt het land weg, dan vormt de oever zich vanzelf."""
    g = np.arange(-LAND, LAND + 1, LAND_STAP)
    x, z = np.meshgrid(g, g)
    binnen = np.maximum(np.abs(x), np.abs(z)) < HALF
    glad = nd.gaussian_filter(grond, 3)
    s = sdf(x, z)
    h = np.where(binnen, glad[cel(np.stack([x, z], -1))], 1.2)
    h = np.where(s < 12, np.minimum(h, s * 0.04), np.maximum(h, 0.45)) - 0.12
    n = len(g)
    nr = np.arange(n * n).reshape(n, n)
    mid = (g[:-1] + g[1:]) / 2
    mx, mz = np.meshgrid(mid, mid)
    droog = np.maximum.reduce([h[:-1, :-1], h[1:, :-1], h[:-1, 1:], h[1:, 1:]]) > -0.1
    wel = droog & (np.maximum(np.abs(mx), np.abs(mz)) > LAND_VAN)
    a, b, c, d = nr[:-1, :-1][wel], nr[1:, :-1][wel], nr[1:, 1:][wel], nr[:-1, 1:][wel]
    F = np.concatenate([np.column_stack([a, b, c]), np.column_stack([a, c, d])])
    dz, dx = np.gradient(h, LAND_STAP)
    V = np.column_stack([x.ravel(), h.ravel(), z.ravel()])
    W = np.column_stack([-dx.ravel(), np.ones(n * n), -dz.ravel()])
    W /= np.linalg.norm(W, axis=1)[:, None]
    op, F = np.unique(F, return_inverse=True)
    F = F.reshape(-1, 3)
    glb.schrijf(os.path.join(BRON, 'harderhaven', 'grond_ver.glb'), 'grond_ver', [('verre_grond', V[op], W[op], V[op][:, [0, 2]] / 100.0, F)])
    print('ver land:', len(F), 'driehoeken')


def main():
    toeval = np.random.default_rng(29)
    g, sdf = soortkaart.harderhaven(), land_ver()
    lijst = tegels(sdf)
    print(len(lijst), 'tegels', flush=True)
    dsm, dtm = raster('dsm', lijst), raster('dtm', lijst)
    gat = np.isnan(dtm)
    grond = dtm[tuple(nd.distance_transform_edt(gat, return_distances=False, return_indices=True))]
    grond = np.where(gat, nd.gaussian_filter(grond, 4), grond)
    huis = huizen(lijst)
    hoog = np.nan_to_num(dsm - grond, nan=0.0)
    groen = np.where(huis | (hoog > 36) | (hoog < 0), 0, hoog)
    dak = np.where(huis, np.nan_to_num(dsm, nan=0.0), grond + groen * SPEELT)
    dak = np.where(gat & np.isnan(dsm), 0.0, dak)
    z, x = np.nonzero(g.water[::130, ::130] < -8.0)
    p = np.column_stack([x, z]) * 130.0 - 1200 + 0.5
    zicht = Zicht(dak.reshape(N // 2, 2, N // 2, 2).max((1, 3)), p, np.full(len(p), OOG), 1440, 8.0, HALF * 1.2, lambda q, _: cel(q, 2))
    print(len(p), 'plekken op het water', flush=True)
    rijen = bomen(toeval, groen, grond, zicht, sdf, g)
    with open(os.path.join(BRON, 'harderhaven', 'bos.json'), 'w') as f:
        json.dump(rijen, f, separators=(',', ':'))
    verre_grond(grond, sdf)


if __name__ == '__main__':
    main()
