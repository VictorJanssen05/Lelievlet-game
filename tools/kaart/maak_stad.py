"""Maakt data/stad.json: de gebouwen rond de Kralingse Plas en de Rotterdamse skyline als blokken.

    python tools/kaart/maak_stad.py --tegels=<map met 3D Rotterdam LOD1 .b3dm-tegels> [--tileset=<tileset.json>]

Bronnen:
  * dichtbij (binnen R_DICHT van het midden van de plas): het stadsmodel 3D Rotterdam, thema
    "Gebouwen (model - LOD1)" (3D Tiles, https://www.rotterdam.nl/rotterdam-in-3d, vrij te gebruiken).
    De tegels (86 stuks, ±18 MB binnen 2 km) staan niet in git; haal ze met --download.
  * hoge gebouwen (70%-dakhoogte > 25 m, tot 7 km): 3D BAG LoD1.3 (3dbag.nl, CC BY 4.0), bron/bag_hoog_lod13.json.gz.
    LoD1.3 geeft een toren in delen (sokkel + toren), terwijl LOD1 één hoogte per pand heeft
    (de Zalmhaventoren zou daar een blok van 93 m zijn). Panden die in de 3D BAG-lijst staan,
    worden uit 3D Rotterdam weggelaten.

Uitvoer per tegel van TEGEL m: posities (PackedVector3Array), kleuren (PackedByteArray, RGBA8; A = hoogte/200) en indices
(PackedInt32Array), elk als Godot-Variant-bytes (bytes_to_var) in base64. Muren lopen tot 2,5 m onder het
maaiveld; het dak ligt op hoogte + MAAIVELD. Normalen maakt de shader (vlak per driehoek).
"""
import argparse, base64, glob, gzip, hashlib, json, math, os, struct, sys, urllib.request
import numpy as np
import shapely
from shapely.geometry import Polygon, MultiPolygon, shape, Point
from shapely.ops import unary_union
from pyproj import Transformer

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import osm

ROOT = os.path.abspath(os.path.join(osm.HIER, '..', '..'))
R3D = 'https://www.3drotterdam.nl/datasource-data/83825457-ab08-4017-bab3-af80d1e6cefa/'
R_DICHT = 2000.0      # alles binnen deze straal (m)
TEGEL = 400.0
MAAIVELD = 0.6        # bovenkant van het gras rond de plas in het spel (LakeData.ground_h)
ONDER = -2.5
MIN_H = 2.5


# ---------------------------------------------------------------- Godot-Variant-bytes
def var_vec3(a):
    a = np.asarray(a, np.float32).reshape(-1, 3)
    return struct.pack('<II', 36, len(a)) + a.tobytes()


def var_bytes(a):
    a = np.asarray(a, np.uint8).ravel()
    pad = (-len(a)) % 4
    return struct.pack('<II', 29, len(a)) + a.tobytes() + b'\0' * pad


def var_int32(a):
    a = np.asarray(a, np.int32).ravel()
    return struct.pack('<II', 30, len(a)) + a.tobytes()


def b64(b):
    return base64.b64encode(b).decode()


# ---------------------------------------------------------------- kleuren
BAKSTEEN = [(0.52, 0.30, 0.24), (0.58, 0.36, 0.28), (0.46, 0.27, 0.22), (0.62, 0.50, 0.40), (0.70, 0.64, 0.56)]
BETON = [(0.68, 0.67, 0.64), (0.60, 0.60, 0.60), (0.74, 0.72, 0.66), (0.55, 0.53, 0.50)]
GLAS = [(0.42, 0.50, 0.58), (0.50, 0.56, 0.62), (0.36, 0.42, 0.50), (0.62, 0.64, 0.66), (0.30, 0.32, 0.36)]


def kleur(naam, h):
    r = int(hashlib.md5(naam.encode()).hexdigest()[:8], 16)
    pal = BAKSTEEN if h < 14 else (BETON if h < 40 else GLAS)
    c = pal[r % len(pal)]
    v = 0.92 + 0.16 * ((r >> 8) % 100) / 100.0
    return (min(1, c[0] * v), min(1, c[1] * v), min(1, c[2] * v), min(1.0, h / 200.0))   # alpha = hoogte (voor de shader)


# ---------------------------------------------------------------- 3D Rotterdam
def tegels_lijst(tileset):
    raw = open(tileset, 'rb').read()
    d = json.loads(gzip.decompress(raw) if raw[:2] == b'\x1f\x8b' else raw)
    lat0, lon0 = math.radians(51.9347), math.radians(4.5146)
    uit = []

    def walk(n):
        if 'content' in n:
            w, s, e, nn = n['content'].get('boundingVolume', n['boundingVolume'])['region'][:4]
            la = min(max(lat0, s), nn); lo = min(max(lon0, w), e)
            uit.append((math.hypot((lo - lon0) * math.cos(lat0) * 6371000, (la - lat0) * 6371000), n['content']['uri']))
        for c in n.get('children', []):
            walk(c)
    walk(d['root'])
    return uit


