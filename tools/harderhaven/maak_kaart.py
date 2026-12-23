"""De waterkaart van Harderhaven: data/harderhaven/kaart.json (zelfde vorm als data/plas.json, zie tools/kaart/maak_plas.py) en
betonning.json. Bronnen: BGT (oevers), betonning van Rijkswaterstaat, TOP10NL (water buiten de kaart).
    PLEK=harderhaven python tools/harderhaven/maak_kaart.py
Extra in kaart.json:
  diepte   512 x 512, u8, waterdiepte in dm (GESCHAT: vaargeul 3 m, haven 3,5 m, daarbuiten 1,6 m; zie ONDERZOEK-HARDERHAVEN.md)
  ver      512 x 512, i8, afstand tot de oever in stappen van 20 m over 18 km: het water buiten de kaart, alleen om te zien
  grens    de rode cirkel van Victor (spelcoördinaten): het vaargebied
"""
import base64, json, math, os, sys
import numpy as np, shapely
from PIL import Image
from scipy import ndimage as nd
from shapely.geometry import LineString, Polygon, shape

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HIER, '..', 'omgeving'))
import plek, raster as R
from maak_grond import NR, grond_soort

N, M, HALF = 1024, 4800, 1200.0
ND, NV, VER = 512, 512, 9000.0
# De waterbak van het aquaduct, binnenkant van de betonnen wanden (luchtfoto 2026, 8 cm per pixel). De BGT heeft hier geen water.
AQUADUCT = [(-110.7, 512.0), (-111.0, 516.0), (-113.0, 521.0), (-117.0, 528.0), (-124.0, 535.5), (-142.5, 553.5), (-150.0, 560.0), (-158.0, 565.5),
            (-167.5, 569.0), (-168.0, 592.0), (-139.5, 589.0), (-136.0, 579.0), (-131.0, 571.0), (-126.0, 565.0), (-106.0, 546.5), (-100.0, 540.0),
            (-92.0, 536.0), (-82.5, 532.0), (-84.0, 511.0)]
# Hartlijnen van de geulen, midden tussen de tonnen: (halve breedte, diepte, punten)
GEUL = [
    (32, 3.2, [(720, -1240), (609, -1110), (438, -905), (260, -677), (87, -452), (-60, -330), (-173, -188), (-290, -60), (-390, 28), (-614, 199), (-730, 300),
               (-835, 358), (-1053, 593), (-1257, 780)]),                                                              # VM en WW, onder de Harderbrug door
    (22, 3.2, [(40, -395), (219, -301), (274, -250), (380, -150), (373, 5), (277, 138), (120, 300), (-37, 462), (-115, 541), (-134, 560), (-240, 657),
               (-342, 698), (-450, 736), (-513, 810), (-630, 870), (-800, 950), (-980, 905), (-1200, 835)]),           # AQ, door het aquaduct, en RGH
    (24, 3.8, [(390, -100), (486, -50), (560, 40), (640, 130), (760, 250)]),                                           # Lorentzhaven
    (18, 2.2, [(500, -180), (621, -181), (773, -233), (926, -317), (1080, -415), (1230, -500)]),                       # CAL
    (22, 3.0, [(-500, 720), (-600, 610), (-641, 505), (-700, 400), (-740, 310)]),                                      # tussen AQ 19 en WW 4
    (18, 3.2, [(-280, -200), (-345, -250), (-400, -200), (-430, -110)]),                                               # invaart van de haven
    (16, 2.5, [(-780, 1000), (-727, 1140), (-670, 1265)]),
    (18, 3.0, [(-495, 836), (-440, 900), (-390, 960), (-300, 1040), (-200, 1100), (-60, 1200)]),
]
# Water met steile wanden (beschoeiing, kade): daar is het vlak bij de kant al diep. (diepte, vlak)
STEIL = [
    (3.5, [(-700, -60), (-420, -520), (-330, -470), (-300, -300), (-360, -190), (-600, 50)]),                          # Harderhaven
    (4.0, [(560, 60), (760, 20), (1200, 420), (1200, 700), (560, 640), (610, 160)]),                                   # Lorentzhaven
    (2.2, [(-340, 700), (-90, 600), (0, 800), (-300, 900)]),                                                           # Jachthaven Hardersluis
    (3.0, [(-170, 505), (-80, 505), (-80, 592), (-170, 592)]),                                                         # aquaduct
    (3.2, [(-609, 159), (-663, 203), (-622, 239), (-568, 195)]),                                                       # tussen de pijlers van de Harderbrug
    (2.0, [(-380, 860), (100, 700), (700, 1200), (-380, 1200)]),                                                       # Waterfront
]
GEWOON = 1.6                 # m, buiten de geulen
ONDIEP = (0.9, [(-600, 270), (-450, 330), (-300, 560), (-440, 620), (-540, 560)])      # binnen de rietdam ten zuiden van de Harderbrug
SOORT_LU = {'bosgrond': 1, 'gras': 2, 'planten': 2, 'asfalt': 4, 'klinkers': 4, 'stoep': 4, 'fietspad': 4, 'pad': 4, 'zand': 5, 'sportveld': 6}


