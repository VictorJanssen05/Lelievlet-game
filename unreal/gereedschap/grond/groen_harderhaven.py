"""Wat er in Harderhaven echt groeit, uit de hoogtemeting (AHN, CC0): struiken en wilgen aan het water en op de dijken, waar de kaart alleen gras of steen noemt.

    GROEN_CACHE=<map> python3 unreal/gereedschap/grond/groen_harderhaven.py kaart      (maakt Bron/harderhaven/groenhoogte.png; alleen als de meting verandert)
    python3 unreal/gereedschap/grond/groen_harderhaven.py                              (vult Bron/harderhaven/struiken.json aan; na groen_buiten.py)
groenhoogte.png: hoogte van het groen in dm, 1 vakje per m. soortkaart.py gebruikt hem ook, met wal_harderhaven.begroeid().
"""
import concurrent.futures as cf
import os, sys, urllib.parse
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import soortkaart as K
from groen_buiten import HUIS, SCHOOL, STEIGER, bouwsels, gevels, lees, nabij, schrijf
from groen_gemeten import HOOG, LAAG, RUW, plant
from ophalen import haal
from wal_harderhaven import GROEN

CACHE = os.environ.get('GROEN_CACHE', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cache_groen_harderhaven'))      # niet in git
OX, OY, HALF, T = 170880, 486470, 1200, 400      # zie tools/omgeving/plek.py; m per tegel
VER, BINNEN = 30.0, 9.0                          # m van het water: verder weg zie je het niet, en in dicht bos al eerder niet meer
SOORTEN = ('gras', 'bosgrond', 'planten', 'plein', 'zand', 'pad')


def tegel(w):
    import tifffile
    soort, x, z = w
    url = 'https://service.pdok.nl/rws/ahn/wcs/v1_0?service=WCS&version=2.0.1&request=GetCoverage&coverageId=%s_05m&format=image/tiff' % soort
    vak = '&subset=x(%d,%d)&subset=y(%d,%d)&scalefactor=0.5' % (OX + x, OX + x + T, OY - z - T, OY - z)
    a = tifffile.imread(haal(url + vak, os.path.join(CACHE, soort, '%d_%d.tif' % (x, z)))).astype(np.float32)[:T, :T]
    return np.where(np.abs(a) > 1e3, np.nan, a)


def raster(soort):
    vakken = range(-HALF, HALF, T)
    with cf.ThreadPoolExecutor(6) as ex:
        a = list(ex.map(tegel, [(soort, x, z) for z in vakken for x in vakken]))
    n = len(vakken)
    return np.block([a[i * n:(i + 1) * n] for i in range(n)])


def kaart():
    grond, top = raster('dtm'), raster('dsm')
    leeg = np.isnan(grond)
    grond = grond[tuple(nd.distance_transform_edt(leeg, return_indices=True)[1])]      # onder dicht groen en in het water mist de grond
    hoog = np.where(np.isnan(top), 0.0, np.clip(top - grond, 0, 25))
    ruw = nd.median_filter(np.abs(hoog - nd.uniform_filter(hoog, 3)), 3)
    vloer = nd.binary_dilation(K.harderhaven().soort == K.NR['vloer'], iterations=5)[::2, ::2]
    groen = np.where((ruw > RUW) & ~vloer & (nd.uniform_filter((hoog > 0.6).astype(np.float32), 3) > 0.6), nd.median_filter(hoog, 3), 0.0)
    Image.fromarray(np.round(groen * 10).astype(np.uint8)).save(GROEN, optimize=True)
    print('groen hoger dan 1 m:', int((groen > 1).sum()), 'm2,', os.path.getsize(GROEN) // 1024, 'kB')


def main():
    r, g = np.random.default_rng(51), K.harderhaven()
    hoog = np.asarray(Image.open(GROEN)) / 10.0
    z, x = np.nonzero((g.water > 0.8) & (g.water < VER) & (hoog > LAAG))
    x, z, h = x + g.x0 + r.uniform(0, 1, len(x)), z + g.z0 + r.uniform(0, 1, len(z)), hoog[z, x]
    goed = np.isin(g.op(g.soort, x, z, 2), [K.NR[n] for n in SOORTEN]) & ~((x > SCHOOL[0]) & (x < SCHOOL[1]) & (z > SCHOOL[2]) & (z < SCHOOL[3]))
    x, z, h = x[goed], z[goed], np.minimum(h[goed], HOOG)      # onder een hoge boom hoort hier ook struikgewas
    al = lees('harderhaven/struiken.json')
    bomen = np.array([(t[1], t[3]) for t in lees('harderhaven/scene.json')['bomen']])
    vast = bouwsels(['harderhaven/' + q for q in ('haven', 'steigers', 'jachtboten', 'haven_boten', 'zeilschool')])
    h = np.where(nabij(gevels('harderhaven/stad_*.glb'), x, z, HUIS), np.minimum(h, 2.6), h)      # bij de huizen geen wilgen voor de gevels
    boom, p = cKDTree(bomen), np.column_stack([x, z])
    goed = (g.op(g.water, x, z, 1) < BINNEN) | (boom.query_ball_point(p, 12.0, return_length=True) < 5)
    goed &= (boom.query(p)[0] > np.clip(0.45 * h, 1.5, 3.0)) & ~nabij(vast, x, z, STEIGER)
    rijen = plant(r, g, al, x[goed], z[goed], h[goed])
    schrijf('harderhaven/struiken.json', al + rijen)
    print(len(al), 'stonden er al,', len(rijen), 'erbij uit de hoogtemeting')


if __name__ == '__main__':
    kaart() if 'kaart' in sys.argv else main()
