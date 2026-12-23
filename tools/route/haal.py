"""Stap 1: open gegevens langs de route ophalen naar de cache (AHN, luchtfoto, 3D BAG, BGT).

    python tools/route/haal.py [bgt] [ahn] [foto] [bag]
"""
import concurrent.futures as cf, gzip, json, math, os, pickle, sqlite3, struct, sys, urllib.parse
from shapely.geometry import box, Point
import lijn, plek
from lijn import CACHE, VAK
from lees_bag import ATTR, ringen
from ophalen import haal

RD = 'http://www.opengis.net/def/crs/EPSG/0/28992'
BGT = ['waterdeel', 'overbruggingsdeel', 'kunstwerkdeel_vlak', 'pand', 'wegdeel', 'begroeidterreindeel', 'onbegroeidterreindeel',
       'ondersteunendwegdeel', 'ondersteunendwaterdeel', 'vegetatieobject_punt', 'spoor']
STAP = 900


def bgt_deel(a):
    naam, x, y = a
    url = 'https://api.pdok.nl/lv/bgt/ogc/v1/collections/%s/items?' % naam + urllib.parse.urlencode(
        {'f': 'json', 'limit': 1000, 'crs': RD, 'bbox-crs': RD, 'bbox': '%d,%d,%d,%d' % (x, y, x + STAP, y + STAP)})
    uit, n = [], 0
    while url:
        d = json.load(open(haal(url, os.path.join(CACHE, 'bgt', 'deel', '%s_%d_%d_%d.json' % (naam, x, y, n))), encoding='utf8'))
        uit += [f for f in d.get('features', []) if not (f['properties'].get('eind_registratie') or f['properties'].get('object_eind_tijd'))]
        url = next((l['href'] for l in d.get('links', []) if l['rel'] == 'next'), None)
        n += 1
    return naam, uit


def bgt(ex):
    b = lijn.BRON
    werk = [(n, x, y) for n in BGT for x in range(b[0], b[2], STAP) for y in range(b[1], b[3], STAP)]
    per = {n: {} for n in BGT}
    for n, fs in ex.map(bgt_deel, werk):
        for f in fs:
            per[n][f['properties'].get('lokaal_id') or f['id']] = f
    for n in BGT:
        json.dump(list(per[n].values()), open(os.path.join(CACHE, 'bgt', n + '.json'), 'w', encoding='utf8'))
        print('bgt', n, len(per[n]), flush=True)


def tegels(rand=40.0, maat=500):
    """RD-tegels die een vak raken"""
    uit = set()
    for i, j in lijn.vakken():
        x, z = lijn.hoek(i, j)
        x0, x1 = x + plek.OORSPRONG[0] - rand, x + VAK + plek.OORSPRONG[0] + rand
        y1, y0 = plek.OORSPRONG[1] - z + rand, plek.OORSPRONG[1] - z - VAK - rand
        for a in range(int(x0 // maat), int(x1 // maat) + 1):
            for b in range(int(y0 // maat), int(y1 // maat) + 1):
                uit.add((a * maat, b * maat))
    return sorted(uit)


def ahn(ex):
    w = []
    for soort in ('dtm_05m', 'dsm_05m'):
        for a, b in tegels():
            w.append(('https://service.pdok.nl/rws/ahn/wcs/v1_0?service=WCS&version=2.0.1&request=GetCoverage&coverageId=%s&format=image/tiff'
                      '&subset=x(%d,%d)&subset=y(%d,%d)' % (soort, a, a + 500, b, b + 500), os.path.join(CACHE, soort, '%d_%d.tif' % (a, b))))
    list(ex.map(lambda p: haal(*p), w))
    print('ahn', len(w), flush=True)


def foto(ex):
    w = []
    for a, b in tegels():
        q = urllib.parse.urlencode({'service': 'WMS', 'version': '1.3.0', 'request': 'GetMap', 'layers': 'Actueel_orthoHR', 'styles': '', 'crs': 'EPSG:28992',
                                    'bbox': '%d,%d,%d,%d' % (a, b, a + 500, b + 500), 'width': 1000, 'height': 1000, 'format': 'image/jpeg'})
        w.append(('https://service.pdok.nl/hwh/luchtfotorgb/wms/v1_0?' + q, os.path.join(CACHE, 'foto', '%d_%d.jpg' % (a, b))))
    list(ex.map(lambda p: haal(*p), w))
    print('foto', len(w), flush=True)


def bag_tegel(w):
    """Een tegel van de 3D BAG: alleen panden binnen de vakken, met echte daken (LoD2.2)."""
    naam, url = w
    doel = os.path.join(CACHE, 'panden', naam.replace('/', '-') + '.pkl')
    if os.path.exists(doel):
        return len(pickle.load(open(doel, 'rb')))
    os.makedirs(os.path.dirname(doel), exist_ok=True)
    pad = haal(url, os.path.join(CACHE, 'bag', naam.replace('/', '-') + '.gpkg.gz'))
    if open(pad, 'rb').read(2) == b'\x1f\x8b':
        with gzip.open(pad) as f, open(pad + '.u', 'wb') as g:
            g.write(f.read())
        os.replace(pad + '.u', pad)
    wil = set(lijn.vakken())
    c = sqlite3.connect(pad)
    c.execute('create index if not exists i_sem on semantics (cityobject_id)')
    kinderen = {}
    for a, b in c.execute('select parent_id, child_id from cityobject_hierarchy'):
        kinderen.setdefault(a, []).append(b)
    uit = []
    for r in c.execute('select cityobject_id, geom, %s from building_multisurface_lod0' % ', '.join('attribute__' + a for a in ATTR)).fetchall():
        a = dict(zip(ATTR, r[2:]))
        try:
            xm, ym = struct.unpack_from('<4d', r[1], 8)[0::2]
        except Exception:
            continue
        if a['b3_z_maaiveld'] is None or a['b3_z_max'] is None:
            continue
        x, z = plek.naar_spel(xm, ym)
        if lijn.vak_van(x, z) not in wil:
            continue
        vl = []
        for k in kinderen.get(r[0], []):
            for t, g in c.execute("select semantic_type, geom from semantics where cityobject_id = ? and geometry_lod = '2.2' and semantic_type != 'GroundSurface'", (k,)):
                vl.append((t[0], ringen(g)))
        if vl:
            a.update(x=xm, y=ym, dicht=True, vlakken=vl)
            uit.append(a)
    c.close()
    os.remove(pad)
    pickle.dump(uit, open(doel, 'wb'))
    return len(uit)


def bag():
    import geopandas as gpd
    g = gpd.read_file(haal('https://data.3dbag.nl/latest/tile_index.fgb', os.path.join(CACHE, 'bag_index.fgb')))
    g = g[g.intersects(lijn.LIJN.buffer(lijn.BREED + 260.0))]
    w = [(r.tile_id, r.gpkg_download) for r in g.itertuples()]
    with cf.ProcessPoolExecutor(4) as pe:
        print('bag', len(w), 'tegels', sum(pe.map(bag_tegel, w)), 'panden', flush=True)


def main(wat):
    with cf.ThreadPoolExecutor(12) as ex:
        for n, f in (('bgt', bgt), ('ahn', ahn), ('foto', foto)):
            if n in wat:
                f(ex)
    if 'bag' in wat:
        bag()


if __name__ == '__main__':
    main(sys.argv[1:] or ['bgt', 'ahn', 'foto', 'bag'])