def masker(vormen, half, n):
    im = Image.new('L', (n, n))
    R.teken(im, vormen, 1, half, n / (2 * half))
    return np.array(im) > 0


def afstand(w, cel):
    d_land, d_water = nd.distance_transform_edt(~w) * cel, nd.distance_transform_edt(w) * cel
    return np.where(w, -(d_water - cel / 2), d_land - cel / 2).astype(np.float32)


def middens(n):
    """celmiddens van n x n over de kaart, in pixels van het werkraster"""
    c = (np.arange(n) + 0.5) * (M / n) - 0.5
    return np.meshgrid(c, c, indexing='ij')


def diepte_kaart(sdf):
    """m water, geschat: glad tussen geul en ondiepte, met een natuurlijke of een steile oever"""
    doel = np.full((ND, ND), GEWOON, np.float32)
    doel[masker([Polygon(ONDIEP[1])], HALF, ND)] = ONDIEP[0]
    steil = np.zeros((ND, ND), bool)
    for d, p in STEIL:
        m = masker([Polygon(p)], HALF, ND)
        doel[m] = d
        steil |= m
    for b, d, p in GEUL:
        m = masker([LineString(p).buffer(b)], HALF, ND)
        doel[m] = np.maximum(doel[m], d)
    doel = nd.gaussian_filter(doel, 1.6)
    jj, ii = middens(ND)
    s = -nd.map_coordinates(sdf, [jj, ii], order=1, mode='nearest')
    helling = np.where(steil, 0.9, 0.11)
    return np.clip(np.minimum(doel, helling * s + np.where(steil, 0.5, 0.0)), 0, 25), doel


def ver_water():
    vorm = [shapely.transform(shape(f['geometry']), lambda q: np.column_stack(plek.naar_spel(q[:, 0], q[:, 1])))
            for f in json.load(open(os.path.join(plek.CACHE, 'rws', 'waterdeel_vlak.json')))
            if f['properties']['typewater'] != 'waterloop' and f['properties']['hoogteniveau'] > -2]
    n = 1536
    w = masker([g for g in vorm if g.area > 60000.0], VER, n)
    # de polder ligt vier meter lager: water daar hoort niet op het peil van het meer. Alleen wat aan het randmeer vastzit.
    lab, _ = nd.label(w)
    cel = 2 * VER / n
    k = [lab[int((z + VER) / cel), int((x + VER) / cel)] for x, z in ((300, -60), (-900, 700))]      # Veluwemeer en Wolderwijd
    s = afstand(np.isin(lab, k), cel)
    c = (np.arange(NV) + 0.5) * n / NV - 0.5
    jj, ii = np.meshgrid(c, c, indexing='ij')
    return nd.map_coordinates(s, [jj, ii], order=1, mode='nearest')


def betonning():
    uit = []
    for laag, vast in (('vaarweg_markeringen_drijvend_rd', False), ('vaarweg_markeringen_vast_rd', True)):
        for f in json.load(open(os.path.join(plek.CACHE, 'rws', laag + '.json'))):
            g, p = shape(f['geometry']).centroid, f['properties']
            x, z = plek.naar_spel(g.x, g.y)
            if max(abs(x), abs(z)) > 2500:
                continue
            ker = next((p[q] for q in ('sign_kar', 'licht_1_k') if p.get(q) and p[q] not in ('Niet toegewezen', '#')), '')
            kleur = p.get('obj_kleur') or ''
            uit.append(dict(naam=p['benaming'], x=round(x, 1), z=round(z, 1), kleur=kleur.lower(), soort=p.get('obj_soort') or '', vast=vast,
                            top=(p.get('tt_toptek') or '').replace('X', ''), licht=ker.split(' ')[0],
                            lichtkleur='' if p.get('licht_klr') in (None, 'X', '#') else p['licht_klr'].lower(),
                            periode=float(p['sign_perio']) if str(p.get('sign_perio', '')).replace('.', '').isdigit() else 0.0))
    return uit


