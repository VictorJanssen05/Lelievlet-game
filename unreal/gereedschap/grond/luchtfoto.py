"""De luchtfoto van PDOK (open data) langs het vaarwater van de route, 4 beeldpunten per m, om te zien wat er echt groeit. Gebruikt door groen_gemeten.py en waterkant_route.py.

    ACHTERLAND_CACHE=<map> python3 unreal/gereedschap/grond/luchtfoto.py      (alleen ophalen; 13 MB)
"""
import concurrent.futures as cf
import os
import numpy as np
from PIL import Image

import soortkaart
from achterland_ophalen import CACHE, OX, OY
from ophalen import haal

T, PER_M = 250, 4      # m per tegel, beeldpunten per m
WIT = 190
URL = 'https://service.pdok.nl/hwh/luchtfotorgb/wms/v1_0?service=WMS&version=1.3.0&request=GetMap&layers=Actueel_orthoHR&styles=&crs=EPSG:28992&format=image/jpeg'


def pad(i, j):
    return os.path.join(CACHE, 'lucht', '%d_%d.jpg' % (i, j))


def tegel(ij):
    x, z = OX + ij[0] * T, OY - ij[1] * T
    haal(URL + '&bbox=%d,%d,%d,%d&width=%d&height=%d' % (x, z - T, x + T, z, T * PER_M, T * PER_M), pad(*ij))
    return ij


def ophalen(g, tot=35.0):
    """Alle tegels die binnen tot m van het water liggen."""
    z, x = np.nonzero(np.abs(g.water[::5, ::5]) < tot)
    t = {(int((a * 5 + g.x0) // T), int((b * 5 + g.z0) // T)) for a, b in zip(x, z)}
    with cf.ThreadPoolExecutor(6) as ex:
        return list(ex.map(tegel, sorted(t)))


def kaarten(g, tot=35.0):
    """Twee kaarten van 1 m: hoe groen het is (rond 0 is grijs, gras 0,04 tot 0,1; nan zonder foto) en welk deel bijna wit is (boten, auto's, daken)."""
    groen, wit = np.full(g.water.shape, np.nan, np.float32), np.zeros(g.water.shape, np.float32)
    per_vak = lambda a: a.reshape(T, PER_M, T, PER_M).mean((1, 3))
    for i, j in ophalen(g, tot):
        b = np.asarray(Image.open(pad(i, j)).convert('RGB')).astype(np.float32)
        z, x = j * T - g.z0, i * T - g.x0
        naar = np.s_[max(z, 0):z + T, max(x, 0):x + T]
        uit = groen[naar].shape
        van = np.s_[max(-z, 0):max(-z, 0) + uit[0], max(-x, 0):max(-x, 0) + uit[1]]
        groen[naar] = per_vak((2 * b[..., 1] - b[..., 0] - b[..., 2]) / (b.sum(2) + 1))[van]
        wit[naar] = per_vak((b.min(2) > WIT).astype(np.float32))[van]
    return groen, wit


if __name__ == '__main__':
    print(len(ophalen(soortkaart.route())), 'tegels')
