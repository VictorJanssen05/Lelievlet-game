"""Maakt de kaarten voor de grond langs de vaarroute en in Harderhaven: Bron/kaartgrond/<naam>_soort.png en <gebied>_tint.png.

    python3 unreal/gereedschap/grond/kaartgrond.py
soort: rood = gras, groen = bosgrond en planten, blauw = verharding eronder (0 asfalt, 85 klinkers, 170 tegels, 255 zand en schelpen). Een kaart per vak van
250 m van de route, een voor heel Harderhaven. tint: verschil met de gewone kleur van die soort op de luchtfoto, 128 is geen verschil; zo blijft een
fietspad rood. Het materiaal staat in Python/plas/kaartgrond.py.
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

import soortkaart as K
from soortkaart import NR, BRON

UIT = os.path.join(BRON, 'kaartgrond')
GRAS = [NR[n] for n in ('gras', 'sportveld')]
BOS = [NR[n] for n in ('bosgrond', 'planten')]
HARD = {'asfalt': 0, 'fietspad': 0, 'ballast': 0, 'klinkers': 85, 'parkeren': 85, 'stoep': 170, 'erf': 170, 'plein': 170, 'vloer': 170, 'pad': 255, 'zand': 255}
ONBEKEND = (K.NIETS, NR['sloot'])      # krijgt wat ernaast ligt


def lagen(g):
    """soort van elk vakje van 0,5 m als rood, groen en blauw; en de groep: 0 gras, 1 bos, 2 tot 5 verharding."""
    s = g.soort
    leeg = np.isin(s, ONBEKEND)
    s = s[tuple(nd.distance_transform_edt(leeg, return_distances=False, return_indices=True))]
    zacht = np.isin(s, GRAS + BOS)
    lut = np.zeros(256, np.uint8)
    for n, w in HARD.items():
        lut[NR[n]] = w
    # onder het gras loopt de verharding ernaast door: dan is er op de grens geen streep van een andere soort
    hard = lut[s[tuple(nd.distance_transform_edt(zacht, return_distances=False, return_indices=True))]]
    gras, bos = np.isin(s, GRAS), np.isin(s, BOS)
    groep = np.where(gras, 0, np.where(bos, 1, 2 + lut[s] // 85)).astype(np.uint8)
    return np.dstack([gras * np.uint8(255), bos * np.uint8(255), hard]), groep


def tint(g, groep):
    f = nd.gaussian_filter(g.kleur.astype(np.float32), (0.7, 0.7, 0))
    groep = groep[::2, ::2]
    echt = ~np.isin(g.soort[::2, ::2], ONBEKEND)
    uit = np.full(f.shape, 128, np.uint8)
    for n in range(6):
        w = (groep == n) & echt
        if w.sum() < 100:
            continue
        midden = np.median(f[w & (g.water < 80)], axis=0)
        q = f[w] / midden
        licht = q.mean(1, keepdims=True)      # de foto heeft schaduwen van huizen en bomen, en gras wordt er snel paars van: licht en kleur allebei begrensd
        q = np.clip(licht, 0.75, 1.3) * np.clip(q / licht, 0.93, 1.07) if n < 2 else np.clip(licht, 0.72, 1.4) * np.clip(q / licht, 0.7, 1.5)
        uit[w] = np.clip(128 * q, 0, 255)
        print('  groep', n, 'gewone kleur', midden.round(), '%.1f ha' % (w.sum() / 1e4))
    # bomen en schaduw op de foto maken gras en bos vlekkerig: daar alleen het grote verschil
    glad = nd.gaussian_filter(np.where(groep[..., None] < 2, uit, 128).astype(np.float32), (5, 5, 0))
    return np.where(groep[..., None] < 2, glad, uit).astype(np.uint8)


def main():
    os.makedirs(UIT, exist_ok=True)
    for naam, g in (('route', K.route()), ('harderhaven', K.harderhaven())):
        rgb, groep = lagen(g)
        print(naam, g.x0, g.z0, g.kleur.shape)
        t = Image.fromarray(tint(g, groep))
        t.resize((4096, 4096) if naam == 'route' else (2048, 2048), Image.LANCZOS).save(os.path.join(UIT, naam + '_tint.jpg'), quality=88)
        if naam == 'harderhaven':
            Image.fromarray(rgb).resize((4096, 4096), Image.BOX).save(os.path.join(UIT, naam + '_soort.png'))
            continue
        for (i, j), (a, c) in g.vakken.items():
            Image.fromarray(rgb[a * 2:(a + K.VAK) * 2, c * 2:(c + K.VAK) * 2]).resize((512, 512), Image.BILINEAR).save(os.path.join(UIT, 'route_%d_%d_soort.png' % (i, j)))


if __name__ == '__main__':
    main()
