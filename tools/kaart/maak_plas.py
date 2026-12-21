"""Maakt data/plas.json opnieuw uit OpenStreetMap (bron: tools/kaart/bron/*.json.gz, © OpenStreetMap-bijdragers, ODbL).

    python tools/kaart/maak_plas.py            # schrijft data/plas.json + tools/kaart/plas_controle.png

Wat erin staat (zie scripts/core/lake_data.gd):
  n, size   raster van n x n cellen over size x size meter, midden = ORIGIN_RD (zie osm.py)
  sdf       afstand tot het water in meter (+ land, - water), float32, base64 ("fmt": "f32")
  lu        landgebruik per cel: 0 water 1 bos 2 gras 3 stad 4 pad 5 zand 6 sport
  poi       herkenningspunten (spelcoördinaten x oost, z zuid)
Water = alle watervlakken die met de plas verbonden zijn (havens, vaargeul naar de sluis, Boezem).
De buitenste sluisdeur van de Kralingseverlaat is dicht: daar houdt het vaarwater (voorlopig) op.
"""
import base64, json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from shapely.geometry import Point, LineString
from shapely.ops import unary_union

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import osm

ROOT = os.path.abspath(os.path.join(osm.HIER, '..', '..'))
N, SIZE = 1024, 2400.0
FIJN = 0.5                       # meter per pixel van het werkraster
M = int(SIZE / FIJN)             # 4800

LAKE_ID = 1825553
# Vertrekpunt op open water vlak voor de Maasgroep (LakeData.start_point x/z: resetten, parkoersen, samen zeilen).
# Gezocht met tools/kaart/zoek_vertrekpunt.py zodat alle parkoersen uit data/courses op het water passen.
VERTREK = [-511.6, 16.6]
# Oefenwater midden op de plas (LakeData.oefen_punt: Manoeuvre-Lab). Volle wind en golven uit het zuidwesten,
# precies het oude startpunt (zelfde windruis) waarop M11/M12/M14 zijn afgesteld; ±115 m van de oever.
OEFENWATER = [-328.0, -83.5]
SLUIS = {'lijn': 451455537, 'deur_buiten': 617002885, 'deur_binnen': 617002866, 'brug': 635566303}


def naar_px(coords):
    return [((x + SIZE / 2) / FIJN, (z + SIZE / 2) / FIJN) for x, z in coords]


def teken(dr, g, kleur, gat=None):
    if g is None or g.is_empty:
        return
    for p in getattr(g, 'geoms', [g]):
        if p.geom_type == 'Polygon':
            dr.polygon(naar_px(p.exterior.coords), fill=kleur)
            for r in p.interiors:
                dr.polygon(naar_px(r.coords), fill=gat if gat is not None else 0)
        elif p.geom_type in ('LineString', 'MultiLineString', 'GeometryCollection'):
            teken(dr, p, kleur, gat)


def is_water(t):
    return t.get('natural') == 'water' or t.get('waterway') in ('riverbank', 'dock') or t.get('landuse') == 'basin'


def water_masker(els):
    vlakken = []
    for e in els:
        t = e.get('tags', {})
        if is_water(t) and (e['type'] == 'way' or t.get('type') == 'multipolygon'):
            g = osm.vlak(e)
            if g is not None:
                vlakken.append(g)
    eilandjes = [osm.vlak(e) for e in els if e.get('tags', {}).get('place') == 'islet']
    w = unary_union(vlakken)
    eil = unary_union([g for g in eilandjes if g is not None])
    im = Image.new('L', (M, M), 0)
    dr = ImageDraw.Draw(im)
    teken(dr, w, 1)
    if not eil.is_empty:
        teken(dr, eil, 0, gat=0)
    return np.array(im, bool)


def lijn_van(els, wid):
    return osm.lijn([e for e in els if e['id'] == wid and e['type'] == 'way'][0])


