"""Haalt de foto's van hout en zeildoek voor de boten op en geeft ze onze kleur: Bron/boot/<naam>_{kleur,normaal,ruw}.jpg.

    python3 unreal/gereedschap/bootfoto.py [naam ...]
Alles komt van polyhaven.com en is CC0: vrij te gebruiken, ook in het spel en in deze openbare map.
De nerf loopt in het plaatje van links naar rechts, net als u op de modellen. De maat in meters staat in Python/plas/bootverf.py.
"""
import os
import sys

import numpy as np
from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HIER, "grond"))
from texturen import haal, kleuren  # noqa: E402

DOEL = os.path.join(HIER, "..", "LelievletUnreal", "Bron", "boot")
# naam: (foto bij Poly Haven, gemiddelde kleur in sRGB, hoeveel van de eigen kleurverschillen blijft, staat de nerf rechtop in de foto)
SOORTEN = {
    "oregon": ("oak_veneer_01", (184, 116, 52), 1.0, True),      # mast, giek, gaffel, helmstok
    "doft": ("sapele_veneer", (112, 54, 28), 1.0, True),         # doften: mahonie
    "vlonder": ("teak_veneer", (112, 72, 42), 1.0, False),       # vlonders
    "doek": ("terlenka", (250, 250, 250), 0.0, False),           # polyester: alleen het weefsel telt, de kleur komt uit zeildoek.py
}


def draai(im, normaal=False):
    """Een kwartslag, zodat de nerf langs u loopt; de richtingen in een normaalkaart draaien mee."""
    a = np.rot90(np.asarray(im))
    return Image.fromarray(np.dstack([a[..., 1], 255 - a[..., 0], a[..., 2]]) if normaal else a.copy())


def main():
    os.makedirs(DOEL, exist_ok=True)
    for naam in sys.argv[1:] or SOORTEN:
        foto, doel, eigen, rechtop = SOORTEN[naam]
        beeld = {"normaal": haal(foto, "nor_dx", "1k"), "ruw": haal(foto, "arm", "1k")}      # rood = kieren, groen = ruwheid
        if naam != "doek":
            beeld["kleur"] = kleuren(haal(foto, "diff", "2k"), doel, eigen)
        for soort, im in beeld.items():
            im = draai(im, soort == "normaal") if rechtop else im
            im.save(os.path.join(DOEL, "%s_%s.jpg" % (naam, soort)), quality=90, subsampling=0)
        print(naam, "klaar", flush=True)


if __name__ == "__main__":
    main()
