"""Hulpjes voor rasters. Elk raster: rij 0 = noord (kleinste z), kolom 0 = west, net als het spel."""
import base64, json, logging, os
import numpy as np, shapely, tifffile
from scipy import ndimage as nd
from PIL import Image, ImageDraw
from shapely.geometry import shape
import plek

logging.getLogger('tifffile').setLevel(logging.CRITICAL)


def ahn(soort, half):
    """AHN op 0,5 m rond de oorsprong, m NAP, nan waar niets gemeten is."""
    n = int(4 * half)
    uit = np.full((n, n), np.nan, np.float32)
    x0, y0, x1, y1 = plek.rd_vak(half)
    a = x0 - ((x0 - plek.rd_vak(plek.RAND)[0]) % 500.0)
    while a < x1:
        b = y0 - ((y0 - plek.rd_vak(plek.RAND)[1]) % 500.0)
        while b < y1:
            t = tifffile.imread(os.path.join(plek.CACHE, soort, '%.0f_%.0f.tif' % (a, b))).astype(np.float32)
            t[t > 1e5] = np.nan
            c, r = int(2 * (a - x0)), int(2 * (y1 - b - 500.0))
            c0, r0, c1, r1 = max(c, 0), max(r, 0), min(c + 1000, n), min(r + 1000, n)
            if c1 > c0 and r1 > r0:
                uit[r0:r1, c0:c1] = t[r0 - r:r1 - r, c0 - c:c1 - c]
            b += 500.0
        a += 500.0
    return uit


def vul(a, sigma=6.0):
    """Gaten vullen: dichtstbijzijnde meting, daarna de gaten gladstrijken."""
    gat = np.isnan(a)
    if not gat.any():
        return a
    i = nd.distance_transform_edt(gat, return_distances=False, return_indices=True)
    v = a[tuple(i)]
    return np.where(gat, nd.gaussian_filter(v, sigma), a).astype(np.float32)


def lees_bgt(naam, hoogte=None):
    """[(vorm in spelassen, eigenschappen)]; hoogte: alleen deze relatieve_hoogteligging."""
    uit = []
    for f in json.load(open(os.path.join(plek.CACHE, 'bgt', naam + '.json'), encoding='utf8')):
        p = f['properties']
        if hoogte is not None and int(p.get('relatieve_hoogteligging') or 0) != hoogte:
            continue
        g = shapely.transform(shape(f['geometry']), lambda q: np.column_stack(plek.naar_spel(q[:, 0], q[:, 1])))
        uit.append((g, p))
    return uit


def teken(beeld, vormen, waarde, half, per_m):
    d = ImageDraw.Draw(beeld)
    for g in vormen:
        for p in getattr(g, 'geoms', [g]):
            if p.geom_type != 'Polygon' or p.is_empty:
                continue
            px = [((x + half) * per_m - 0.5, (z + half) * per_m - 0.5) for x, z, *_ in p.exterior.coords]
            if p.interiors:       # met gaten: eerst apart tekenen
                x0, z0 = int(min(q[0] for q in px)) - 1, int(min(q[1] for q in px)) - 1
                b, h = int(max(q[0] for q in px)) - x0 + 3, int(max(q[1] for q in px)) - z0 + 3
                m = Image.new('1', (b, h))
                dm = ImageDraw.Draw(m)
                dm.polygon([(q[0] - x0, q[1] - z0) for q in px], fill=1)
                for r in p.interiors:
                    dm.polygon([((x + half) * per_m - 0.5 - x0, (z + half) * per_m - 0.5 - z0) for x, z, *_ in r.coords], fill=0)
                beeld.paste(waarde, (x0, z0), m)
            else:
                d.polygon(px, fill=waarde)


def plas_sdf(n):
    """Afstand tot de waterlijn uit de kaart van het spel (plek.KAART, + = land), op n x n punten over de kaart van 2400 m."""
    d = json.load(open(plek.KAART))
    m = int(d['n'])
    s = np.frombuffer(base64.b64decode(d['sdf']), np.float32).reshape(m, m)
    k = (np.arange(n) + 0.5) * m / n - 0.5
    zz, xx = np.meshgrid(k, k, indexing='ij')
    return nd.map_coordinates(s, [zz, xx], order=1, mode='nearest').astype(np.float32)


def bodem(n, s):
    """Hoogte van de bodem (m, 0 = het water) op n x n punten vanaf de hoek van de kaart; gelijk aan LakeData.ground_h.
    s: afstand tot de oever op die punten."""
    d = json.load(open(plek.KAART)).get('diepte')
    if d is None:
        return np.maximum(-2.6, 0.12 + s * 0.11)
    m = int(d['n'])
    g = np.frombuffer(base64.b64decode(d['dm']), np.uint8).reshape(m, m).astype(np.float32) / 10.0
    k = np.arange(n) * m / (n - 1.0) - 0.5
    zz, xx = np.meshgrid(k, k, indexing='ij')
    return np.minimum(np.maximum(0.12 + s * 0.11, -0.3), -nd.map_coordinates(g, [zz, xx], order=1, mode='nearest'))


def foto(half, per_m):
    """Luchtfoto op per_m pixels per meter (RGB)."""
    n = int(2 * half * per_m)
    uit = Image.new('RGB', (n, n))
    x0, y0, x1, y1 = plek.rd_vak(half)
    st = int(300 * per_m)
    for r in range(int(2 * half / 300)):
        for c in range(int(2 * half / 300)):
            im = Image.open(os.path.join(plek.CACHE, 'foto', '%.0f_%.0f.jpg' % (x0 + c * 300, y1 - (r + 1) * 300)))
            uit.paste(im.resize((st, st), Image.LANCZOS), (c * st, r * st))
    return uit