def footprints_r3d(map_tegels, tileset, hoog_ids, site_vlak):
    import b3dm
    gebouwen = {}
    for afst, uri in tegels_lijst(tileset):
        if afst > R_DICHT + 50:
            continue
        pad = os.path.join(map_tegels, uri.replace('/', '_'))
        if not os.path.exists(pad):
            print('ontbreekt', uri); continue
        for bid, attr, tri in b3dm.lees(pad):
            nr = bid.split('_')[-1]
            if nr in hoog_ids or bid in gebouwen:
                continue
            x, z = osm.rd_naar_spel(tri[:, :, 0], tri[:, :, 1])
            y = tri[:, :, 2]
            zmin = y.min()
            # dakdriehoeken: naar boven gericht
            p = np.stack([x, -z, y], -1)          # rechtshandig (x oost, y noord, z op) voor de normaal
            nrm = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
            ln = np.linalg.norm(nrm, axis=1) + 1e-9
            dak = (nrm[:, 2] / ln) > 0.98
            if not dak.any():
                continue
            niveaus = {}
            for k in np.nonzero(dak)[0]:
                t = Polygon(list(zip(x[k], z[k])))
                if t.area > 0.01:
                    niveaus.setdefault(round(float(y[k].mean()) * 4) / 4, []).append(t)
            delen = []
            for niv, ts in niveaus.items():
                h = niv - zmin
                if h < MIN_H:
                    continue
                g = unary_union(ts).buffer(0.05).buffer(-0.05).simplify(0.3)
                if not g.is_empty:
                    delen.append((g, h))
            if not delen:
                continue
            c = unary_union([g for g, _ in delen]).centroid
            if math.hypot(c.x, c.y) > R_DICHT or site_vlak.contains(c):
                continue
            gebouwen[bid] = delen
    return gebouwen


def download(map_tegels, tileset):
    os.makedirs(map_tegels, exist_ok=True)
    if not os.path.exists(tileset):
        urllib.request.urlretrieve(R3D + 'tileset.json', tileset)
    lijst = [u for a, u in tegels_lijst(tileset) if a < R_DICHT + 50]
    for i, uri in enumerate(lijst):
        pad = os.path.join(map_tegels, uri.replace('/', '_'))
        if not os.path.exists(pad):
            urllib.request.urlretrieve(R3D + uri, pad)
        if i % 50 == 0:
            print('download', i, '/', len(lijst))


# ---------------------------------------------------------------- 3D BAG (hoog)
def footprints_bag(site_vlak):
    with gzip.open(os.path.join(osm.BRON, 'bag_hoog_lod13.json.gz'), 'rt', encoding='utf8') as f:
        fc = json.load(f)
    panden = {}
    for ft in fc['features']:
        pr = ft['properties']
        g = shape(ft['geometry'])
        if g.has_z:
            g = shapely.force_2d(g)
        x, z = osm.rd_naar_spel(*np.array(g.exterior.coords).T) if g.geom_type == 'Polygon' else (None, None)
        if x is None:
            continue
        holes = [list(zip(*osm.rd_naar_spel(*np.array(r.coords).T))) for r in g.interiors]
        poly = Polygon(list(zip(x, z)), holes).buffer(0).simplify(0.3)
        h = float(pr['b3_h_70p'] or 0) - float(pr['b3_h_maaiveld'] or 0)
        if h < MIN_H or poly.is_empty:
            continue
        panden.setdefault(pr['identificatie'].split('.')[-1], []).append((poly, h))
    uit = {}
    for nr, delen in panden.items():
        c = unary_union([g for g, _ in delen]).centroid
        if site_vlak.contains(c):
            continue
        uit['BAG_' + nr] = delen
    return uit


