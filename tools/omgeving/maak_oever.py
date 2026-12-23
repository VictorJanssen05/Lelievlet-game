"""Wat er langs de oever groeit -> data/omgeving/oever.png (1 pixel per meter, 2400 x 2400).
Rood = soort (0 niets, 1 gras tot de beschoeiing, 2 ruige rand, 3 riet, 4 onderbegroeiing van het bos), groen = hoogte in dm,
blauw = breedte van de strook in dm, plus 128 waar waterlelies kunnen liggen.

VAKKEN is met de hand ingetekend op de luchtfoto van 2025 (PDOK, CC BY 4.0, foto's: Beeldmateriaal.nl), langs de waterlijn uit de BGT.
Riet is daarop goed te zien: in het vroege voorjaar is het strogeel. `python3 maak_oever.py stroken` maakt de rechtgetrokken
oeverstroken waarop is ingetekend (met dezelfde meters als in VAKKEN). Andere watertjes: volgens de BGT, met beschoeiing of een slootkant."""
import json, os, sys, urllib.parse
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
from shapely import points
from shapely.geometry import Point, shape
from shapely.ops import unary_union
import plek
from ophalen import haal

NIETS, GRAS, RUIG, RIET, BOS = range(5)
# van, tot (m langs de waterlijn), soort, hoogte (m), breedte (m)
VAKKEN = [
    # de dam aan de oostkant: smalle rietkraag langs het pad
    (0, 265, RIET, 1.2, 1.6), (278, 370, RIET, 1.2, 1.8), (370, 408, NIETS, 0, 0), (408, 432, RIET, 1.8, 4.0),
    # noordoosten: brede kragen tussen de bomen, vlonderpad
    (432, 454, NIETS, 0, 0), (454, 480, RIET, 2.0, 4.5), (480, 500, RIET, 1.6, 2.0), (500, 565, BOS, .4, 2), (565, 640, RIET, 1.6, 2.5), (640, 700, BOS, .4, 2),
    (700, 745, RIET, 1.8, 3.0), (745, 795, BOS, .4, 2), (795, 850, RIET, 1.8, 3.0), (850, 965, BOS, .4, 2), (965, 988, GRAS, .15, .8),
    (988, 1065, RIET, 2.0, 4.0), (1065, 1095, RIET, 1.6, 2.5), (1095, 1195, BOS, .4, 2), (1195, 1212, RIET, 1.8, 3.0), (1212, 1418, BOS, .4, 2),
    (1418, 1440, RIET, 1.6, 2.0), (1440, 1475, BOS, .4, 2), (1475, 1488, RIET, 1.6, 2.0),
    # strand, terras en ligweide
    (1488, 2118, NIETS, 0, 0), (2118, 2312, GRAS, .15, .8), (2312, 2350, BOS, .4, 2),
    # jachthavens en Maasgroep 18
    (2350, 2800, NIETS, 0, 0),
    # zuidoever: beschoeiing, gras en stukjes riet
    (2800, 2830, GRAS, .15, .8), (2830, 2895, BOS, .4, 2), (2895, 2945, RUIG, .6, 1.4), (2945, 2978, RIET, 1.6, 2.4), (2978, 3000, BOS, .4, 2),
    (3000, 3060, RUIG, .7, 1.6), (3060, 3090, RIET, 1.4, 2.0), (3090, 3168, BOS, .4, 2), (3168, 3205, RIET, 1.4, 2.0), (3205, 3442, BOS, .4, 2),
    (3442, 3478, RIET, 1.8, 3.4), (3478, 3528, RIET, 1.3, 1.6), (3528, 3580, RUIG, .5, 1.0), (3580, 3670, BOS, .4, 2), (3670, 3755, NIETS, 0, 0),
    (3755, 3805, BOS, .4, 2), (3805, 3885, RIET, 1.2, 1.5), (3885, 3940, BOS, .4, 2),
    # molens en terrassen
    (3940, 4050, GRAS, .18, .9), (4050, 4180, NIETS, 0, 0),
    # dam aan de zuidoostkant
    (4180, 4330, RIET, 1.6, 2.8), (4330, 4470, RIET, 1.2, 1.5), (4470, 4500, RIET, 1.6, 3.0), (4500, 4527, RIET, 1.3, 1.8),
    # eilandjes
    (4527, 4870, BOS, .4, 2),
]
# beschutte bochten; de foto is van het voorjaar, dus dit is een keuze en geen waarneming
LELIES = [(1340, 1418), (3095, 3168), (3205, 3240), (3390, 3442), (3528, 3588)]
O = plek.OORSPRONG
H = plek.GROND
MAP = os.path.join(plek.CACHE, 'oever')
CRS = 'http://www.opengis.net/def/crs/EPSG/0/28992'


def bgt(naam):
    uit = {}
    for i in range(-3, 3):
        for j in range(-3, 3):
            q = urllib.parse.quote(CRS)
            u = 'https://api.pdok.nl/lv/bgt/ogc/v1/collections/%s/items?f=json&limit=1000&crs=%s&bbox-crs=%s&bbox=%s' % (
                naam, q, q, ','.join(str(v) for v in (O[0] + i * 400, O[1] + j * 400, O[0] + i * 400 + 400, O[1] + j * 400 + 400)))
            blad = 0
            while u:
                d = json.load(open(haal(u, os.path.join(MAP, '%s_%d_%d_%d.json' % (naam, i, j, blad)))))
                uit.update({f['id']: f for f in d['features'] if not f['properties'].get('eind_registratie')})
                u = next((l['href'] for l in d.get('links', []) if l['rel'] == 'next'), None)
                blad += 1
    return [(shape(f['geometry']), f['properties']) for f in uit.values()]


