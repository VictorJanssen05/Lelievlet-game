"""Stap 2: de echte grond. Schrijft data/omgeving/:
  hoogte.bin   1201 x 1201 (m boven het water), elke 2 m over de kaart van 2400 m, daarna 401 x 401 om de 10 m over 4000 m
  cache/soort.png    4800 x 4800 x 8 bits: soort ondergrond (SOORT) uit de BGT, 0,5 m per pixel
  cache/kleur.webp   2400 x 2400: kleur van de grond, uit de luchtfoto; onder bomen en daken de kleur van de soort
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import pak, plek, raster as R, sluis_peil

SOORT = ['gras', 'bosgrond', 'planten', 'asfalt', 'klinkers', 'stoep', 'fietspad', 'pad', 'zand', 'erf', 'parkeren', 'ballast', 'sportveld', 'sloot', 'plein', 'vloer']
KLEUR = np.array([(98, 112, 58), (74, 62, 42), (70, 82, 46), (84, 84, 86), (122, 100, 88), (150, 146, 138), (134, 78, 66), (150, 132, 102),
                  (206, 184, 144), (110, 106, 82), (112, 98, 92), (112, 104, 96), (74, 110, 62), (34, 42, 38), (140, 136, 128), (120, 116, 110)], np.float32)
NR = {n: i for i, n in enumerate(SOORT)}


def grond_soort(m=None, lees=R.lees_bgt, teken=lambda m, g, w: R.teken(m, g, w, plek.GROND, 2)):
    """m, lees en teken: ook voor een ander stuk kaart te gebruiken (tools/route)"""
    m = m or Image.new('L', (4800, 4800), NR['gras'])

    def zet(lagen, kies):
        per = {}
        for naam in lagen:
            for g, p in lees(naam, 0):
                k = kies(p)
                if k:
                    per.setdefault(k, []).append(g)
        for k in SOORT:
            if k in per:
                teken(m, per[k], NR[k])

    def kaal(p):
        v = p['fysiek_voorkomen']
        if p.get('plus_fysiek_voorkomen') == 'kunststof':
            return 'sportveld'
        return {'erf': 'erf', 'gesloten verharding': 'plein', 'open verharding': 'plein', 'onverhard': 'pad', 'half verhard': 'pad', 'zand': 'zand'}.get(v)

    def groen(p):
        return {'bosplantsoen': 'bosgrond', 'heesters': 'planten', 'planten': 'planten', 'struikrozen': 'planten'}.get(
            p.get('plus_fysiek_voorkomen'), 'planten' if p['fysiek_voorkomen'] == 'struiken' else 'gras')

    def weg(p):
        f, v = p.get('functie') or '', p['fysiek_voorkomen']
        if v in ('half verhard', 'onverhard') or f == 'ruiterpad':
            return 'pad'
        if f == 'spoorbaan':
            return 'ballast'
        if f == 'fietspad':
            return 'fietspad'
        if f == 'parkeervlak':
            return 'parkeren'
        if f.startswith('voetpad'):
            return 'stoep' if v == 'open verharding' else 'asfalt'
        return 'klinkers' if v == 'open verharding' else 'asfalt'

    def berm(p):
        return {'groenvoorziening': 'gras', 'open verharding': 'stoep', 'gesloten verharding': 'asfalt'}.get(p['fysiek_voorkomen'], 'pad')

    zet(['onbegroeidterreindeel'], kaal)
    zet(['begroeidterreindeel'], groen)
    zet(['ondersteunendwegdeel'], berm)
    zet(['ondersteunendwaterdeel'], lambda p: 'planten')
    zet(['wegdeel'], weg)
    zet(['pand'], lambda p: 'vloer')
    zet(['waterdeel'], lambda p: 'sloot')
    return np.array(m)


def maak_hoogte(soort, s05):
    """hoogte.bin; geeft het maaiveld terug (AHN, m boven het water van de plas)"""
    # hoogte: maaiveld uit de AHN; onder huizen en bomen aangevuld uit de omgeving
    dtm = R.vul(R.ahn('dtm_05m', plek.RAND)) - plek.PEIL_NAP
    glad = nd.uniform_filter(dtm, 4)
    n = 1201
    i = np.clip(np.arange(n) * 4 + 1600, 0, 7999)
    fijn = glad[np.ix_(i, i)]
    k = np.minimum(np.arange(n) * 4, 4799)
    s = 0.25 * sum(s05[np.ix_(np.clip(k + a, 0, 4799), np.clip(k + b, 0, 4799))] for a in (-1, 0) for b in (-1, 0))
    sl = nd.minimum_filter(np.where(soort == NR['sloot'], 1, 0), 3)[np.ix_(k, k)] > 0
    fijn = np.where(sl & (s > 4.0), fijn - 0.25, fijn)
    x, z = np.meshgrid(np.arange(n) * 2.0 - 1200.0, np.arange(n) * 2.0 - 1200.0)
    water = sluis_peil.peil(x, z)                              # voorbij de sluis staat het water hoger
    onder = water + np.maximum(-2.6, 0.12 + s * 0.11)         # bodem: gelijk aan LakeData.ground_h, de golven hangen ervan af
    rand = water + 0.12 + 0.045 * np.minimum(s, 6.0)
    t = np.clip(s / 5.0, 0, 1)
    droog = rand + (np.maximum(fijn, rand) - rand) * t * t * (3 - 2 * t)      # van de waterlijn oplopen naar de echte hoogte
    droog = np.where(s > 25.0, fijn, droog)
    kade, rand_kade, terrein = sluis_peil.bij_sluis(x, z)
    droog = np.where(terrein, np.maximum(fijn, water + 0.2), droog)      # naast de sluis loopt het niet af naar het water
    fijn = np.where(s < 0, onder, droog)
    fijn = np.where(rand_kade & (s > 0), np.minimum(fijn, sluis_peil.KADE - 0.05), fijn)
    fijn = np.where(kade, np.minimum(fijn, -1.2), fijn)       # muur, kade en kolkbodem komen van RouteSluizen
    grof = nd.uniform_filter(dtm, 16)[np.ix_(np.clip(np.arange(401) * 20, 0, 7999), np.clip(np.arange(401) * 20, 0, 7999))]
    cm = lambda q: (np.round(q * 100) / 100).astype('<f4').ravel()
    pak.schrijf(os.path.join(plek.UIT, 'hoogte.bin'), dict(bron='AHN (CC0)'), [dict(fijn=cm(fijn), grof=cm(grof))])
    print('hoogte', np.round(np.percentile(fijn[s > 0], [0, 1, 50, 99, 100]), 2))
    return dtm


def main():
    os.makedirs(plek.UIT, exist_ok=True)
    s05 = sluis_peil.geul(R.plas_sdf(4800), plek.GROND)
    soort = grond_soort()
    # het spel bepaalt waar de plas is (data/plas.json); wat de BGT daar anders zegt wordt oever
    soort[(soort == NR['sloot']) & (s05 > -3.0) & (s05 < 4.0)] = NR['planten']
    print({SOORT[i]: '%.1f%%' % (100.0 * n / soort.size) for i, n in enumerate(np.bincount(soort.ravel(), minlength=16))})

    dtm = maak_hoogte(soort, s05)

    # kleur: luchtfoto waar je de grond echt ziet
    dsm = np.nan_to_num(R.ahn('dsm_05m', plek.GROND), nan=-99.0) - plek.PEIL_NAP
    hoog = nd.binary_dilation(dsm - dtm[1600:6400, 1600:6400] > 1.0, iterations=5)
    f = np.asarray(R.foto(plek.GROND, 1), np.float32)
    lut = KLEUR[soort]
    lut = lut.reshape(2400, 2, 2400, 2, 3).mean((1, 3))
    dicht = nd.gaussian_filter(hoog.reshape(2400, 2, 2400, 2).mean((1, 3)).astype(np.float32), 1.5)[..., None]
    f = np.clip(f * 1.12, 0, 255)
    uit = lut * (0.35 + 0.65 * dicht) + f * (0.65 - 0.65 * dicht)
    Image.fromarray(np.clip(uit, 0, 255).astype(np.uint8)).save(os.path.join(plek.CACHE, 'kleur.webp'), quality=82, method=6)
    Image.fromarray(soort).save(os.path.join(plek.CACHE, 'soort.png'), optimize=True)
    for q in sorted(os.listdir(plek.UIT)):
        print(q, os.path.getsize(os.path.join(plek.UIT, q)) // 1024, 'kB')
    Image.fromarray(KLEUR[soort[::4, ::4]].astype(np.uint8)).save(os.path.join(plek.CACHE, 'controle_soort.png'))


if __name__ == '__main__':
    main()
