"""Wat er langs de oever groeit -> data/harderhaven/oever.png (zelfde vorm als tools/omgeving/maak_oever.py).

Riet is op de luchtfoto (PDOK, vroeg voorjaar) strogeel. Hier is het niet met de hand ingetekend: per meter oever telt dit
script hoeveel strogeel er rond de waterlijn ligt, en neemt het de rietlanden uit de BGT over. Kades, damwanden, stranden en
steigers krijgen niets. `python3 maak_oever.py proef` schrijft de uitkomst over de foto heen in de cache."""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from shapely.geometry import LineString
from shapely.ops import unary_union
from shapely import points
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'omgeving'))
import plek, raster as R

NIETS, GRAS, RUIG, RIET, BOS = range(5)
H = plek.GROND
PER_M = 2
# van, tot (spelassen), breedte (m): hier is met het oog gekeken. De kade van de zeilschool heeft een kraag, op foto's van 2016-2026.
HAND = [((-432, -385), (-388, -412), 5.0), ((-379, -418), (-338, -440), 5.0)]
# hart van de steigers bij de wal, gelijk aan HarderhavenSite._layout
STEIGERS = [((-364, -433), (-355, -419)), ((-400, -409), (-392, -397)), ((-423, -394), (-415, -382)), ((-355, -438), (-348, -428))]
VAST = ('walbescherming', 'kademuur', 'damwand')


def strogeel(foto):
    f = nd.uniform_filter(np.asarray(foto).astype(np.float32), (3, 3, 0))
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    return (r > g * 1.04) & (g > b * 1.03) & (r - b > 11) & (r > 62) & (r < 205)


def main():
    n = int(2 * H * PER_M)
    s = R.plas_sdf(n)
    foto = R.foto(H, PER_M)
    geel = nd.uniform_filter(strogeel(foto).astype(np.float32), 5)
    gz, gx = np.gradient(nd.gaussian_filter(s, 4))
    lang = np.hypot(gx, gz) + 1e-6
    rand = np.argwhere(np.abs(s) < 0.3)
    p = rand / PER_M - H + 0.25                                    # z, x
    nz, nx = (gz / lang)[tuple(rand.T)], (gx / lang)[tuple(rand.T)]
    af = np.arange(-8, 8.1, 0.5)
    z = np.clip(rand[:, 0, None] + nz[:, None] * af * PER_M, 0, n - 1).astype(int)
    x = np.clip(rand[:, 1, None] + nx[:, None] * af * PER_M, 0, n - 1).astype(int)
    strook = geel[z, x] > 0.5
    breed = strook[:, np.abs(af) <= 5].sum(1) * 0.5
    # over 6 m oever gemiddeld, anders is elke pol een eigen kraag
    boom = cKDTree(p)
    buur = boom.query_ball_point(p, 3.0, workers=-1)
    breed = np.array([breed[b].mean() for b in buur])
    vorm = lambda naam, w: unary_union([g.buffer(0) if g.area > 0 else g for g, q in R.lees_bgt(naam) if (q.get('fysiek_voorkomen') or q.get('type')) in w])
    pt = points(p[:, ::-1])
    vast = vorm('scheiding_lijn', VAST).distance(pt) < 2.0
    stad = unary_union([g for g, q in R.lees_bgt('pand')]).distance(pt) < 25.0
    zand = vorm('onbegroeidterreindeel', ('zand', 'onverhard')).distance(pt) < 1.0
    rietland = vorm('begroeidterreindeel', ('rietland',)).distance(pt) < 2.5
    bos = vorm('begroeidterreindeel', ('loofbos', 'gemengd bos', 'struiken', 'houtwal')).distance(pt) < 3.0
    st = np.zeros((len(p), 3), np.uint8)
    st[:] = RUIG, 5, 12
    st[bos] = BOS, 4, 20
    st[vast & ~bos] = GRAS, 2, 8
    riet = rietland | (breed > np.where(stad, 3.2, 1.9))
    b = np.clip(np.where(rietland, np.maximum(breed, 4.0), breed) * 1.3, 1.5, 7.0)
    st[stad & vast] = 0
    st[riet, 0] = RIET
    st[riet, 1] = np.round(np.interp(b[riet], [1.5, 6.0], [13, 22]))
    st[riet, 2] = np.round(b[riet] * 10)
    st[zand & ~rietland & (breed < 2.5)] = 0
    steiger = unary_union([g for g, q in R.lees_bgt('overbruggingsdeel')] + [g for g, q in R.lees_bgt('kunstwerkdeel_vlak')])
    st[(steiger.distance(pt) < 1.5) & (st[:, 0] != RIET)] = 0
    for a, b2, w in HAND:
        st[LineString([a, b2]).distance(pt) < 5.0] = RIET, 18, w * 10
    for a, b2 in STEIGERS:                                        # je loopt over de steiger, niet door het riet
        st[LineString([a, b2]).distance(pt) < 2.2] = 0
    m = int(2 * H)
    k = np.arange(m) - H + 0.5
    zz, xx = np.meshgrid(k, k, indexing='ij')
    d, i = boom.query(np.column_stack([zz.ravel(), xx.ravel()]), distance_upper_bound=9.0, workers=-1)
    beeld = np.where(np.isfinite(d)[:, None], st[np.minimum(i, len(p) - 1)], 0).astype(np.uint8).reshape(m, m, 3)
    Image.fromarray(beeld).save(os.path.join(plek.UIT, 'oever.png'), optimize=True)
    for w, naam in enumerate(('niets', 'gras', 'ruig', 'riet', 'bos')):
        print('%-6s %.0f%% van de oever' % (naam, (st[:, 0] == w).mean() * 100))
    if 'proef' in sys.argv:
        kl = np.array([[0, 0, 0], [0, 255, 0], [255, 255, 0], [255, 0, 0], [0, 128, 255]], np.uint8)
        f = np.asarray(foto).copy()
        for w in range(5):
            q = rand[st[:, 0] == w]
            for a in (-1, 0, 1):
                f[np.clip(q[:, 0] + a, 0, n - 1), q[:, 1]] = kl[w]
        Image.fromarray(f).save(os.path.join(plek.CACHE, 'proef_oever.jpg'), quality=88)


if __name__ == '__main__':
    main()