# ---------------------------------------------------------------- mesh
def mesh_tegels(gebouwen):
    """Per tegel één mesh met gedeelde hoekpunten: elk punt van een plattegrond komt twee keer voor
    (dak en onder de grond); dak en muren gebruiken dezelfde punten (de shader maakt vlakke normalen)."""
    tegels = {}
    for naam, delen in gebouwen.items():
        hmax = max(h for _, h in delen)
        kl = tuple(int(round(v * 255)) for v in kleur(naam, hmax))
        for g, h in delen:
            for p in getattr(g, 'geoms', [g]):
                if p.geom_type != 'Polygon' or p.area < 2.0:
                    continue
                if h < 4.5 and p.area < 15.0:
                    continue          # schuurtjes en bergingen: niet te zien vanaf het water
                c = p.centroid
                if math.hypot(c.x, c.y) > 1300.0:
                    p = p.simplify(1.0)
                    if p.is_empty or p.geom_type != 'Polygon':
                        continue
                key = (math.floor(c.x / TEGEL), math.floor(c.y / TEGEL))
                t = tegels.setdefault(key, {'pos': [], 'kl': [], 'idx': [], 'hmax': 0.0})
                top = h + MAAIVELD
                t['hmax'] = max(t['hmax'], top)
                nr = {}

                def vid(x, z, y):
                    k = (round(x, 2), round(z, 2), y)
                    if k not in nr:
                        nr[k] = len(t['pos'])
                        t['pos'].append((x, y, z)); t['kl'].append(kl)
                    return nr[k]
                for tri in shapely.constrained_delaunay_triangles(p).geoms:
                    cs = list(tri.exterior.coords)[:3]
                    t['idx'] += [vid(x, z, top) for x, z in cs]
                for ring in [p.exterior] + list(p.interiors):
                    cs = list(ring.coords)
                    for (x0, z0), (x1, z1) in zip(cs[:-1], cs[1:]):
                        a0, a1 = vid(x0, z0, top), vid(x1, z1, top)
                        b0, b1 = vid(x0, z0, ONDER), vid(x1, z1, ONDER)
                        t['idx'] += [a0, a1, b1, a0, b1, b0]
    uit = []
    for (i, j), t in sorted(tegels.items()):
        uit.append({'x': (i + 0.5) * TEGEL, 'z': (j + 0.5) * TEGEL, 'h': round(t['hmax'], 1),
                    'pos': b64(var_vec3(t['pos'])), 'kleur': b64(var_bytes(t['kl'])), 'idx': b64(var_int32(t['idx']))})
    return uit


def site_vlak():
    """Het terrein van Maasgroep 18 (MaasgroepSite: a -34..44, d -52..0, rond de kade): die gebouwen bouwt het spel zelf."""
    plas = json.load(open(os.path.join(ROOT, 'data', 'plas.json')))
    n = plas['n']
    sdf = np.frombuffer(base64.b64decode(plas['sdf']), np.float32).reshape(n, n)
    cel = plas['size'] / n

    def s(x, z):
        fx, fz = (x + 1200) / cel - 0.5, (z + 1200) / cel - 0.5
        i, j = int(fx), int(fz); u, v = fx - i, fz - j
        return (sdf[j, i] * (1 - u) + sdf[j, i + 1] * u) * (1 - v) + (sdf[j + 1, i] * (1 - u) + sdf[j + 1, i + 1] * u) * v
    kx, kz = plas['poi']['kade']
    gx, gz = s(kx + 1, kz) - s(kx - 1, kz), s(kx, kz + 1) - s(kx, kz - 1)
    ln = math.hypot(gx, gz); u = np.array([-gx / ln, -gz / ln]); v = np.array([-u[1], u[0]]); o = np.array([kx, kz])
    hoek = [o + u * d + v * a for a, d in [(-34, -52), (-34, 5), (44, 5), (44, -52)]]
    return Polygon(hoek).buffer(10.0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--tegels', required=True, help='map met de LOD1-tegels van 3D Rotterdam')
    ap.add_argument('--tileset', default=None)
    ap.add_argument('--download', action='store_true')
    a = ap.parse_args()
    tileset = a.tileset or os.path.join(a.tegels, 'tileset.json')
    if a.download:
        download(a.tegels, tileset)
    sv = site_vlak()
    hoog = footprints_bag(sv)
    print('3D BAG hoog:', len(hoog), 'panden')
    dicht = footprints_r3d(a.tegels, tileset, {k.split('_')[-1] for k in hoog}, sv)
    print('3D Rotterdam dichtbij:', len(dicht), 'panden')
    alles = dict(dicht)
    alles.update(hoog)
    tegels = mesh_tegels(alles)
    out = {'bron': '3D Rotterdam (Gemeente Rotterdam, LOD1) binnen %.0f m; 3D BAG LoD1.3 (3dbag.nl, CC BY 4.0) voor gebouwen > 25 m '
                   'tot 7 km. Gemaakt met tools/kaart/maak_stad.py.' % R_DICHT,
           'tegel': TEGEL, 'panden': len(alles), 'tegels': tegels}
    pad = os.path.join(ROOT, 'data', 'stad.json')
    with open(pad, 'w') as f:
        json.dump(out, f)
    print('geschreven', pad, os.path.getsize(pad) // 1024, 'kB,', len(tegels), 'tegels')


if __name__ == '__main__':
    main()
