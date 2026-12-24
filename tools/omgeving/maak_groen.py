"""Stap 4: bomen en struiken -> data/omgeving/groen.bin.

Elke boom is een top in de kroonhoogte (AHN: bovenkant min maaiveld), met zijn eigen hoogte en kroonbreedte. De bomen uit de BGT
(gemeente Rotterdam) die de laser niet los zag, komen erbij. De soort staat niet in de open gegevens en wordt geschat uit vorm, hoogte en plek.
"""
import os, pickle
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from shapely.geometry import Polygon
import pak, plek, raster as R

SOORT = ['eik', 'beuk', 'linde', 'els', 'berk', 'wilg', 'hazelaar', 'vlier']      # volgorde van Bos.SOORTEN in het spel
# Hoge dingen die in de hoogtekaart op een boom lijken: [x, z, straal]. Harderhaven: De Vuurtoren, de koepel van het Dolfinarium
# en de hoogspanningsmasten.
GEEN_BOOM = [] if plek.PLEK != 'harderhaven' else [(-310, 995, 24), (-155, 1228, 31), (-48, -1228, 9), (200, -970, 9), (450, -710, 9), (728, -424, 9), (1004, -136, 9)]
NR = {n: i for i, n in enumerate(SOORT)}


def main():
    rnd = np.random.default_rng(18)
    N = int(4 * plek.RAND)
    dtm = R.vul(R.ahn('dtm_05m', plek.RAND))
    dsm = R.ahn('dsm_05m', plek.RAND)
    kroon = np.where(np.isnan(dsm), 0.0, dsm - dtm).astype(np.float32)
    huis = Image.new('L', (N, N))
    R.teken(huis, [Polygon(np.column_stack(plek.naar_spel(r[:, 0], r[:, 1]))) for _, rs in pickle.load(open(os.path.join(plek.CACHE, 'daken.pkl'), 'rb')) for r in rs if len(r) > 2],
            1, plek.RAND, 2)
    R.teken(huis, [g for g, _ in R.lees_bgt('pand')] + [g for n in ('overbruggingsdeel', 'overigbouwwerk') for g, _ in R.lees_bgt(n)], 1, plek.RAND, 2)
    kroon[nd.binary_dilation(np.array(huis) > 0, iterations=3)] = 0.0
    kroon[kroon > 38.0] = 0.0                     # hijskranen, masten, draden
    s = np.full((N, N), 900.0, np.float32)
    o = int(2 * (plek.RAND - plek.GROND))
    s[o:o + 4800, o:o + 4800] = R.plas_sdf(4800)
    kroon[s < 0.5] = 0.0                          # boten en masten op het water
    soort = np.zeros((N, N), np.uint8)
    soort[o:o + 4800, o:o + 4800] = np.asarray(Image.open(os.path.join(plek.CACHE, 'soort.png')))
    # kale takken geven gaten: dichten voordat we toppen zoeken
    dicht = nd.grey_closing(kroon, 5)
    bedekt = nd.uniform_filter((kroon > 1.5).astype(np.float32), 9)
    glad = nd.gaussian_filter(dicht, 1.6)
    uit = []
    bezet = np.zeros((N, N), bool)
    # grote bomen eerst, met een venster dat meegroeit met de hoogte
    for laag, hoog, venster in ((16.0, 38.0, 17), (9.0, 16.0, 12), (4.5, 9.0, 8), (1.6, 4.5, 6)):
        top = (glad == nd.maximum_filter(glad, venster)) & (glad >= laag) & (glad < hoog) & ~bezet & (bedekt > 0.22)
        zz, xx = np.nonzero(top)
        for r, c in zip(zz, xx):
            h = float(dicht[max(r - 2, 0):r + 3, max(c - 2, 0):c + 3].max())
            # kroonbreedte: tot waar de hoogte onder de helft zakt, in acht richtingen
            br = []
            for dr, dc in ((0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1), (-1, 0), (-1, 1)):
                k = 1
                while k < 18 and 0 <= r + dr * k < N and 0 <= c + dc * k < N and glad[r + dr * k, c + dc * k] > 0.55 * glad[r, c]:
                    k += 1
                br.append(k * 0.5 * (1.414 if dr and dc else 1.0))
            uit.append((c, r, h, 2.0 * float(np.mean(br))))
        bezet |= nd.maximum_filter(top, max(5, venster - 3))
    print(len(uit), 'toppen in de kroonhoogte')
    # gemeentelijke bomen waar nog niets staat
    bezet2 = np.zeros((N, N), bool)
    for c, r, h, b in uit:
        bezet2[r, c] = True
    bezet2 = nd.distance_transform_edt(~bezet2) * 0.5
    bij = 0
    for g, p in R.lees_bgt('vegetatieobject_punt'):
        c, r = int((g.x + plek.RAND) * 2), int((g.y + plek.RAND) * 2)
        if 0 <= c < N and 0 <= r < N and bezet2[r, c] > 3.0 and s[r, c] > 0.5:
            h = max(4.0, float(dicht[max(r - 4, 0):r + 5, max(c - 4, 0):c + 5].max()))
            uit.append((c, r, h, h * 0.6))
            bij += 1
    print(bij, 'bomen van de gemeente erbij')
    a = np.array(uit, np.float32)
    # onderbegroeiing langs het water: struiken onder de bomen, die de laser van bovenaf niet ziet
    zz, xx = np.nonzero((s > 1.5) & (s < 8.0) & np.isin(soort, (1, 2)))
    k = rnd.random(len(zz)) < 0.055 * 0.25
    zz, xx = zz[k], xx[k]
    hs = rnd.uniform(1.4, 3.6, len(zz))
    a = np.concatenate([a, np.column_stack([xx, zz, hs, hs * rnd.uniform(0.9, 1.4, len(zz))]).astype(np.float32)])
    print(len(zz), 'struiken langs de oever')
    c, r = a[:, 0].astype(int), a[:, 1].astype(int)
    h, b, af = a[:, 2], np.clip(a[:, 3], 1.5, 18.0), s[r, c]
    g = soort[r, c]
    in_bos = nd.uniform_filter((kroon > 6).astype(np.float32), 61)[r, c]
    # wat vanaf het water nooit te zien is, kost alleen maar: diep in het bos uitdunnen, onderbegroeiing weg
    ver = np.hypot((c - N / 2) * 0.5, (r - N / 2) * 0.5)
    houd = ~((h < 4.5) & (af > 60) & (in_bos > 0.3)) & ~((af > 220) & (in_bos > 0.6) & (rnd.random(len(a)) < 0.55)) & ~((h < 5) & (af > 500))
    for mx, mz, straal in GEEN_BOOM:
        houd &= np.hypot((c + 0.5) * 0.5 - plek.RAND - mx, (r + 0.5) * 0.5 - plek.RAND - mz) > straal
    a, c, r, h, b, af, g, in_bos = (q[houd] for q in (a, c, r, h, b, af, g, in_bos))
    keus = np.zeros(len(a), np.uint8)
    u = rnd.random(len(a))
    slank = b / h
    keus[:] = np.select([u < 0.32, u < 0.52, u < 0.72, u < 0.86], [NR['eik'], NR['beuk'], NR['linde'], NR['els']], NR['berk'])
    nat = (af < 14) & (h < 17)
    keus[nat] = np.where(u[nat] < 0.45, NR['wilg'], np.where(u[nat] < 0.85, NR['els'], NR['berk']))
    keus[(slank < 0.38) & (h > 9) & ~nat] = NR['berk']
    straat = np.isin(g, (3, 4, 5, 6, 9, 10, 14)) & (h > 5)
    keus[straat] = np.where(u[straat] < 0.7, NR['linde'], NR['eik'])
    klein = h < 4.5
    keus[klein] = np.where(u[klein] < 0.5, NR['hazelaar'], NR['vlier'])
    x = (c + 0.5) * 0.5 - plek.RAND
    z = (r + 0.5) * 0.5 - plek.RAND
    voet = dtm[r, c] - plek.PEIL_NAP
    pos = np.column_stack([x, voet, z, h, b]).astype('<f4')
    k = np.column_stack([keus, np.clip(af, 0, 255).astype(np.uint8), rnd.integers(0, 256, len(a)), rnd.integers(0, 256, len(a))]).astype('u1')
    n = pak.schrijf(os.path.join(plek.UIT, 'groen.bin'), dict(bron='AHN (CC0) en BGT (CC0)', soorten=SOORT), [dict(pos=pos, k=k)])
    print(len(a), 'bomen en struiken', {SOORT[i]: int(q) for i, q in enumerate(np.bincount(keus, minlength=8))}, 'hoogte', np.round(np.percentile(h, [5, 50, 95, 100]), 1), n // 1024, 'kB')
    print('binnen 60 m van de oever:', int((af < 60).sum()))


if __name__ == '__main__':
    main()
