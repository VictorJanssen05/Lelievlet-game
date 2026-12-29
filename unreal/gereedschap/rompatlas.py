"""Zet de rompbreedtes van alle soorten boten onder elkaar in Bron/rompatlas.png; het watermateriaal leest daar waar geen water hoort.

Rood is de romp zoals hij is. In groen gaat het boord een stukje recht omhoog door (BOVEN_BOORD in rompen.h): dan staat er geen water op
de vloer als een golf naast de boot even hoger is dan het boord. Ligt de boot erg scheef, dan geldt alleen rood.

Draai dit na export.gd of meet_motorboten.gd (en dan ook rompmeten.py en aphrodite/maak_aphrodite.py) of jachten/maak_sloepen.py:  python3 unreal/gereedschap/rompatlas.py
De volgorde komt uit VORMEN in zeilkern/spel/rompen.cpp, de maat van een vak uit zeilkern/spel/rompen.h.
"""
import json
import os
import re

from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "..", "LelievletUnreal", "Bron")
# waar de spiegel staat (m, in de assen van de boot). Daarachter steken alleen drijvers, een motorsteun of een zwemplateau uit en ligt gewoon water
SPIEGEL = {"whaly": -1.02, "animal": -1.165, "thor": -3.28}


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


def motorrompen():
    """De maten van het plaatje van elke motorboot: x0, y0, w en h in m."""
    with open(os.path.join(BRON, "motorboten.json"), encoding="utf-8") as f:
        return {naam: b["romp"] for naam, b in json.load(f).items() if "romp" in b}


def tot_de_spiegel(vak, romp, spiegel):
    """Achter de spiegel is de romp nul breed, anders zit daar een gat in het water."""
    vak.paste(0, (0, 0, round((spiegel - romp["x0"]) / romp["w"] * (vak.width - 1)) + 1, vak.height))


def hoogtes():
    """Hoe hoog het plaatje van elke soort boot is, in m."""
    uit = {naam: romp["h"] for naam, romp in motorrompen().items()}
    for naam in ("aphrodite", "sloep"):
        with open(os.path.join(BRON, naam + ".json"), encoding="utf-8") as f:
            uit[naam] = json.load(f)["romp"]["h"]
    for naam, bestand in (("vlet", "vlet.json"), ("schouw", "schouw.json")):
        with open(os.path.join(BRON, bestand), encoding="utf-8") as f:
            r = json.load(f)["romp"]
        uit[naam] = r["ny"] * r["dy"]
    return uit


def verhoog(bron, rijen):
    """Per plek in de lengte: boven het boord nog zoveel rijen even breed. Het boord is de hoogste rij die minstens half zo breed is als de romp."""
    uit = bron.copy()
    pix = uit.load()
    for x in range(uit.width):
        kolom = [pix[x, y] for y in range(uit.height)]
        breed = max(kolom)
        if breed < 8:
            continue
        boord = max(y for y, b in enumerate(kolom) if b >= breed * 0.5)
        dik = max(kolom[max(boord - 3, 0):boord + 1])      # de bovenste rij is vaak maar half gevuld
        for y in range(max(boord - 2, 0), min(boord + rijen + 1, uit.height)):
            pix[x, y] = max(pix[x, y], dik)
    return uit


def main():
    vormen = re.findall(r'"(\w*)"', re.search(r"VORMEN\[\] = \{(.*?)\}", lees("rompen.cpp"), re.S).group(1))
    kop = lees("rompen.h")
    breed, hoog, rijen = (int(re.search(r"\b%s = (\d+)" % n, kop).group(1)) for n in ("ATLAS_B", "ATLAS_H", "ATLAS_RIJEN"))
    extra, maat = float(re.search(r"\bBOVEN_BOORD = ([\d.]+)", kop).group(1)), hoogtes()
    atlas = Image.new("RGB", (breed, hoog * rijen))
    for i, naam in enumerate(vormen):
        with Image.open(os.path.join(BRON, (naam + "_" if naam != "vlet" else "") + "rompbreedte.png")) as im:
            romp = vak(im.convert("L"), breed, hoog)
            if naam in SPIEGEL:
                tot_de_spiegel(romp, motorrompen()[naam], SPIEGEL[naam])
            groen = verhoog(romp, round(extra / maat[naam] * hoog))
            atlas.paste(Image.merge("RGB", (romp, groen, Image.new("L", romp.size))), (0, i * hoog))
    atlas.save(os.path.join(BRON, "rompatlas.png"))
    print("rompatlas: %s" % ", ".join(vormen))


main()