def waterlijn(water):
    """Punten om de 0,25 m langs de plas en daarna de eilandjes, met de richting naar het land."""
    vol = [p for g, _ in water if g.contains(Point(*O)) for p in getattr(g, 'geoms', [g])]
    plas = max(vol, key=lambda p: p.area)
    punten, normaal = [], []
    for ring in [plas.exterior] + sorted(plas.interiors, key=lambda r: -r.length):
        r = ring.simplify(1.0)
        s = np.arange(int(ring.length / 0.25)) * 0.25
        a = np.array([r.interpolate(v / ring.length, normalized=True).coords[0] for v in s[::4]])
        a = np.stack([np.interp(s, s[::4], a[:, i]) for i in (0, 1)], 1)
        t = np.roll(a, -12, 0) - np.roll(a, 12, 0)
        t /= np.linalg.norm(t, axis=1)[:, None] + 1e-9
        n = np.stack([-t[:, 1], t[:, 0]], 1)
        if plas.contains(Point(*(a[len(a) // 2] + n[len(a) // 2]))):
            n = -n
        punten.append(a)
        normaal.append(n)
    return plas, np.concatenate(punten), np.concatenate(normaal)


def stroken(a, n):
    """Oever rechtgetrokken, boven = land, met de meters erbij: proef_oever_*.png in de cache."""
    foto = Image.new('RGB', (9600, 9600))
    for i in range(4):
        for j in range(4):
            b = (O[0] - H + i * 600, O[1] - H + j * 600, O[0] - H + i * 600 + 600, O[1] - H + j * 600 + 600)
            u = 'https://service.pdok.nl/hwh/luchtfotorgb/wms/v1_0?service=WMS&version=1.1.1&request=GetMap&styles=&srs=EPSG:28992&format=image/jpeg&width=2400&height=2400&layers=2025_orthoHR&bbox=' + ','.join(map(str, b))
            foto.paste(Image.open(haal(u, os.path.join(MAP, 'foto_%d_%d.jpg' % (i, j)))), (i * 2400, (3 - j) * 2400))
    m = np.asarray(foto)
    d = np.arange(18, -14, -0.25)
    px = (a[None, :, 0] + d[:, None] * n[None, :, 0] - (O[0] - H)) * 4
    py = (O[1] + H - a[None, :, 1] - d[:, None] * n[None, :, 1]) * 4
    s = np.stack([map_coordinates(m[:, :, c], [py, px], order=1, mode='nearest') for c in range(3)], 2).astype(np.uint8)
    for k in range(0, s.shape[1], 9000):
        im = Image.new('RGB', (1800, 750))
        t = ImageDraw.Draw(im)
        for r in range(5):
            q = s[:, k + r * 1800:k + r * 1800 + 1800]
            if q.shape[1]:
                im.paste(Image.fromarray(q), (0, r * 150 + 20))
            for x in range(0, 1800, 100):
                t.text((x, r * 150 + 2), str((k + r * 1800 + x) // 4), fill='white')
        im.save(os.path.join(MAP, 'proef_oever_%d.png' % (k // 9000)))


def main():
    water = bgt('waterdeel')
    plas, a, n = waterlijn(water)
    if 'stroken' in sys.argv:
        return stroken(a, n)
    st = np.zeros((len(a), 3), np.uint8)
    for van, tot, soort, hoog, breed in VAKKEN:
        st[van * 4:tot * 4] = soort, round(hoog * 10), round(breed * 10)
    for van, tot in LELIES:
        st[van * 4:tot * 4, 2] |= 128
    # de andere watertjes: beschoeiing = gras tot de rand, slootkant of niets = smalle ruige rand
    wal = unary_union([g for g, p in bgt('scheiding_lijn') if p.get('type') in ('walbescherming', 'kademuur', 'damwand')]).buffer(1.5)
    p2, s2 = [], []
    for g, p in water:
        if p.get('type') == 'greppel, droge sloot' or g.intersection(plas).area > 1.0:
            continue
        for v in getattr(g, 'geoms', [g]):
            for ring in [v.exterior, *v.interiors]:
                q = np.array([ring.interpolate(x).coords[0] for x in np.arange(0, ring.length, 1.0)])
                vast = np.array([wal.contains(x) for x in points(q)])
                p2.append(q)
                s2.append(np.where(vast[:, None], (GRAS, 2, 8), (RUIG, 5, 12)))
    alle = np.concatenate([a[::2], *p2])
    waarde = np.concatenate([st[::2], *s2]).astype(np.uint8)
    m = int(2 * H)
    x, z = np.meshgrid(np.arange(m) - H + 0.5, np.arange(m) - H + 0.5)
    rd = np.column_stack([x.ravel() + O[0], O[1] - z.ravel()])
    af, i = cKDTree(alle).query(rd, distance_upper_bound=14.0, workers=-1)
    beeld = np.where(np.isfinite(af)[:, None], waarde[np.minimum(i, len(alle) - 1)], 0).astype(np.uint8).reshape(m, m, 3)
    Image.fromarray(beeld).save(os.path.join(plek.UIT, 'oever.png'), optimize=True)
    for s, naam in enumerate(('niets', 'gras', 'ruig', 'riet', 'bos')):
        print('%-6s %5d m oever van de plas' % (naam, (st[:, 0] == s).sum() / 4))


if __name__ == '__main__':
    main()
