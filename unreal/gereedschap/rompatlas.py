"""Zet de rompbreedtes van alle soorten boten onder elkaar in Bron/rompatlas.png; het watermateriaal leest daar waar geen water hoort.

Draai dit na export.gd of meet_motorboten.gd:  python3 unreal/gereedschap/rompatlas.py
De volgorde komt uit VORMEN in zeilkern/spel/rompen.cpp, de maat van een vak uit zeilkern/spel/rompen.h.
"""
import os
import re

from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "..", "LelievletUnreal", "Bron")


def lees(naam):
    with open(os.path.join(HIER, "..", "zeilkern", "spel", naam), encoding="utf-8") as f:
        return f.read()


def vak(bron, breed, hoog):
    """Dezelfde waarden, met de randen van het plaatje op de eerste en laatste beeldpunten van het vak."""
    b, h = bron.size
    pix = bron.load()

    def punt(u, n):
        w = min(max(u * n - 0.5, 0.0), n - 1.0)
        i = min(int(w), n - 2)
        return i, w - i

    uit = Image.new("L", (breed, hoog))
    for y in range(hoog):
        j, fy = punt(y / (hoog - 1), h)
        for x in range(breed):
            i, fx = punt(x / (breed - 1), b)
            uit.putpixel((x, y), round((pix[i, j] * (1 - fx) + pix[i + 1, j] * fx) * (1 - fy) + (pix[i, j + 1] * (1 - fx) + pix[i + 1, j + 1] * fx) * fy))
    return uit


def main():
    vormen = re.findall(r'"(\w*)"', re.search(r"VORMEN\[\] = \{(.*?)\}", lees("rompen.cpp"), re.S).group(1))
    kop = lees("rompen.h")
    breed, hoog, rijen = (int(re.search(r"\b%s = (\d+)" % n, kop).group(1)) for n in ("ATLAS_B", "ATLAS_H", "ATLAS_RIJEN"))
    atlas = Image.new("L", (breed, hoog * rijen))
    for i, naam in enumerate(vormen):
        with Image.open(os.path.join(BRON, (naam + "_" if naam != "vlet" else "") + "rompbreedte.png")) as im:
            atlas.paste(vak(im.convert("L"), breed, hoog), (0, i * hoog))
    atlas.save(os.path.join(BRON, "rompatlas.png"))
    print("rompatlas: %s" % ", ".join(vormen))


main()
