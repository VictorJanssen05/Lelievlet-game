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
# per kant: het midden van het nummer, en een x waar op dezelfde hoogte schoon doek ligt
KANTEN = {"bb": ((337, 437), 510), "sb": ((689, 437), 514)}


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
    nummers = re.findall(r'\{"\w+", "(\d+)"', f.read())
for kant, ((mx, my), schoon) in KANTEN.items():
    leeg = Image.open(os.path.join(BRON, "zeil_groot_%s.png" % kant)).convert("RGB")
    leeg.paste(leeg.crop((schoon, my - 54, schoon + 1, my + 54)).resize((BREED, 108)), (mx - BREED // 2, my - 54))
    for nr in nummers:
        beeld, n = leeg.copy(), cijfers(nr)
        beeld.paste(WIT, (mx - n.width // 2, my - n.height // 2), n)
        beeld.save(os.path.join(BRON, "zeil_groot_%s_nr%s.png" % (kant, nr)))
print("Zeilnummers:", ", ".join(nummers))