def main():
    water_els = osm.lees_osm('osm_water.json.gz')
    land_els = osm.lees_osm('osm_land.json.gz')
    sluis_els = osm.lees_osm('osm_sluis.json.gz')

    # ---------------------------------------------------------------- water
    w = water_masker(water_els)
    lab, _ = ndimage.label(w)
    lake = osm.vlak([e for e in water_els if e['id'] == LAKE_ID][0])
    binnen = lake.representative_point()
    k = lab[int((binnen.y + SIZE / 2) / FIJN), int((binnen.x + SIZE / 2) / FIJN)]
    w = lab == k
    # buitenste sluisdeur dicht: een dam van 2 m dik over de hele kolk
    deur_b = lijn_van(sluis_els, SLUIS['deur_buiten'])
    deur_i = lijn_van(sluis_els, SLUIS['deur_binnen'])
    im = Image.fromarray(w.astype(np.uint8))
    dr = ImageDraw.Draw(im)
    teken(dr, deur_b.buffer(1.0, cap_style='flat').buffer(0), 0)
    w = np.array(im, bool)
    lab, _ = ndimage.label(w)
    k = lab[int((binnen.y + SIZE / 2) / FIJN), int((binnen.x + SIZE / 2) / FIJN)]
    vaar = lab == k
    print('water binnen de kaart: %.3f km2, bevaarbaar vanaf de plas: %.3f km2'
          % (w.sum() * FIJN ** 2 / 1e6, vaar.sum() * FIJN ** 2 / 1e6))

    # ---------------------------------------------------------------- afstandsveld
    d_land = ndimage.distance_transform_edt(~w) * FIJN     # land-pixels: afstand tot water
    d_water = ndimage.distance_transform_edt(w) * FIJN     # water-pixels: afstand tot land
    sdf_f = np.where(w, -(d_water - FIJN / 2), d_land - FIJN / 2).astype(np.float32)
    c = (np.arange(N) + 0.5) * (SIZE / N) / FIJN - 0.5     # celmiddens in werkraster-pixels
    jj, ii = np.meshgrid(c, c, indexing='ij')
    sdf = ndimage.map_coordinates(sdf_f, [jj, ii], order=1, mode='nearest').astype(np.float32)

    # ---------------------------------------------------------------- landgebruik
    lu_im = Image.new('L', (M, M), 2)
    dr = ImageDraw.Draw(lu_im)
    lagen = [  # (klasse, test op tags) - later getekend = wint
        (2, lambda t: t.get('landuse') in ('grass', 'meadow', 'recreation_ground', 'village_green', 'farmland', 'allotments', 'cemetery')
            or t.get('leisure') in ('park', 'garden', 'playground', 'nature_reserve') or t.get('natural') in ('grassland', 'heath', 'wetland')),
        (1, lambda t: t.get('landuse') == 'forest' or t.get('natural') in ('wood', 'scrub')),
        (3, lambda t: t.get('landuse') in ('residential', 'commercial', 'industrial', 'retail', 'construction', 'railway', 'garages')),
        (6, lambda t: t.get('leisure') in ('pitch', 'sports_centre', 'golf_course')),
        (5, lambda t: t.get('natural') in ('sand', 'beach')),
    ]
    for kl, test in lagen:
        for e in land_els + water_els:
            t = e.get('tags', {})
            if 'highway' in t or not test(t):
                continue
            g = osm.vlak(e)
            if g is not None:
                teken(dr, g, kl, gat=None)
    breedte = {'footway': 2.5, 'path': 2.0, 'cycleway': 3.0, 'track': 3.0, 'bridleway': 2.5, 'pedestrian': 4.0,
               'service': 4.0, 'residential': 6.0, 'unclassified': 6.0, 'tertiary': 8.0, 'secondary': 10.0, 'primary': 12.0}
    for e in land_els:
        t = e.get('tags', {})
        bw = breedte.get(t.get('highway'))
        if bw and e['type'] == 'way' and t.get('bridge') is None and t.get('tunnel') is None:
            g = osm.lijn(e)
            if g is not None:
                teken(dr, g.buffer(bw / 2, cap_style='flat'), 4)
    lu_f = np.array(lu_im, np.uint8)
    lu_f[w] = 0
    ci = np.clip(np.round(c).astype(int), 0, M - 1)
    lu = lu_f[np.ix_(ci, ci)]
    lu[(sdf < 0)] = 0
    lu[(sdf >= 0) & (lu == 0)] = 2

    # ---------------------------------------------------------------- herkenningspunten
    def p(g):
        return [round(float(g.x), 1), round(float(g.y), 1)]

    def zoek(els, **tags):
        for e in els:
            t = e.get('tags', {})
            if all(t.get(a) == b for a, b in tags.items()):
                return osm.punt(e)
        raise KeyError(tags)

    alle = water_els + land_els + sluis_els
    mg18 = zoek(sluis_els, name='Maasgroep 18')
    toren = zoek(sluis_els, name='Uitkijktoren')
    # kaderand van Maasgroep 18: het water in vanaf het gebouw (oostwaarts), dan langs de oever naar het
    # noorden tot het midden van het terrein (MaasgroepSite: a = 0 ligt 15 m noordelijker dan het gebouw)
    kade = None
    for s in np.arange(0, 120, 0.25):
        x, z = mg18.x + s, mg18.y
        if ndimage.map_coordinates(sdf_f, [[(z + SIZE / 2) / FIJN - 0.5], [(x + SIZE / 2) / FIJN - 0.5]], order=1)[0] <= 0:
            kade = Point(x, z)
            break
    sluis_lijn = lijn_van(sluis_els, SLUIS['lijn'])
    poi = {
        'scout': p(mg18),
        'kade': p(kade),
        'vertrek': VERTREK,
        'oefenwater': OEFENWATER,
        'toren': p(toren),
        'marina': p(zoek(water_els, name='W.S.V.R.')),
        'pannenkoek': p(zoek(land_els, name='Pannenkoekenhuis De Nachtegaal')),
        'schone_lei': p(zoek(land_els, name='De Schone Lei')),
        'klimbos': p(zoek(sluis_els, name='Fun Forest Rotterdam')),
        'tennis': p(zoek(sluis_els, name='Tennispark Kralingen')),
        'mills': [p(zoek(water_els, name='De Lelie')), p(zoek(water_els, name='De Ster'))],
        'strand': [p(osm.vlak(e).centroid) for e in water_els if e.get('tags', {}).get('name') == 'Strand Kralingse Plas'],
        'sluis': {
            'naam': 'Kralingseverlaat',
            'lang': 25.0, 'breed': 4.0,            # OSM maxlength / maxwidth
            'as': [p(Point(sluis_lijn.coords[0])), p(Point(sluis_lijn.coords[-1]))],   # buiten (Boezem) -> binnen (plas)
            'deur_buiten': [list(map(lambda v: round(v, 2), c)) for c in deur_b.coords],
            'deur_binnen': [list(map(lambda v: round(v, 2), c)) for c in deur_i.coords],
            'brug': [list(map(lambda v: round(v, 2), c)) for c in lijn_van(sluis_els, 706278826).coords],
        },
    }

    out = {
        'n': N, 'size': SIZE, 'fmt': 'f32',
        'sdf': base64.b64encode(sdf.tobytes()).decode(),
        'lu': base64.b64encode(lu.astype(np.uint8).tobytes()).decode(),
        'poi': poi, 'mpp': SIZE / N,
        'bron': 'OpenStreetMap (ODbL), oorsprong RD %.0f %.0f, tools/kaart/maak_plas.py' % osm.ORIGIN_RD,
    }
    with open(os.path.join(ROOT, 'data', 'plas.json'), 'w') as f:
        json.dump(out, f)
    print('poi', json.dumps(poi)[:900])
    print('landgebruik', np.bincount(lu.ravel(), minlength=7))

    # ---------------------------------------------------------------- controleplaatje
    kl = np.array([[40, 80, 170], [40, 90, 30], [90, 170, 70], [150, 150, 150], [220, 220, 210], [200, 180, 120], [220, 100, 40]], np.uint8)
    viz = Image.fromarray(kl[lu])
    viz.save(os.path.join(osm.HIER, 'plas_controle.png'))


if __name__ == '__main__':
    main()
