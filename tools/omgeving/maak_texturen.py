"""Stap 5: CC0-texturen van Poly Haven -> twee lagen-reeksen van 512 px in data/omgeving/beeld.bin, samen met de grondkaarten van stap 2.

Elke laag krijgt gemiddeld middengrijs: de echte kleur (steen per huis, luchtfoto, soort ondergrond) komt van de kaart, de foto geeft alleen structuur.
"""
import io, json, os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import pak, plek
from ophalen import haal

# naam -> (Poly Haven, herhaling in m)
LAGEN = [('baksteen', 'large_red_bricks', 2.0), ('dakpan', 'clay_roof_tiles_02', 2.5), ('leipan', 'grey_roof_tiles_02', 1.5), ('asfalt', 'asphalt_02', 3.0),
         ('klinkers', 'herringbone_pavement', 2.0), ('tegels', 'square_pavers', 2.2), ('bosgrond', 'forest_leaves_02', 2.0), ('zand', 'coast_sand_01', 2.0),
         ('grind', 'gravel_floor', 2.0), ('gras', 'leafy_grass', 2.0), ('pleister', 'beige_wall_001', 3.0), ('hout', 'brown_planks_03', 2.0)]


def bron(naam, soort):
    j = json.load(open(haal('https://api.polyhaven.com/files/' + naam, os.path.join(plek.CACHE, 'ph', naam + '.json'))))
    k = [q for q in j if q.lower() == soort.lower()][0]
    return Image.open(haal(j[k]['1k']['jpg']['url'], os.path.join(plek.CACHE, 'ph', '%s_%s.jpg' % (naam, soort)))).convert('RGB').resize((512, 512), Image.LANCZOS)


def webp(im, **k):
    b = io.BytesIO()
    im.save(b, 'WEBP', method=6, **k)
    return np.frombuffer(b.getvalue(), np.uint8)


def main():
    kleur, vorm = Image.new('RGB', (512, 512 * len(LAGEN))), Image.new('RGB', (512, 512 * len(LAGEN)))
    for i, (naam, ph, m) in enumerate(LAGEN):
        a = np.asarray(bron(ph, 'Diffuse'), np.float32) / 255.0
        a = np.maximum(a, 0.004) ** 2.2
        l = np.maximum(a @ [0.2126, 0.7152, 0.0722], 1e-4)
        glad = nd.gaussian_filter(l, 60, mode='wrap')         # vlekken weg, anders zie je de herhaling
        c = 1.0 + 0.3 * (a / a.mean((0, 1)) / (l / l.mean())[..., None] - 1.0)      # nog maar een vleugje eigen kleur
        a = np.clip((l / glad)[..., None] * np.clip(c, 0.8, 1.25) * 0.45, 0, 1)     # lineair, gemiddeld 0,45
        kleur.paste(Image.fromarray((a * 255).astype(np.uint8)), (0, 512 * i))
        vorm.paste(bron(ph, 'nor_gl'), (0, 512 * i))
        print(naam, ph)
    d = dict(kleur=np.frombuffer(open(os.path.join(plek.CACHE, 'kleur.webp'), 'rb').read(), np.uint8),
             soort=np.frombuffer(open(os.path.join(plek.CACHE, 'soort.png'), 'rb').read(), np.uint8),
             lagen=webp(kleur, quality=88), lagen_n=webp(vorm, quality=88))
    n = pak.schrijf(os.path.join(plek.UIT, 'beeld.bin'), dict(lagen=[[a, c] for a, _, c in LAGEN], bron='PDOK luchtfoto (Beeldmateriaal.nl, CC BY 4.0), BGT (CC0), Poly Haven (CC0)'), [d])
    print('beeld.bin', n // 1024, 'kB')


if __name__ == '__main__':
    main()
