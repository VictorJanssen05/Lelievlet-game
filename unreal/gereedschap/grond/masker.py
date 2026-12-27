"""Maakt Bron/ondergrond_masker.png (waar wat ligt op zachte grond, 8192 x 8192) en Bron/ondergrond_tint.png (kleur van het gras op de luchtfoto).

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/masker.py
Masker: rood = onverhard pad, groen = bosgrond en plantsoen, blauw = zand. Van 0 naar 255 over ruim een meter, met de rand op 128: het materiaal
maakt daar met ruis een grillige rand van (Python/plas/ondergrond.py). Tint: verschil met de gemiddelde graskleur, 128 is geen verschil.
"""
import os, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
from PIL import Image
from scipy import ndimage as nd

import plek
import raster as R

BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
N = 8192
PER_M = N / (2 * plek.GROND)


def _pad(laag, p):
    return p.get('fysiek_voorkomen') in ('half verhard', 'onverhard') or p.get('functie') in ('ruiterpad', 'spoorbaan')


def _bos(laag, p):
    return p.get('plus_fysiek_voorkomen') in ('bosplantsoen', 'heesters', 'planten', 'struikrozen') or p.get('fysiek_voorkomen') == 'struiken'


def _zand(laag, p):
    return p.get('fysiek_voorkomen') == 'zand'


def kaart(kies, lagen):
    im = Image.new('L', (N, N), 0)
    for laag in lagen:
        R.teken(im, [g for g, p in R.lees_bgt(laag, 0) if kies(laag, p)], 255, plek.GROND, PER_M)
    return Image.fromarray(nd.uniform_filter(nd.uniform_filter(np.asarray(im), 3), 3))


def tint():
    """Alleen gras dat je vanuit de lucht echt ziet; onder bomen en daken aangevuld uit de buurt."""
    n = int(2 * plek.GROND)
    f = np.asarray(R.foto(plek.GROND, 1), np.float32)
    dtm = R.vul(R.ahn('dtm_05m', plek.GROND))
    hoog = np.nan_to_num(R.ahn('dsm_05m', plek.GROND), nan=99.0) - dtm > 0.6
    hoog = nd.binary_dilation(hoog, iterations=6)[::2, ::2]
    gras = Image.new('L', (n, n), 0)
    R.teken(gras, [g for g, p in R.lees_bgt('begroeidterreindeel', 0) if not _bos('', p)], 255, plek.GROND, 1)
    w = ((np.asarray(gras) > 0) & ~hoog & (f[..., 1] > f[..., 2] + 4)).astype(np.float32)
    midden = (f * w[..., None]).sum((0, 1)) / w.sum()
    uit = np.zeros((n, n, 3), np.float32)
    som = np.full((n, n), 1e-3, np.float32)
    for sigma, zwaar in ((4, 1.0), (16, 0.05), (60, 0.002)):      # dichtbij telt het zwaarst
        g = nd.gaussian_filter(w, sigma) * zwaar
        som += g
        for c in range(3):
            uit[..., c] += nd.gaussian_filter((f[..., c] / midden[c] - 1.0) * w, sigma) * zwaar
    uit = np.clip(128 + 128 * uit / som[..., None], 0, 255).astype(np.uint8)
    print('gemiddelde graskleur op de foto', midden.round())
    return Image.fromarray(uit).resize((1024, 1024), Image.LANCZOS)


def main():
    lagen = ('onbegroeidterreindeel', 'begroeidterreindeel', 'ondersteunendwegdeel', 'wegdeel')
    im = Image.merge('RGB', [kaart(k, lagen) for k in (_pad, _bos, _zand)])
    im.save(os.path.join(BRON, 'ondergrond_masker.png'))
    tint().save(os.path.join(BRON, 'ondergrond_tint.png'))
    print([os.path.getsize(os.path.join(BRON, 'ondergrond_%s.png' % q)) // 1024 for q in ('masker', 'tint')], 'kB')


if __name__ == '__main__':
    main()
