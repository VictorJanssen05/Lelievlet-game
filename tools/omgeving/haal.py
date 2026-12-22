"""Stap 1: haalt alle open gegevens op en bewaart ze in de cache. Wat er al is, wordt overgeslagen.

    python tools/omgeving/haal.py [ahn] [foto] [bgt] [bag]
"""
import concurrent.futures as cf, json, math, os, sys, time, urllib.parse
import lees_bag, plek
from ophalen import haal

RD = 'http://www.opengis.net/def/crs/EPSG/0/28992'
BGT = ['begroeidterreindeel', 'onbegroeidterreindeel', 'wegdeel', 'ondersteunendwegdeel', 'waterdeel', 'ondersteunendwaterdeel',
       'vegetatieobject_punt', 'vegetatieobject_lijn', 'vegetatieobject_vlak', 'overbruggingsdeel', 'overigbouwwerk', 'scheiding_lijn', 'scheiding_vlak',
       'kunstwerkdeel_vlak', 'kunstwerkdeel_lijn', 'paal', 'mast', 'straatmeubilair', 'bord', 'bak', 'pand', 'spoor',
       'weginrichtingselement_vlak', 'weginrichtingselement_lijn']


def tegels(half, stap):
    x0, y0, x1, y1 = plek.rd_vak(half)
    n = int(round(2 * half / stap))
    return [(x0 + i * stap, y0 + j * stap, x0 + (i + 1) * stap, y0 + (j + 1) * stap) for j in range(n) for i in range(n)]


def ahn():
    werk = []
    for soort in ('dtm_05m', 'dsm_05m'):
        for (a, b, c, d) in tegels(plek.RAND, 500.0):
            u = ('https://service.pdok.nl/rws/ahn/wcs/v1_0?service=WCS&version=2.0.1&request=GetCoverage&coverageId=%s&format=image/tiff'
                 '&subset=x(%.0f,%.0f)&subset=y(%.0f,%.0f)' % (soort, a, c, b, d))
            werk.append((u, os.path.join(plek.CACHE, soort, '%.0f_%.0f.tif' % (a, b))))
    return werk


def foto():
    werk = []
    for (a, b, c, d) in tegels(plek.GROND, 300.0):
        q = urllib.parse.urlencode({'service': 'WMS', 'version': '1.3.0', 'request': 'GetMap', 'layers': 'Actueel_orthoHR', 'styles': '', 'crs': 'EPSG:28992',
                                    'bbox': '%.0f,%.0f,%.0f,%.0f' % (a, b, c, d), 'width': 1200, 'height': 1200, 'format': 'image/jpeg'})
        werk.append(('https://service.pdok.nl/hwh/luchtfotorgb/wms/v1_0?' + q, os.path.join(plek.CACHE, 'foto', '%.0f_%.0f.jpg' % (a, b))))
    return werk


def bgt_laag(naam):
    pad = os.path.join(plek.CACHE, 'bgt', naam + '.json')
    if os.path.exists(pad):
        return naam, -1
    url = 'https://api.pdok.nl/lv/bgt/ogc/v1/collections/%s/items?' % naam + urllib.parse.urlencode(
        {'f': 'json', 'limit': 1000, 'crs': RD, 'bbox-crs': RD, 'bbox': '%.0f,%.0f,%.0f,%.0f' % plek.rd_vak(plek.GROND + 50.0)})
    uit, n = [], 0
    while url:
        d = json.load(open(haal(url, os.path.join(plek.CACHE, 'bgt', 'deel', '%s_%03d.json' % (naam, n))), encoding='utf8'))
        for f in d.get('features', []):
            p = f['properties']
            if p.get('eind_registratie') or p.get('object_eind_tijd'):      # vervallen versies
                continue
            uit.append(f)
        url = next((l['href'] for l in d.get('links', []) if l['rel'] == 'next'), None)
        n += 1
    json.dump(uit, open(pad, 'w', encoding='utf8'))
    return naam, len(uit)


def bag_tegels():
    import geopandas as gpd
    from shapely.geometry import box
    idx = haal('https://data.3dbag.nl/latest/tile_index.fgb', os.path.join(plek.CACHE, 'bag', 'tile_index.fgb'))
    g = gpd.read_file(idx)
    g = g[g.intersects(box(*plek.rd_vak(plek.SKYLINE)))]
    return g


def main(wat):
    with cf.ThreadPoolExecutor(8) as ex:
        for naam, f in (('ahn', ahn), ('foto', foto)):
            if naam in wat:
                w = f()
                t = time.time()
                list(ex.map(lambda p: haal(*p), w))
                print(naam, len(w), 'tegels in %.0f s' % (time.time() - t), flush=True)
        if 'bgt' in wat:
            for naam, n in ex.map(bgt_laag, BGT):
                print('bgt', naam, n, flush=True)
        if 'bag' in wat:
            w = [(r.tile_id, r.gpkg_download) for r in bag_tegels().itertuples()]
            t = time.time()
            with cf.ProcessPoolExecutor(4) as pe:
                n = sum(pe.map(lees_bag.tegel, w))
            print('bag', len(w), 'tegels,', n, 'panden in %.0f s' % (time.time() - t), flush=True)


if __name__ == '__main__':
    main(sys.argv[1:] or ['ahn', 'foto', 'bgt', 'bag'])
