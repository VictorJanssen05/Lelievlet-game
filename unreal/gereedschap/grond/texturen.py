"""Haalt de foto's van asfalt, klinkers, tegels, gras, zand en van baksteen, dakpannen en pleister op en geeft ze de kleur van hier: Bron/ondergrond/<naam>_{kleur,normaal,ruw}.jpg.

    python3 unreal/gereedschap/grond/texturen.py [naam ...]
Alles komt van polyhaven.com en is CC0: vrij te gebruiken, ook in het spel en in deze openbare map.
Een andere tegel of kleur kiezen: pas SOORTEN aan. De maat in meters staat in Python/plas/ondergrond.py.
"""
import io, os, sys, urllib.request
import numpy as np
from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
DOEL = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron', 'ondergrond')
BRON = 'https://dl.polyhaven.org/file/ph-assets/Textures/jpg/%s/%s/%s_%s_%s.jpg'
# naam: (foto bij Poly Haven, gemiddelde kleur in sRGB, hoeveel van de eigen kleurverschillen blijft)
SOORTEN = {
    'asfalt': ('asphalt_04', (104, 103, 101), 1.0),
    'klinkers': ('herringbone_pavement_03', (124, 86, 72), 1.0),
    'stoep': ('concrete_pavement', (150, 146, 138), 1.0),
    'parkeren': ('brick_pavement_02', (108, 95, 90), 1.0),
    'gras': ('leafy_grass', (78, 94, 47), 0.75),
    'bos': ('forest_leaves_03', (70, 57, 40), 0.8),
    'schelpen': ('shell_floor_01', (168, 156, 136), 1.0),
    'steigerhout': ('rough_wood', (142, 128, 110), 1.0),      # planken en palen van de steigers: gereedschap/steigers
    'sluismuur': ('seaworn_stone_tiles', (122, 109, 93), 1.0),      # sluizen: gereedschap/sluis en Python/plas/sluis.py
    'beton': ('concrete_floor_02', (138, 131, 118), 0.8),
    'sluissteen': ('castle_brick_07', (98, 72, 61), 0.55),
    'dakpannen': ('roof_tiles_14', (176, 88, 54), 0.7),
    # voor de huizen (Python/plas/gevel.py): gemiddeld middengrijs, de kleur van het huis komt er in het materiaal overheen
    'baksteen': ('red_brick_03', (188, 188, 188), 0.35),
    'dakpan': ('roof_09', (188, 188, 188), 0.35),
    'pleister': ('white_plaster_02', (188, 188, 188), 0.3),
    # voor de botenloods en de helling (Python/plas/loods.py); wat grijs is, krijgt zijn kleur in het materiaal
    'loodsvloer': ('garage_floor', (142, 131, 122), 0.8),
    'hellingbeton': ('dirty_concrete', (150, 146, 138), 0.9),
    'staalverf': ('green_metal_rust', (188, 188, 188), 0.3),
    'roest': ('rust_coarse_01', (98, 64, 46), 1.0),
    'fijnhout': ('wood_table_worn', (188, 188, 188), 0.35),
    'zand': ('coast_sand_03', (176, 157, 125), 0.8),
}


def haal(foto, soort, maat):
    v = urllib.request.Request(BRON % (maat, foto, foto, soort, maat), headers={'User-Agent': 'python-urllib'})
    with urllib.request.urlopen(v, timeout=120) as r:
        return Image.open(io.BytesIO(r.read())).convert('RGB')


def lineair(a):
    a = np.asarray(a, np.float32) / 255
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def srgb(a):
    a = np.clip(a, 0, 1)
    return (np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055) * 255 + 0.5).astype(np.uint8)


def kleuren(im, doel, eigen):
    """Zelfde foto, andere gemiddelde kleur; licht en donker blijven zoals ze zijn."""
    a = lineair(im)
    grijs = a.mean(2, keepdims=True) / a.mean()
    los = a / a.mean((0, 1))
    return Image.fromarray(srgb((grijs * (1 - eigen) + los * eigen) * lineair(np.array(doel))))


def main():
    os.makedirs(DOEL, exist_ok=True)
    for naam in sys.argv[1:] or SOORTEN:
        foto, doel, eigen = SOORTEN[naam]
        kleuren(haal(foto, 'diff', '2k'), doel, eigen).save(os.path.join(DOEL, naam + '_kleur.jpg'), quality=90)
        haal(foto, 'nor_dx', '2k').save(os.path.join(DOEL, naam + '_normaal.jpg'), quality=92, subsampling=0)
        haal(foto, 'arm', '1k').save(os.path.join(DOEL, naam + '_ruw.jpg'), quality=90, subsampling=0)      # rood = kieren, groen = ruwheid
        print(naam, 'klaar', flush=True)


if __name__ == '__main__':
    main()