# Tunnelbak van de N302 aan weerszijden van het aquaduct (keermuren uit de BGT): midden, richting van de weg, richting van de rand
# van de vaargoot, halve lengte, halve breedte. Hier tekent het spel geen grond en geen water maar een eigen model (aquaduct.gd).
_R, _E = np.array([0.8194, 0.5733]), np.array([-0.725, 0.6887])
TUNNEL = [[round(float(v), 4) for v in (*(np.array(rand) + k * lang / 2 * _R), *_R, *_E, lang / 2, 13.2)]
          for rand, k, lang in (((-135.45, 543.15), -1, 225.0), ((-114.3, 557.95), 1, 260.0))]


def main():
    os.makedirs(plek.UIT, exist_ok=True)
    w = masker([g for g, _ in R.lees_bgt('waterdeel', 0)] + [Polygon(AQUADUCT)], HALF, M)
    lab, _ = nd.label(w)
    haven = lab[int((-370 + HALF) * 2), int((-380 + HALF) * 2)]
    w = lab == haven
    # strookjes land van een paar vierkante meter zijn tekenfouten in de BGT; de voeten van de brugpijlers (tot 65 m2) staan apart in het spel
    land, k = nd.label(~w)
    klein = np.flatnonzero(np.bincount(land.ravel()) < 270)
    w |= np.isin(land, klein[klein > 0])
    grens = [plek.naar_spel(*p) for p in json.load(open(os.path.join(HIER, 'grens_rd.json')))]
    binnen = masker([Polygon(grens)], HALF, M)
    print('water op de kaart %.2f km2, binnen de cirkel %.2f km2' % (w.sum() / 4e6, (w & binnen).sum() / 4e6))
    sdf_f = afstand(w, 0.5)
    jj, ii = middens(N)
    sdf = nd.map_coordinates(sdf_f, [jj, ii], order=1, mode='nearest').astype('<f4')
    soort = grond_soort()
    lut = np.full(32, 3, np.uint8)
    for naam, kl in SOORT_LU.items():
        lut[NR[naam]] = kl
    lu = lut[soort][np.ix_(np.round(jj[:, 0]).astype(int), np.round(ii[0]).astype(int))]
    lu[sdf < 0] = 0
    diep, _ = diepte_kaart(sdf_f)
    ver = np.clip(np.round(ver_water() / 20.0), -127, 127).astype(np.int8)
    b64 = lambda a: base64.b64encode(a.tobytes()).decode()
    poi = dict(scout=[-392.0, -455.0], kade=[-362.0, -430.0], vertrek=[-150.0, -260.0], oefenwater=[60.0, -120.0], aquaduct=[-125.0, 550.0], brug=[-614.9, 198.9])
    json.dump(dict(naam=plek.NAAM, n=N, size=2 * HALF, fmt='f32', sdf=b64(sdf), lu=b64(lu.astype(np.uint8)), poi=poi,
                   diepte=dict(n=ND, dm=b64(np.round(diep * 10).astype(np.uint8))), ver=dict(n=NV, half=VER, stap=20, sdf=b64(ver)),
                   grens=[[round(x, 1), round(z, 1)] for x, z in grens], droog=TUNNEL), open(plek.KAART, 'w'))
    ton = betonning()
    json.dump(ton, open(os.path.join(plek.UIT, 'betonning.json'), 'w'), ensure_ascii=False, indent=0)
    print('tonnen en lichten', len(ton), ' kaart.json', os.path.getsize(plek.KAART) // 1024, 'kB')
    # controleplaatjes
    im = np.zeros((ND, ND, 3), np.uint8)
    im[..., 2] = np.where(diep > 0, 90 + diep * 40, 0); im[..., 1] = np.where(diep > 0, 60 + 45 * diep, 0)
    im[(diep <= 0)] = (60, 50, 40)
    Image.fromarray(im).resize((1024, 1024)).save(os.path.join(plek.CACHE, 'controle_diepte.png'))
    Image.fromarray(((ver < 0) * 200).astype(np.uint8)).save(os.path.join(plek.CACHE, 'controle_ver.png'))


if __name__ == '__main__':
    main()
