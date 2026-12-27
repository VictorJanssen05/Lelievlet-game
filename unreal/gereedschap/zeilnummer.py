"""Maakt de plaatjes van het grootzeil met het zeilnummer van elke boot: ronde cijfers met ruimte ertussen.

De hoekige 95 uit Godot liep van ver in elkaar over tot een vorm die op een hakenkruis leek.
De letters nr ervoor zijn nodig: een naam op _1528 ziet Unreal als een tegel van een groter plaatje (UDIM).
De nummers komen uit zeilkern/boten/vloot.h. Draai dit na gereedschap/export.gd:  python3 unreal/gereedschap/zeilnummer.py
"""
import os
import re

from PIL import Image, ImageDraw, ImageFont

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "..", "LelievletUnreal", "Bron")
VLOOT = os.path.join(HIER, "..", "zeilkern", "boten", "vloot.h")
WIT = (247, 240, 230)
BREED = 300                              # beeldpunten: zoveel doek wordt eerst schoongemaakt
# per zeil: het midden van het nummer, en een x waar op dezelfde hoogte schoon doek ligt
ZEILEN = {"zeil_groot_bb": ((337, 437), 510), "zeil_groot_sb": ((689, 437), 514),
          "schouw_zeil_groot_bb": ((406, 560), 580), "schouw_zeil_groot_sb": ((617, 560), 440)}


def cijfers(nummer):
    hoog, tussen = (92, 34) if len(nummer) < 4 else (80, 20)
    letter = ImageFont.truetype(os.path.join(BRON, "menu", "fredoka-600.ttf"), 400)
    delen = []
    for c in nummer:
        x0, y0, x1, y1 = letter.getbbox(c)
        d = Image.new("L", (x1 - x0, y1 - y0))
        ImageDraw.Draw(d).text((-x0, -y0), c, 255, font=letter)
        delen.append(d.resize((round(d.width * hoog / d.height), hoog), Image.LANCZOS))
    uit = Image.new("L", (sum(d.width for d in delen) + tussen * (len(delen) - 1), hoog))
    x = 0
    for d in delen:
        uit.paste(d, (x, 0))
        x += d.width + tussen
    return uit.transpose(Image.FLIP_LEFT_RIGHT)      # het doek ligt gespiegeld op het zeil


with open(VLOOT, encoding="utf-8") as f:
    boten = re.findall(r'\{"\w+", "(\d+)"(.*)\}', f.read())
for zeil, ((mx, my), schoon) in ZEILEN.items():
    leeg = Image.open(os.path.join(BRON, zeil + ".png")).convert("RGB")
    leeg.paste(leeg.crop((schoon, my - 54, schoon + 1, my + 54)).resize((BREED, 108)), (mx - BREED // 2, my - 54))
    for nr, rest in boten:
        if ("true" in rest) != zeil.startswith("schouw"):
            continue
        beeld, n = leeg.copy(), cijfers(nr)
        beeld.paste(WIT, (mx - n.width // 2, my - n.height // 2), n)
        beeld.save(os.path.join(BRON, "%s_nr%s.png" % (zeil, nr)))
print("Zeilnummers:", ", ".join(b[0] for b in boten))
